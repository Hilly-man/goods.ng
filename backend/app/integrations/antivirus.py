"""Malware scanning for uploads.

Every uploaded file is scanned *before* it is decoded or stored. Modes (ANTIVIRUS_PROVIDER):
- off:    development only. Nothing is scanned.
- mock:   tests. Flags the standard EICAR test string.
- clamav: talks to a clamd daemon (INSTREAM) over TCP (CLAMAV_HOST/CLAMAV_PORT) or a Unix socket
          (CLAMAV_SOCKET). No extra Python dependency.

If the scanner is unreachable the upload is refused (fail closed): an upload that could not be checked
is never stored.
"""

import logging
import socket
import struct

from app.core.config import settings
from app.core.errors import AppError

log = logging.getLogger("goodsng.antivirus")

EICAR = b"X5O!P%@AP[4\\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*"
_CHUNK = 64 * 1024


class ScannerUnavailable(Exception):
    pass


def _clamd_connection() -> socket.socket:
    if settings.clamav_socket:
        s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        s.settimeout(settings.clamav_timeout_seconds)
        s.connect(settings.clamav_socket)
        return s
    return socket.create_connection(
        (settings.clamav_host, settings.clamav_port), timeout=settings.clamav_timeout_seconds
    )


def _clamav_scan(data: bytes) -> str | None:
    """Return the signature name if infected, None if clean."""
    try:
        with _clamd_connection() as s:
            s.sendall(b"zINSTREAM\0")
            for i in range(0, len(data), _CHUNK):
                chunk = data[i : i + _CHUNK]
                s.sendall(struct.pack("!L", len(chunk)) + chunk)
            s.sendall(struct.pack("!L", 0))
            reply = b""
            while not reply.endswith(b"\0"):
                part = s.recv(4096)
                if not part:
                    break
                reply += part
    except OSError as e:
        raise ScannerUnavailable(str(e)) from e
    text = reply.rstrip(b"\0").decode(errors="replace").strip()
    # e.g. "stream: OK" or "stream: Eicar-Test-Signature FOUND" or "INSTREAM size limit exceeded. ERROR"
    if text.endswith("OK"):
        return None
    if text.endswith("FOUND"):
        return text.split(":", 1)[-1].removesuffix("FOUND").strip() or "unknown"
    raise ScannerUnavailable(text or "empty reply from clamd")


def scan_bytes(data: bytes, *, context: str = "upload") -> None:
    """Raise AppError(malware_detected) if `data` is infected; refuse if it cannot be scanned."""
    provider = settings.antivirus_provider
    if provider == "off":
        return
    if provider == "mock":
        signature = "Eicar-Test-Signature" if EICAR in data else None
    else:
        try:
            signature = _clamav_scan(data)
        except ScannerUnavailable as e:
            log.error("antivirus scanner unavailable (%s): %s", context, e)
            raise AppError(
                "We couldn't check this file right now. Please try again in a few minutes.",
                code="scan_unavailable",
                status_code=503,
            ) from e
    if signature:
        log.warning("malware rejected (%s): %s", context, signature)
        raise AppError("This file was rejected by our virus scanner.", code="malware_detected", status_code=422)
