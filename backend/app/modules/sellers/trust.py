"""Anti-fraud and anti-impersonation rules for sellers.

Goods.ng exists to protect buyers *and* honest sellers, so the platform makes it hard for scammers
and impersonators to list, sell or get paid:

* a seller must verify their phone before listing;
* until their personal ID is approved, buyers see the seller as "Not verified" and never see their
  phone or WhatsApp — contact happens only through in-app chat, where it is recorded;
* one personal ID can back only one seller account, and IDs used by sellers suspended for fraud
  are blocked from coming back under a new account;
* store names can't pose as Goods.ng staff or copy another seller's name;
* payouts are released only to sellers whose personal ID has been approved;
* listings reported by several different people are taken down for review automatically.
"""
import re

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.errors import AppError, Forbidden
from app.models import Product, Report, SellerProfile, SellerVerification
from app.models.enums import ProductStatus, ReportStatus, VerificationLevel, VerificationStatus

PERSONALLY_VERIFIED = (VerificationLevel.IDENTITY, VerificationLevel.BUSINESS)
# Distinct people reporting one listing before it is taken down for review.
AUTO_HOLD_REPORTS = 3

# Words that would let a store pose as Goods.ng itself, its staff, or an official/verified account.
_RESERVED = [
    r"goods\s*[.\-_ ]?\s*ng", r"goodsng", r"\bgoods\s+team\b", r"\bofficial\b", r"\badmin(istrator)?\b",
    r"\bsupport\b", r"\bcustomer\s*(care|service)\b", r"\bhelp\s*desk\b", r"\bmoderator\b", r"\bstaff\b",
    r"\bverified\b", r"\bescrow\b", r"\brefunds?\b", r"\bsecurity\s+team\b",
]
_RESERVED_RE = re.compile("|".join(_RESERVED), re.IGNORECASE)


def _norm_name(name: str) -> str:
    return re.sub(r"[^a-z0-9]", "", name.lower())


def check_store_name(db: Session, name: str, seller_id=None) -> None:
    if _RESERVED_RE.search(name):
        raise AppError("Store names can't include words like \"Goods.ng\", \"official\", \"support\" or \"verified\" "
                       "— they could be used to impersonate us or our staff", code="store_name_reserved")
    key = _norm_name(name)
    if not key:
        raise AppError("Choose a store name with letters or numbers", code="store_name_invalid")
    stmt = select(SellerProfile.id).where(
        func.regexp_replace(func.lower(SellerProfile.store_name), "[^a-z0-9]", "", "g") == key)
    if seller_id is not None:
        stmt = stmt.where(SellerProfile.id != seller_id)
    if db.scalars(stmt).first():
        raise AppError("Another seller already uses this store name. Choose a different name", code="store_name_taken")


def is_id_verified(seller: SellerProfile) -> bool:
    return seller.verification_level in PERSONALLY_VERIFIED


def contact_visible(seller: SellerProfile) -> bool:
    """Buyers only ever see a seller's phone or WhatsApp once the seller's personal ID is approved.
    Unverified sellers can still list and sell, but buyers reach them through in-app chat only."""
    return is_id_verified(seller)


def require_can_list(seller: SellerProfile) -> None:
    """Check a seller may publish a listing. Every seller must have verified their phone; ID-unverified
    sellers can list freely but are shown to buyers as not verified and their contact details stay hidden."""
    if not seller.user.phone_verified:
        raise Forbidden("Verify your phone number before listing items", code="phone_unverified")


def check_identity_document(db: Session, seller: SellerProfile, doc_hash: str) -> None:
    """One personal ID backs one seller account; IDs of sellers suspended for fraud can't return."""
    rows = db.execute(select(SellerVerification.seller_id, SellerVerification.status, SellerProfile.suspended_for_fraud)
                      .join(SellerProfile, SellerProfile.id == SellerVerification.seller_id)
                      .where(SellerVerification.document_number_hash == doc_hash,
                             SellerVerification.seller_id != seller.id)).all()
    if any(suspended for _, _, suspended in rows):
        raise Forbidden("This ID can't be used on Goods.ng. Contact support if you think this is a mistake",
                        code="document_blocked")
    if any(status in (VerificationStatus.PENDING, VerificationStatus.APPROVED) for _, status, _ in rows):
        raise AppError("This ID is already linked to another seller account. Each person may have only one",
                       code="document_in_use")


def require_identity_for_payout(seller: SellerProfile) -> None:
    if seller.verification_level not in PERSONALLY_VERIFIED:
        raise Forbidden("Complete personal ID verification before withdrawing money", code="identity_required_for_payout")


def maybe_auto_hold(db: Session, target_type: str, target_id) -> bool:
    """Take a listing down for review once enough different people have reported it."""
    if target_type != "product":
        return False
    reporters = db.scalar(select(func.count(func.distinct(Report.reporter_id))).where(
        Report.target_type == "product", Report.target_id == target_id, Report.status == ReportStatus.OPEN)) or 0
    if reporters < AUTO_HOLD_REPORTS:
        return False
    p = db.get(Product, target_id)
    if not p or p.status != ProductStatus.ACTIVE:
        return False
    p.status = ProductStatus.PENDING_REVIEW
    return True


_NAME_NOISE = {"mr", "mrs", "miss", "ms", "dr", "chief", "alhaji", "alhaja", "engr", "ltd", "limited", "plc",
               "enterprise", "enterprises", "nig", "nigeria", "and", "co", "company", "ventures", "global", "the"}


def _name_tokens(name: str) -> set[str]:
    return {t for t in re.findall(r"[a-z0-9]+", name.lower()) if len(t) > 1 and t not in _NAME_NOISE}


def names_match(account_name: str, owner_name: str) -> bool:
    """Bank account names are often SURNAME FIRSTNAME MIDDLENAME, so compare words, not order:
    at least two of the owner's names (or their only name) must appear in the account name."""
    acct, owner = _name_tokens(account_name), _name_tokens(owner_name)
    if not acct or not owner:
        return False
    return len(acct & owner) >= min(2, len(owner))


def payout_names(db: Session, seller: SellerProfile) -> list[str]:
    """Names a seller's payout account may be in: their own, or their approved registered business name."""
    names = [seller.user.full_name]
    if seller.seller_type == "business":
        names += [n for n in db.scalars(select(SellerVerification.business_name).where(
            SellerVerification.seller_id == seller.id, SellerVerification.status == VerificationStatus.APPROVED,
            SellerVerification.level_requested == VerificationLevel.BUSINESS)) if n]
    return names


def check_payout_account_name(db: Session, seller: SellerProfile, account_name: str) -> None:
    if not any(names_match(account_name, n) for n in payout_names(db, seller)):
        raise AppError("Payouts can only go to a bank account in your own name"
                       + (" or your verified business's name" if seller.seller_type == "business" else "")
                       + ". The account name must match the name on your Goods.ng account",
                       code="account_name_not_owner")
