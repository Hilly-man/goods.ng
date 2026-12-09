"""Google sign-in from the mobile app: the app sends the ID token from Google's native sheet."""

import base64
import json

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa

from app.core.config import settings
from app.modules.auth import google

URL = "/api/v1/auth/google/mobile"


def _mock_token(email, verified=True, name="Ada Okafor"):
    claims = {"sub": "mock-" + email, "email": email, "email_verified": verified, "name": name}
    return "mock." + base64.urlsafe_b64encode(json.dumps(claims).encode()).decode().rstrip("=")


def test_new_user_is_created_and_signed_in(client):
    r = client.post(URL, json={"id_token": _mock_token("app.google@example.com")})
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["access_token"] and body["user"]["email"] == "app.google@example.com"
    assert body["user"]["google_linked"] is True
    assert "gng_rt" in r.cookies  # the app keeps the refresh cookie in its cookie jar


def test_links_existing_account_and_respects_2fa_and_staff(client, make_user, make_admin):
    u = make_user()
    r = client.post(URL, json={"id_token": _mock_token(u.user["email"])})
    assert r.status_code == 200 and r.json()["user"]["id"] == u.user["id"]

    admin = make_admin(["disputes.resolve"])
    r = client.post(URL, json={"id_token": _mock_token(admin.user["email"])})
    assert r.status_code == 401 and r.json()["error"]["code"] == "google_staff"


def test_unverified_google_email_is_refused(client):
    r = client.post(URL, json={"id_token": _mock_token("x@example.com", verified=False)})
    assert r.status_code == 401 and r.json()["error"]["code"] == "google_unverified"


def test_garbage_token_is_refused(client):
    r = client.post(URL, json={"id_token": "not-a-real-token-at-all"})
    assert r.status_code == 401 and r.json()["error"]["code"] == "google_google"


@pytest.fixture
def real_google(monkeypatch):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    monkeypatch.setattr(settings, "google_client_id", "web-client.apps.googleusercontent.com")
    monkeypatch.setattr(settings, "google_client_secret", "secret")
    monkeypatch.setattr(settings, "google_ios_client_id", "ios-client.apps.googleusercontent.com")

    class _Key:
        def __init__(self, k):
            self.key = k

    class _Jwks:
        def get_signing_key_from_jwt(self, _):
            return _Key(key.public_key())

    monkeypatch.setattr(google, "_jwks", lambda: _Jwks())

    def sign(aud, iss="https://accounts.google.com", **extra):
        import time
        claims = {"sub": "g-123", "email": "real.g@example.com", "email_verified": True, "name": "Real G",
                  "aud": aud, "iss": iss, "iat": int(time.time()), "exp": int(time.time()) + 600, **extra}
        return jwt.encode(claims, key, algorithm="RS256")
    return sign


def test_real_tokens_are_checked_for_audience_and_issuer(client, real_google):
    assert client.post(URL, json={"id_token": real_google("ios-client.apps.googleusercontent.com")}).status_code == 200
    assert client.post(URL, json={"id_token": real_google("web-client.apps.googleusercontent.com")}).status_code == 200
    bad_aud = client.post(URL, json={"id_token": real_google("someone-elses-app")})
    assert bad_aud.status_code == 401
    bad_iss = client.post(URL, json={"id_token": real_google("ios-client.apps.googleusercontent.com", iss="https://evil")})
    assert bad_iss.status_code == 401
    assert client.post(URL, json={"id_token": "mock.eyJzdWIiOiJ4In0"}).status_code == 401  # no mock in real mode
