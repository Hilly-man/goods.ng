"""Best-practice guards for Goods Flex: fees, KYC gating, collusion and partner webhooks."""

import hashlib
import hmac
import json
import random

from app.core.config import settings
from app.models import BnplApplication, LedgerTransaction, Payment
from app.modules.ledger import service as ledger
from tests.test_flex import ADDRESS, apply, setup_flex


def new_bvn() -> str:
    return str(random.randint(10**10, 10**11 - 1))


# ---------------- fees ----------------
def test_quote_includes_booking_and_merchant_fees(make_seller, make_product):
    from datetime import date
    from decimal import Decimal as D

    import app.integrations.bnpl as bnpl_mod

    make_product(make_seller())
    option = bnpl_mod.get_financing_provider().quote(D("1000000"), date.today())[0]
    assert option.booking_fee == D("18000.00")   # 3% of 600k financed
    assert option.merchant_fee == D("24000.00")  # 4% of 600k financed
    assert option.as_dict()["due_today"] == str(option.down_payment + option.booking_fee)


def test_down_payment_and_settlement_are_booked_once(make_user, make_seller, make_product, db):
    seller, buyer = make_seller(), make_user()
    setup_flex(buyer)
    p = make_product(seller, title=f"Fee phone {random.randint(1, 10**6)}", price="200000")
    a = apply(buyer, p).json()
    pay = buyer.post(f"/bnpl/applications/{a['id']}/accept", {"accept_terms": True}).json()
    simulate = buyer.post(f"/dev/mock-provider/payments/{pay['payment_reference']}/simulate", {"outcome": "success"})
    assert simulate.status_code == 200

    ag = db.query(BnplApplication).filter_by(id=a["id"]).one().agreement
    assert ag.down_payment_paid_at is not None
    assert ag.settlement_status == "received" and ag.settled_at is not None
    assert ag.settlement_reference
    # The buyer is charged the booking fee with the down payment.
    payment = db.query(Payment).filter_by(bnpl_application_id=ag.application_id,
                                          purpose="bnpl_down_payment").one()
    assert payment.amount == ag.down_payment + ag.booking_fee

    from app.models import Order

    order = db.get(Order, ag.application.order_id)
    kinds = {t.kind for t in db.query(LedgerTransaction).filter(
        LedgerTransaction.reference.in_([str(order.id), order.order_number, order.order_number])).all()}
    assert "bnpl_down_funding" in kinds
    assert "bnpl_lender_settlement" in kinds
    assert "bnpl_merchant_fee_topup" in kinds
    assert ledger.balance(db, ledger.BNPL_BOOKING_REVENUE[0]) == ag.booking_fee
    assert ledger.balance(db, ledger.BNPL_MERCHANT_FEES[0]) == ag.merchant_fee
    assert ledger.trial_balance(db)["balanced"] is True


# ---------------- seller KYC gate ----------------
def test_flex_requires_verified_seller_with_track_record(monkeypatch, make_seller, make_product):
    seller = make_seller(verified=False)
    base = make_product(seller)  # created while the gate is disabled for the general test suite
    monkeypatch.setattr(settings, "bnpl_seller_gate_enabled", True)
    r = seller.post("/seller/products", {
        "title": "Unverified Flex listing", "description": "A long enough description for a listing.",
        "category_id": base["category"]["id"], "condition": "brand_new",
        "price": "100000", "state": "Lagos", "city": "Ikeja",
        "delivery_options": [{"type": "pickup", "label": "Pickup", "fee": "0", "eta_days": 0}],
        "bnpl_enabled": True, "bnpl_terms_accepted": True,
    })
    assert r.status_code == 400 and r.json()["error"]["code"] == "bnpl_seller_unverified"


# ---------------- collusion ----------------
def test_collusion_blocks_shared_delivery_address(make_user, make_seller, make_product, db):
    seller, buyer = make_seller(), make_user()
    seller.patch("/sellers/me", {"address": ADDRESS["street"], "state": ADDRESS["state"], "city": ADDRESS["city"]})
    setup_flex(buyer)
    p = make_product(seller, title=f"Collusion phone {random.randint(1, 10**6)}", price="200000")
    r = apply(buyer, p)
    assert r.status_code == 409 and r.json()["error"]["code"] == "bnpl_collusion_risk"


# ---------------- partner webhooks ----------------
def _signed(payload: dict) -> tuple[bytes, dict]:
    body = json.dumps(payload).encode()
    sig = hmac.new(settings.mock_provider_secret.encode(), body, hashlib.sha512).hexdigest()
    return body, {"X-Mock-Signature": sig}


def test_collusion_signing_header_required(client, make_user, make_seller, make_product, db, monkeypatch):
    import app.integrations.bnpl as bnpl_mod

    monkeypatch.setattr(bnpl_mod.MockFinancingProvider, "settlement_mode", "webhook")
    seller, buyer = make_seller(), make_user()
    setup_flex(buyer)
    p = make_product(seller, title=f"Hook phone {random.randint(1, 10**6)}", price="200000")
    a = apply(buyer, p).json()
    pay = buyer.post(f"/bnpl/applications/{a['id']}/accept", {"accept_terms": True}).json()
    buyer.post(f"/dev/mock-provider/payments/{pay['payment_reference']}/simulate", {"outcome": "success"})

    app_row = db.query(BnplApplication).filter_by(id=a["id"]).one()
    ag = app_row.agreement
    order_id = app_row.order_id
    assert buyer.get(f"/orders/{order_id}").json()["status"] == "pending_payment"  # not funded yet
    assert ag.settlement_status == "pending"

    payload = {"id": "evt_test_settlement", "event": "settlement.funded",
               "data": {"application_ref": app_row.provider_application_ref,
                        "amount": str(ag.financed_amount - ag.merchant_fee),
                        "currency": "NGN", "settlement_reference": "STL-TEST-1"}}
    assert client.post("/api/v1/bnpl/webhooks/mock", content=json.dumps(payload)).status_code == 403
    body, headers = _signed(payload)
    r = client.post("/api/v1/bnpl/webhooks/mock", content=body, headers=headers)
    assert r.status_code == 200 and r.json()["status"] == "ok"
    db.refresh(ag)
    assert ag.settlement_status == "received" and ag.settlement_reference == "STL-TEST-1"
    assert buyer.get(f"/orders/{order_id}").json()["status"] == "awaiting_seller"
    # Retries are safe.
    assert client.post("/api/v1/bnpl/webhooks/mock", content=body, headers=headers).json()["status"] == "duplicate"


def test_loan_cancelled_webhook_refunds_down_payment(client, make_user, make_seller, make_product, db, monkeypatch):
    import app.integrations.bnpl as bnpl_mod

    monkeypatch.setattr(bnpl_mod.MockFinancingProvider, "settlement_mode", "webhook")
    seller, buyer = make_seller(), make_user()
    setup_flex(buyer)
    p = make_product(seller, title=f"Cancel phone {random.randint(1, 10**6)}", price="200000")
    a = apply(buyer, p).json()
    pay = buyer.post(f"/bnpl/applications/{a['id']}/accept", {"accept_terms": True}).json()
    buyer.post(f"/dev/mock-provider/payments/{pay['payment_reference']}/simulate", {"outcome": "success"})

    app_row = db.query(BnplApplication).filter_by(id=a["id"]).one()
    ag = app_row.agreement
    payload = {"id": "evt_cancel_1", "event": "loan.cancelled",
               "data": {"application_ref": app_row.provider_application_ref}}
    body, headers = _signed(payload)
    r = client.post("/api/v1/bnpl/webhooks/mock", content=body, headers=headers)
    assert r.status_code == 200 and r.json()["status"] == "ok"

    db.refresh(ag)
    db.refresh(app_row)
    assert app_row.status == "cancelled"
    assert buyer.get(f"/orders/{app_row.order_id}").json()["status"] == "cancelled"
    payment = db.query(Payment).filter_by(bnpl_application_id=ag.application_id,
                                          purpose="bnpl_down_payment").one()
    assert payment.status == "refunded"
    assert ledger.balance(db, ledger.BNPL_BOOKING_REVENUE[0]) == 0
