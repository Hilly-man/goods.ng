"""A business owner completes personal (identity) verification before business verification."""

import uuid

from tests.conftest import png_bytes


def _submit(s, level, doc, number=None):
    number = number or str(uuid.uuid4().int)[:11]
    return s.post("/sellers/me/verification", data={"level": level, "document_type": doc, "document_number": number,
                                                    "business_name": "Ada Ventures Ltd" if doc == "cac" else "",
                                                    "consent": "true"},
                  files={"file": ("doc.png", png_bytes(), "image/png")})


def _decide(admin, s, approve=True):
    rid = s.get("/sellers/me/verification").json()["requests"][0]["id"]
    return admin.post(f"/admin/verifications/{rid}/decide", {"approve": approve, "notes": "Checked by staff"})


def _as_business(s):
    r = s.patch("/sellers/me", {"seller_type": "business"})
    assert r.status_code == 200 and r.json()["seller_type"] == "business"


def test_new_sellers_are_individuals_by_default(make_seller):
    assert make_seller(verified=False).get("/sellers/me").json()["seller_type"] == "individual"


def test_individual_only_needs_personal_verification(make_seller, make_admin, make_product, client):
    s = make_seller(verified=False)
    admin = make_admin(["sellers.verify"])
    # an individual can list as soon as their phone is verified
    assert make_product(s)["status"] == "active"
    assert _submit(s, "identity_verified", "nin").status_code == 201
    assert _decide(admin, s).status_code == 200
    assert s.get("/sellers/me").json()["verification_level"] == "identity_verified"
    p = make_product(s)
    assert p["status"] == "active"
    assert client.get(f"/api/v1/products/{p['slug']}").json()["seller"]["seller_type"] == "individual"
    # business verification isn't for individuals
    r = _submit(s, "business_verified", "cac", "RC1234567")
    assert r.status_code == 400 and r.json()["error"]["code"] == "business_account_required"


def test_individual_can_become_a_business(make_seller, make_admin):
    s = make_seller(verified=False)
    admin = make_admin(["sellers.verify"])
    assert _submit(s, "identity_verified", "nin").status_code == 201
    assert _decide(admin, s).status_code == 200
    _as_business(s)
    assert _submit(s, "business_verified", "cac", "RC1234567").status_code == 201
    assert _decide(admin, s).status_code == 200
    assert s.get("/sellers/me").json()["verification_level"] == "business_verified"
    # a verified business can't quietly turn back into an individual
    r = s.patch("/sellers/me", {"seller_type": "individual"})
    assert r.status_code == 400 and r.json()["error"]["code"] == "business_verified_locked"


def test_seller_can_register_as_a_business(make_user):
    u = make_user()
    r = u.post("/sellers", {"seller_type": "business", "store_name": "Ada Ventures", "state": "Lagos", "city": "Ikeja"})
    assert r.status_code == 201, r.text
    assert r.json()["seller_type"] == "business"


def test_business_verification_needs_personal_first(make_seller):
    s = make_seller(verified=False)
    _as_business(s)
    r = _submit(s, "business_verified", "cac", "RC1234567")
    assert r.status_code == 400 and r.json()["error"]["code"] == "identity_required"


def test_personal_verification_rejects_a_cac_document(make_seller):
    r = _submit(make_seller(verified=False), "identity_verified", "cac", "RC1234567")
    assert r.status_code == 400 and r.json()["error"]["code"] == "personal_id_required"


def test_personal_then_business(make_seller, make_admin):
    s = make_seller(verified=False)
    _as_business(s)
    admin = make_admin(["sellers.verify"])
    assert _submit(s, "identity_verified", "nin").status_code == 201
    # still under review: business can't jump the queue
    assert _submit(s, "business_verified", "cac", "RC1234567").status_code in (400, 409)
    assert _decide(admin, s).status_code == 200
    assert s.get("/sellers/me").json()["verification_level"] == "identity_verified"

    assert _submit(s, "business_verified", "cac", "RC1234567").status_code == 201
    assert _decide(admin, s).status_code == 200
    assert s.get("/sellers/me").json()["verification_level"] == "business_verified"


def test_admin_cannot_approve_business_without_personal(db, make_seller, make_admin):
    """Defence in depth: even a business request that reached the queue can't be approved first."""
    from app.models import SellerProfile, SellerVerification
    from app.models.enums import VerificationLevel

    s = make_seller(verified=False)
    _as_business(s)
    seller = db.get(SellerProfile, s.seller["id"])
    db.add(SellerVerification(seller_id=seller.id, level_requested=VerificationLevel.BUSINESS, document_type="cac",
                              document_number_enc="x", document_number_last4="4567"))
    db.commit()
    admin = make_admin(["sellers.verify"])
    r = _decide(admin, s)
    assert r.status_code == 400 and r.json()["error"]["code"] == "identity_required"
    assert s.get("/sellers/me").json()["verification_level"] != "business_verified"
    # rejecting it is still allowed
    assert _decide(admin, s, approve=False).status_code == 200


def test_admin_cannot_approve_business_for_an_individual(db, make_seller, make_admin):
    from app.models import SellerProfile, SellerVerification
    from app.models.enums import VerificationLevel

    s = make_seller(verified=False)
    seller = db.get(SellerProfile, s.seller["id"])
    seller.verification_level = VerificationLevel.IDENTITY
    db.add(SellerVerification(seller_id=seller.id, level_requested=VerificationLevel.BUSINESS, document_type="cac",
                              document_number_enc="x", document_number_last4="4567"))
    db.commit()
    r = _decide(make_admin(["sellers.verify"]), s)
    assert r.status_code == 400 and r.json()["error"]["code"] == "business_account_required"
