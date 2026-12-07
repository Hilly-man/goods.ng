"""Anti-fraud rules: hard for scammers and impersonators to list, sell or get paid."""

import uuid

from tests.conftest import png_bytes


def _id(s, number=None, consent=True):
    data = {"level": "identity_verified", "document_type": "nin", "document_number": number or str(uuid.uuid4().int)[:11]}
    if consent:
        data["consent"] = "true"
    return s.post("/sellers/me/verification", data=data, files={"file": ("id.png", png_bytes(), "image/png")})


def _approve(admin, s):
    rid = s.get("/sellers/me/verification").json()["requests"][0]["id"]
    return admin.post(f"/admin/verifications/{rid}/decide", {"approve": True, "notes": "Name and photo match"})


def _code(r):
    return r.json()["error"]["code"]


def test_phone_must_be_verified_to_list(make_user, leaf_category):
    u = make_user(phone_verified=False)
    assert u.post("/sellers", {"store_name": "Ada Phones", "state": "Lagos", "city": "Ikeja"}).status_code == 201
    r = u.post("/seller/products", _listing_body(leaf_category))
    assert r.status_code == 403 and _code(r) == "phone_unverified"


def _listing_body(category_id):
    return {"title": "Apple iPhone 15 Pro Max 256GB", "description": "Brand new sealed device with warranty and receipt.",
            "category_id": category_id, "condition": "brand_new", "price": "1500000.00", "quantity": 1,
            "state": "Lagos", "city": "Ikeja",
            "delivery_options": [{"type": "pickup", "label": "Pickup", "fee": "0", "eta_days": 0}]}


def test_unverified_sellers_list_straight_away_but_show_as_not_verified(make_seller, make_product, client):
    s = make_seller(verified=False)
    listed = [make_product(s) for _ in range(4)]  # no review hold and no cap
    assert {p["status"] for p in listed} == {"active"}
    seller = client.get(f"/api/v1/products/{listed[0]['slug']}").json()["seller"]
    assert seller["verification_level"] in ("unverified", "phone_verified")


def test_contact_details_hidden_until_id_verified(client, make_seller, make_product, db):
    from app.models import SellerProfile
    from app.models.enums import VerificationLevel
    from tests.conftest import simulate_payment

    s = make_seller()  # ID-verified while setting up Premium contact options
    sub = s.post("/subscriptions", {"plan_code": "premium_monthly"}).json()
    simulate_payment(s, sub["payment_reference"])
    assert s.patch("/sellers/me", {"whatsapp_number": "08031234567", "whatsapp_enabled": True,
                                   "business_phone": "08031234567", "phone_enabled": True}).status_code == 200
    p = make_product(s)
    body = {"channel": "whatsapp", "product_id": p["id"], "acknowledged_warning": True}
    assert client.post(f"/api/v1/sellers/{s.seller['id']}/contact", json=body).status_code == 200

    db.get(SellerProfile, uuid.UUID(s.seller["id"])).verification_level = VerificationLevel.PHONE
    db.commit()
    seller = client.get(f"/api/v1/products/{p['slug']}").json()["seller"]
    assert seller["whatsapp_available"] is False and seller["phone_available"] is False
    for channel in ("whatsapp", "phone"):
        r = client.post(f"/api/v1/sellers/{s.seller['id']}/contact", json={**body, "channel": channel})
        assert r.status_code == 403 and _code(r) == "seller_not_verified"


def test_consent_is_required(make_seller):
    r = _id(make_seller(verified=False), consent=False)
    assert r.status_code == 400 and _code(r) == "consent_required"


def test_one_id_one_seller_account(make_seller, make_admin):
    a, b = make_seller(verified=False), make_seller(verified=False)
    assert _id(a, "22233344455").status_code == 201
    r = _id(b, "222-333-444-55")
    assert r.status_code == 400 and _code(r) == "document_in_use"


def test_admin_sees_duplicate_id_and_account_name(make_seller, make_admin):
    a = make_seller("Ada Obi", verified=False)
    assert _id(a, "55566677788").status_code == 201
    row = make_admin(["sellers.verify"]).get("/admin/verifications").json()["items"][0]
    assert row["seller"]["account_name"] == "Ada Obi" and row["id_used_by_other_sellers"] == 0 and row["consented_at"]


def test_fraud_suspension_blocks_the_id_from_new_accounts(make_seller, make_admin):
    admin = make_admin(["sellers.verify"])
    scammer = make_seller(verified=False)
    assert _id(scammer, "99988877766").status_code == 201
    assert _approve(admin, scammer).status_code == 200
    r = admin.post(f"/admin/sellers/{scammer.seller['id']}/suspend",
                   {"suspended": True, "fraud": True, "reason": "Took payment and never delivered"})
    assert r.status_code == 200 and r.json()["payouts_frozen"] is True
    comeback = make_seller(verified=False)
    r = _id(comeback, "99988877766")
    assert r.status_code == 403 and _code(r) == "document_blocked"


def test_store_names_cannot_impersonate(make_user, make_seller):
    u = make_user()
    for name in ["Goods.ng Official", "GoodsNG Support", "Verified Phones", "Customer Care Desk", "goods ng refunds"]:
        r = u.post("/sellers", {"store_name": name, "state": "Lagos", "city": "Ikeja"})
        assert r.status_code == 400 and _code(r) == "store_name_reserved", name
    make_seller(store="Mama Tolu Gadgets")
    r = u.post("/sellers", {"store_name": "mama-tolu GADGETS", "state": "Lagos", "city": "Ikeja"})
    assert r.status_code == 400 and _code(r) == "store_name_taken"
    s = make_seller()
    r = s.patch("/sellers/me", {"store_name": "Goods.ng Help Desk"})
    assert r.status_code == 400 and _code(r) == "store_name_reserved"


def test_business_verified_store_name_is_locked(make_seller, db):
    from app.models import SellerProfile
    from app.models.enums import VerificationLevel

    s = make_seller()
    db.get(SellerProfile, uuid.UUID(s.seller["id"])).verification_level = VerificationLevel.BUSINESS
    db.commit()
    r = s.patch("/sellers/me", {"store_name": "Totally Different Name"})
    assert r.status_code == 400 and _code(r) == "store_name_locked"


def test_payouts_need_an_approved_id(make_seller, db):
    from app.models import SellerProfile
    from app.models.enums import VerificationLevel

    s = make_seller()
    db.get(SellerProfile, uuid.UUID(s.seller["id"])).verification_level = VerificationLevel.PHONE
    db.commit()
    r = s.post("/seller/payouts", {"amount": "5000.00", "bank_account_id": str(uuid.uuid4())})
    assert r.status_code == 403 and _code(r) == "identity_required_for_payout"


def test_listing_reported_by_three_people_is_taken_down(make_seller, make_user, make_product, client):
    p = make_product(make_seller())
    for i in range(3):
        assert make_user(f"Buyer {i}").post("/users/reports", {"target_type": "product", "target_id": p["id"],
                                                         "reason": "Looks like a scam"}).status_code == 201
    assert client.get(f"/api/v1/products/{p['slug']}").status_code == 404


def test_repeat_reports_from_one_person_do_not_take_down(make_seller, make_user, make_product, client):
    p = make_product(make_seller())
    buyer = make_user()
    for _ in range(3):
        buyer.post("/users/reports", {"target_type": "product", "target_id": p["id"], "reason": "Scam"})
    assert client.get(f"/api/v1/products/{p['slug']}").status_code == 200



def test_bank_account_must_be_in_the_sellers_name(make_seller):
    s = make_seller("Chinedu Emeka Okafor")
    r = s.post("/seller/bank-accounts", {"bank_name": "GTBank", "account_name": "Musa Bello", "account_number": "0123456789"})
    assert r.status_code == 400 and _code(r) == "account_name_not_owner"
    r = s.post("/seller/bank-accounts", {"bank_name": "GTBank", "account_name": "OKAFOR CHINEDU E.",
                                         "account_number": "0123456789"})
    assert r.status_code == 201, r.text


def test_name_matching_rules():
    from app.modules.sellers.trust import names_match

    assert names_match("OKAFOR CHINEDU EMEKA", "Chinedu Okafor")
    assert names_match("Mrs Ada Obi", "Ada Obi")
    assert not names_match("Ada Bello", "Ada Obi")  # one shared name isn't enough
    assert not names_match("Okafor Stores Ltd", "Chinedu Okafor")
