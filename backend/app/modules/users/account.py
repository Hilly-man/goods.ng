"""Account deletion and personal-data export (NDPA 2023; Apple/Google store rules).

Deleting an account anonymises it rather than erasing rows: orders, payments, payouts, refunds and
Goods Flex records must be kept to meet legal, tax and lending obligations, and seller verification and
fraud records are kept to stop the same person returning to defraud users (see the Privacy Policy).
Everything that identifies or contacts the person is removed, the account can no longer sign in, and
any store and listings disappear from the marketplace.

Deletion is refused while money or obligations are still in flight, so nobody can walk away from an
open order, a Goods Flex plan they still owe, or funds sitting in their seller wallet.
"""
import secrets
import uuid
from datetime import date, datetime
from decimal import Decimal

from sqlalchemy import delete, or_, select
from sqlalchemy.orm import Session

from app.core.security import hash_password
from app.core.time import utcnow
from app.models import (
    BnplApplication,
    Conversation,
    Favourite,
    InterestSignal,
    Message,
    Negotiation,
    Notification,
    NotificationPreference,
    Offer,
    Order,
    OtpCode,
    Payment,
    Payout,
    Product,
    Promotion,
    RefreshToken,
    Report,
    Review,
    SellerBankAccount,
    SellerProfile,
    SellerVerification,
    Subscription,
    User,
)
from app.models.enums import BnplStatus, EscrowStatus, ProductStatus, SubscriptionStatus

# Orders in these states are finished (or never paid) and don't stop an account being deleted.
SETTLED_ORDER = (EscrowStatus.PENDING_PAYMENT, EscrowStatus.COMPLETED, EscrowStatus.REFUNDED, EscrowStatus.CANCELLED)
# Goods Flex plans the user still owes money on.
OWING_FLEX = (BnplStatus.ACCEPTED, BnplStatus.ACTIVE, BnplStatus.DEFAULTED)


def _seller(db: Session, user: User) -> SellerProfile | None:
    return db.scalars(select(SellerProfile).where(SellerProfile.user_id == user.id)).first()


def deletion_blockers(db: Session, user: User) -> list[dict]:
    """Reasons the account can't be deleted yet, each with a code and a plain-English next step."""
    blockers = []
    if user.is_staff:
        blockers.append({"code": "staff_account",
                         "message": "Staff accounts are closed by a super admin, not from the app."})
    seller = _seller(db, user)
    open_orders = or_(Order.buyer_id == user.id, Order.seller_id == seller.id) if seller else Order.buyer_id == user.id
    if db.scalars(select(Order.id).where(open_orders, Order.status.notin_(SETTLED_ORDER))).first():
        blockers.append({"code": "open_orders",
                         "message": "You have orders that aren't finished yet (in progress, disputed or awaiting a "
                                    "refund). Complete or cancel them first."})
    if db.scalars(select(BnplApplication.id).where(BnplApplication.user_id == user.id,
                                                   BnplApplication.status.in_(OWING_FLEX))).first():
        blockers.append({"code": "flex_plan_active",
                         "message": "You still have a Goods Flex plan to pay off. Finish paying it first."})
    if seller:
        from app.modules.wallet import service as wallet

        summary = wallet.summary(db, seller)
        owed = sum(Decimal(summary[k]) for k in ("in_escrow", "clearing", "available", "on_hold", "pending_payouts"))
        if owed > 0:
            blockers.append({"code": "wallet_balance",
                             "message": f"Your seller wallet still holds ₦{owed:,.2f}. Withdraw it (or wait for "
                                        "it to clear) before deleting your account."})
    return blockers


def delete_account(db: Session, user: User) -> None:
    """Anonymise the account. Call only when deletion_blockers() is empty; the caller commits."""
    now = utcnow()
    tag = user.id.hex
    user.email = f"deleted-{tag}@deleted.goods.ng"
    user.phone = None
    user.full_name = "Deleted user"
    user.password_hash = hash_password(secrets.token_urlsafe(32))  # nobody can sign in with it
    user.google_sub = None
    user.email_verified = user.phone_verified = False
    user.totp_secret_enc, user.totp_enabled_at, user.totp_recovery_hashes = None, None, []
    user.is_active = False
    user.deleted_at = now
    user.token_version += 1  # invalidate every access token
    if user.profile:
        p = user.profile
        p.avatar_url = p.bio = p.state = p.city = p.address = None

    for model in (RefreshToken, OtpCode, NotificationPreference, Favourite, InterestSignal, Notification):
        db.execute(delete(model).where(model.user_id == user.id))

    seller = _seller(db, user)
    if seller:
        seller.store_name = "Closed store"
        seller.slug = f"closed-{tag[:12]}"
        seller.description = seller.logo_url = seller.banner_url = None
        seller.business_phone = seller.whatsapp_number = seller.address = seller.website = None
        seller.business_hours = None
        seller.whatsapp_enabled = seller.phone_enabled = False
        seller.is_suspended = True  # hides the storefront and every listing
        for p in db.scalars(select(Product).where(Product.seller_id == seller.id, Product.deleted_at.is_(None))):
            p.deleted_at = now
            if p.status == ProductStatus.ACTIVE:
                p.status = ProductStatus.INACTIVE
        for a in db.scalars(select(SellerBankAccount).where(SellerBankAccount.seller_id == seller.id,
                                                            SellerBankAccount.deleted_at.is_(None))):
            a.deleted_at = now
            a.is_default = False
        for s in db.scalars(select(Subscription).where(Subscription.seller_id == seller.id,
                                                       Subscription.status.in_([SubscriptionStatus.ACTIVE,
                                                                                SubscriptionStatus.PENDING_PAYMENT]))):
            s.status = SubscriptionStatus.CANCELLED


# ---------------- export ----------------
# Columns never exported: secrets, encrypted values and keyed fingerprints.
_HIDDEN = ("password", "_enc", "_hash", "hashes", "totp", "token", "secret")


def _plain(v):
    if isinstance(v, (datetime, date)):
        return v.isoformat()
    if isinstance(v, (Decimal, uuid.UUID)):
        return str(v)
    if hasattr(v, "value"):
        return v.value
    return v


def _row(obj) -> dict:
    out = {}
    for col in obj.__table__.columns:
        if any(h in col.key for h in _HIDDEN):
            continue
        out[col.key] = _plain(getattr(obj, col.key))
    return out


def _rows(db: Session, stmt) -> list[dict]:
    return [_row(r) for r in db.scalars(stmt)]


def export_data(db: Session, user: User) -> dict:
    """Everything Goods.ng holds about the user, in a portable JSON document."""
    seller = _seller(db, user)
    convo_ids = [c.id for c in db.scalars(select(Conversation).where(
        or_(Conversation.buyer_id == user.id, Conversation.seller_user_id == user.id)))]
    data = {
        "exported_at": utcnow().isoformat(),
        "about": "Your personal data held by Goods.ng, provided under the Nigeria Data Protection Act 2023. "
                 "Identity numbers are shown masked; contact privacy@goods.ng with any questions.",
        "account": _row(user),
        "profile": _row(user.profile) if user.profile else None,
        "notification_preferences": _rows(db, select(NotificationPreference).where(
            NotificationPreference.user_id == user.id)),
        "orders_as_buyer": _rows(db, select(Order).where(Order.buyer_id == user.id)),
        "payments": _rows(db, select(Payment).where(Payment.user_id == user.id)),
        "conversations": _rows(db, select(Conversation).where(Conversation.id.in_(convo_ids))),
        "messages": _rows(db, select(Message).where(Message.conversation_id.in_(convo_ids))),
        "negotiations": _rows(db, select(Negotiation).where(Negotiation.buyer_id == user.id)),
        "offers_made": _rows(db, select(Offer).where(Offer.made_by_user_id == user.id)),
        "reviews_written": _rows(db, select(Review).where(Review.reviewer_id == user.id)),
        "saved_listings": _rows(db, select(Favourite).where(Favourite.user_id == user.id)),
        "notifications": _rows(db, select(Notification).where(Notification.user_id == user.id)),
        "reports_made": _rows(db, select(Report).where(Report.reporter_id == user.id)),
        "goods_flex_applications": _rows(db, select(BnplApplication).where(BnplApplication.user_id == user.id)),
    }
    from app.models import BankConnection, CreditAssessment, FlexProfile, Guarantor

    data["goods_flex_profile"] = _rows(db, select(FlexProfile).where(FlexProfile.user_id == user.id))
    data["goods_flex_bank_connections"] = _rows(db, select(BankConnection).where(BankConnection.user_id == user.id))
    data["goods_flex_credit_assessments"] = _rows(db, select(CreditAssessment).where(
        CreditAssessment.user_id == user.id))
    data["goods_flex_guarantors"] = _rows(db, select(Guarantor).where(Guarantor.user_id == user.id))
    if seller:
        data["seller"] = {
            "profile": _row(seller),
            "listings": _rows(db, select(Product).where(Product.seller_id == seller.id)),
            "orders_as_seller": _rows(db, select(Order).where(Order.seller_id == seller.id)),
            "verifications": _rows(db, select(SellerVerification).where(SellerVerification.seller_id == seller.id)),
            "bank_accounts": _rows(db, select(SellerBankAccount).where(SellerBankAccount.seller_id == seller.id)),
            "payouts": _rows(db, select(Payout).where(Payout.seller_id == seller.id)),
            "subscriptions": _rows(db, select(Subscription).where(Subscription.seller_id == seller.id)),
            "promotions": _rows(db, select(Promotion).where(Promotion.seller_id == seller.id)),
            "reviews_received": _rows(db, select(Review).where(Review.seller_id == seller.id)),
        }
    return data
