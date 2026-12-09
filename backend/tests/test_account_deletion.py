"""Users can delete their account and download their data (NDPA 2023; Apple/Google store rules)."""

import json

from tests.conftest import PASSWORD


def _delete(api, password=PASSWORD, confirm="DELETE"):
    return api.post("/users/me/delete", {"confirm": confirm, "password": password})


def test_user_can_delete_their_account(make_user, client, db):
    from app.models import User

    u = make_user("Ada Obi")
    email = u.user["email"]
    assert u.get("/users/me/deletion-check").json() == {"can_delete": True, "blockers": []}
    assert _delete(u).status_code == 204
    # signed out everywhere and can't sign back in
    assert u.get("/auth/me").status_code == 401
    r = client.post("/api/v1/auth/login", json={"email": email, "password": PASSWORD, "captcha_token": "mock-ok"})
    assert r.status_code in (400, 401)
    row = db.query(User).filter(User.full_name == "Deleted user").one()
    assert row.phone is None and row.email.endswith("@deleted.goods.ng") and row.deleted_at is not None
    # the email can be used for a new account
    assert client.post("/api/v1/auth/register", json={"full_name": "Ada Again", "email": email,
                                                      "phone": "+2348099990000", "password": PASSWORD}).status_code == 201


def test_deletion_needs_password_and_confirmation(make_user):
    u = make_user()
    r = _delete(u, confirm="yes")
    assert r.status_code == 400 and r.json()["error"]["code"] == "confirmation_required"
    r = _delete(u, password="wrong-password")
    assert r.status_code == 400 and r.json()["error"]["code"] == "invalid_password"
    assert u.get("/auth/me").status_code == 200


def test_cannot_delete_with_an_open_order(paid_order):
    buyer, seller, _, _ = paid_order()
    for who in (buyer, seller):
        check = who.get("/users/me/deletion-check").json()
        assert check["can_delete"] is False and "open_orders" in [b["code"] for b in check["blockers"]]
        r = _delete(who)
        assert r.status_code == 409 and r.json()["error"]["code"] == "open_orders"


def test_seller_deletion_closes_store_and_listings(make_seller, make_product, client):
    s = make_seller(store="Ada Gadgets Hub")
    p = make_product(s)
    slug = s.seller["slug"]
    assert _delete(s).status_code == 204
    assert client.get(f"/api/v1/sellers/{slug}").status_code == 404
    assert client.get(f"/api/v1/products/{p['slug']}").status_code == 404


def test_staff_cannot_self_delete(make_admin):
    admin = make_admin(["sellers.verify"])
    r = _delete(admin)
    assert r.status_code == 409 and r.json()["error"]["code"] == "staff_account"


def test_export_contains_my_data_without_secrets(make_seller, make_product):
    s = make_seller("Ada Obi")
    make_product(s, title="Ada's export test phone")
    r = s.get("/users/me/export")
    assert r.status_code == 200
    assert "attachment" in r.headers["content-disposition"]
    data = r.json()
    assert data["account"]["full_name"] == "Ada Obi"
    assert data["seller"]["listings"][0]["title"] == "Ada's export test phone"
    text = json.dumps(data)
    assert "password_hash" not in text and "totp_secret_enc" not in text
