"""A dispute can end in a partial refund: part back to the buyer (out of the seller's share), the rest
released to the seller. It needs a second admin's approval, like any dispute refund."""

from decimal import Decimal

from app.models import EscrowTransaction, Payment
from app.modules.ledger import service as ledger


def _disputed(paid_order):
    buyer, seller, _, order = paid_order()
    oid = order["id"]
    seller.post(f"/orders/{oid}/accept")
    seller.post(f"/orders/{oid}/dispatch", {"carrier": "GIG", "tracking_reference": "T1"})
    r = buyer.post(f"/orders/{oid}/disputes", {"reason": "damaged",
                                               "description": "Screen arrived cracked in one corner, still works."})
    return buyer, seller, oid, r.json()["disputes"][0]["id"]


def test_partial_refund_splits_the_money(db, paid_order, make_admin):
    buyer, seller, oid, dispute_id = _disputed(paid_order)
    esc = db.query(EscrowTransaction).filter_by(order_id=oid).one()
    total, seller_share, platform = esc.amount, esc.seller_amount, esc.platform_amount
    refund = Decimal("1000.00")

    resolver = make_admin(["disputes.resolve", "refunds.approve"])
    approver = make_admin(["refunds.approve"])
    res = resolver.post(f"/admin/disputes/{dispute_id}/resolve",
                        {"outcome": "partial_refund", "refund_amount": "1000.00",
                         "notes": "Minor damage: buyer keeps the item with a partial refund."})
    assert res.status_code == 200, res.text
    assert res.json()["status"] == "resolved_split"
    assert buyer.get(f"/orders/{oid}").json()["status"] == "refund_pending"

    refund_id = resolver.get("/admin/refunds", params={"status": "pending_approval"}).json()["items"][0]["id"]
    assert resolver.post(f"/admin/refunds/{refund_id}/approve").json()["error"]["code"] == "four_eyes"
    ok = approver.post(f"/admin/refunds/{refund_id}/approve")
    assert ok.status_code == 200 and ok.json()["status"] == "completed"

    assert buyer.get(f"/orders/{oid}").json()["status"] == "completed"
    db.expire_all()
    esc = db.query(EscrowTransaction).filter_by(order_id=oid).one()
    assert esc.refunded_amount == refund
    assert esc.seller_amount == seller_share - refund
    assert esc.platform_amount == platform
    assert esc.seller_amount + esc.platform_amount + esc.refunded_amount == total
    pay = db.query(Payment).filter_by(order_id=oid).one()
    assert pay.amount_refunded == refund and pay.status.value == "partially_refunded"

    tb = ledger.trial_balance(db)
    assert tb["balanced"], tb
    assert ledger.balance(db, ledger.seller_payable(esc.order.seller_id)[0]) == seller_share - refund
    recon = make_admin(["payments.view"]).get("/admin/reconciliation").json()
    assert recon["ledger_balanced"] and recon["obligations_match_open_escrow"]
    assert recon["missing_settlement_entries"] == []


def test_partial_refund_amount_must_be_less_than_seller_share(db, paid_order, make_admin):
    _, _, oid, dispute_id = _disputed(paid_order)
    esc = db.query(EscrowTransaction).filter_by(order_id=oid).one()
    resolver = make_admin(["disputes.resolve"])
    for amount in (None, str(esc.seller_amount), str(esc.amount)):
        body = {"outcome": "partial_refund", "notes": "Trying an amount that is not a partial refund."}
        if amount:
            body["refund_amount"] = amount
        r = resolver.post(f"/admin/disputes/{dispute_id}/resolve", body)
        assert r.status_code == 400 and r.json()["error"]["code"] == "invalid_refund_amount", r.text


def test_rejected_partial_refund_returns_to_dispute(db, paid_order, make_admin):
    buyer, _, oid, dispute_id = _disputed(paid_order)
    resolver = make_admin(["disputes.resolve"])
    approver = make_admin(["refunds.approve"])
    resolver.post(f"/admin/disputes/{dispute_id}/resolve",
                  {"outcome": "partial_refund", "refund_amount": "500", "notes": "Small partial refund for the scratch."})
    refund_id = approver.get("/admin/refunds", params={"status": "pending_approval"}).json()["items"][0]["id"]
    r = approver.post(f"/admin/refunds/{refund_id}/reject", {"reason": "Evidence doesn't support any refund."})
    assert r.status_code == 200, r.text
    assert buyer.get(f"/orders/{oid}").json()["status"] == "disputed"
