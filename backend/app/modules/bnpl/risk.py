"""Fraud controls for peer-to-peer Goods Flex.

A fake buyer/seller pair could otherwise finance a listing and cash the loan out. We block an
application when the two sides share a strong identity signal: BVN, phone number, bank account,
or the seller's store address matching the delivery address.
"""

import logging
import re

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.errors import AppError
from app.models import BankConnection, FlexProfile, SellerBankAccount, SellerProfile, User

log = logging.getLogger("goodsng.bnpl.risk")


def _norm(value: str | None) -> str:
    return re.sub(r"[^a-z0-9]", "", (value or "").lower())


def _phone(value: str | None) -> str:
    digits = re.sub(r"\D", "", value or "")
    return digits[-10:] if len(digits) >= 10 else digits


def collusion_signals(db: Session, buyer: User, seller: SellerProfile, address: dict | None) -> list[str]:
    signals: list[str] = []
    seller_user = seller.user

    buyer_phones = {_phone(buyer.phone)}
    seller_phones = {_phone(seller.business_phone), _phone(seller.whatsapp_number), _phone(seller_user.phone)}
    if buyer_phones & seller_phones - {""}:
        signals.append("shared_phone")

    buyer_flex = db.scalars(select(FlexProfile).where(FlexProfile.user_id == buyer.id)).first()
    seller_flex = db.scalars(select(FlexProfile).where(FlexProfile.user_id == seller.user_id)).first()
    if buyer_flex and seller_flex and buyer_flex.bvn_fingerprint and \
            buyer_flex.bvn_fingerprint == seller_flex.bvn_fingerprint:
        signals.append("shared_bvn")

    buyer_banks = db.scalars(select(BankConnection).where(
        BankConnection.user_id == buyer.id, BankConnection.status == "active")).all()
    seller_banks = db.scalars(select(SellerBankAccount).where(
        SellerBankAccount.seller_id == seller.id, SellerBankAccount.deleted_at.is_(None))).all()
    buyer_keys = {(_norm(b.bank_name), b.account_number_last4, _norm(b.account_name)) for b in buyer_banks}
    seller_keys = {(_norm(b.bank_name), b.account_number_last4, _norm(b.account_name)) for b in seller_banks}
    if buyer_keys & seller_keys:
        signals.append("shared_bank_account")

    store = _norm(" ".join(part for part in (seller.address, seller.city, seller.state) if part))
    if store and address:
        delivery = _norm(" ".join(str(address.get(k, "")) for k in ("street", "city", "state")))
        if delivery and store == delivery:
            signals.append("shared_address")

    return signals


def assert_no_collusion(db: Session, buyer: User, seller: SellerProfile, address: dict | None) -> None:
    if buyer.id == seller.user_id:
        raise AppError("You cannot finance your own listing", code="bnpl_collusion_risk")
    signals = collusion_signals(db, buyer, seller, address)
    if not signals:
        return
    # Log the signals for the risk team; do not expose which identity check failed to the applicant.
    log.warning("bnpl_collusion_blocked", extra={
        "buyer_id": str(buyer.id), "seller_id": str(seller.id), "signals": signals,
    })
    raise AppError(
        "This purchase cannot be financed because the buyer and seller accounts are linked. "
        "Use a different payment method or contact support.",
        code="bnpl_collusion_risk",
        status_code=409,
    )
