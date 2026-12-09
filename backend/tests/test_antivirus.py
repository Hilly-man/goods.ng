"""Uploads are virus-scanned before they are decoded or stored; the scanner fails closed."""

import socket
import struct
import threading

import pytest

from app.core.config import Settings, settings
from app.core.errors import AppError
from app.integrations import antivirus
from tests.conftest import png_bytes


def test_infected_avatar_is_rejected(make_user):
    u = make_user()
    r = u.post("/users/me/avatar", files={"file": ("me.png", png_bytes() + antivirus.EICAR, "image/png")})
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "malware_detected"
    assert u.get("/auth/me").json()["avatar_url"] is None


def test_clean_avatar_still_uploads(make_user):
    u = make_user()
    r = u.post("/users/me/avatar", files={"file": ("me.png", png_bytes(), "image/png")})
    assert r.status_code == 200, r.text


def _fake_clamd(reply: bytes):
    srv = socket.socket()
    srv.bind(("127.0.0.1", 0))
    srv.listen(1)
    received = {}

    def serve():
        conn, _ = srv.accept()
        with conn:
            buf = b""
            while not buf.startswith(b"zINSTREAM\0"):
                buf += conn.recv(64)
            buf = buf[len(b"zINSTREAM\0"):]
            data = b""
            while True:
                while len(buf) < 4:
                    buf += conn.recv(65536)
                (n,) = struct.unpack("!L", buf[:4])
                buf = buf[4:]
                if n == 0:
                    break
                while len(buf) < n:
                    buf += conn.recv(65536)
                data, buf = data + buf[:n], buf[n:]
            received["data"] = data
            conn.sendall(reply)
        srv.close()

    threading.Thread(target=serve, daemon=True).start()
    return srv.getsockname()[1], received


@pytest.fixture
def clamav(monkeypatch):
    def use(reply: bytes):
        port, received = _fake_clamd(reply)
        monkeypatch.setattr(settings, "antivirus_provider", "clamav")
        monkeypatch.setattr(settings, "clamav_socket", None)
        monkeypatch.setattr(settings, "clamav_host", "127.0.0.1")
        monkeypatch.setattr(settings, "clamav_port", port)
        return received
    return use


def test_clamav_clean(clamav):
    received = clamav(b"stream: OK\0")
    payload = b"x" * 200_000  # several INSTREAM chunks
    antivirus.scan_bytes(payload)
    assert received["data"] == payload


def test_clamav_infected(clamav):
    clamav(b"stream: Win.Test.EICAR_HDB-1 FOUND\0")
    with pytest.raises(AppError) as e:
        antivirus.scan_bytes(b"anything")
    assert e.value.code == "malware_detected"


def test_clamav_unreachable_fails_closed(monkeypatch):
    monkeypatch.setattr(settings, "antivirus_provider", "clamav")
    monkeypatch.setattr(settings, "clamav_socket", None)
    monkeypatch.setattr(settings, "clamav_port", 1)  # nothing listens here
    with pytest.raises(AppError) as e:
        antivirus.scan_bytes(b"anything")
    assert e.value.code == "scan_unavailable" and e.value.status_code == 503


def test_production_requires_scanner():
    s = Settings(environment="production", antivirus_provider="off")
    with pytest.raises(RuntimeError, match="ANTIVIRUS_PROVIDER"):
        s.validate_for_production()
