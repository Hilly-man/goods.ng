"""One-off, per-listing promotion packages.

Sellers can buy visibility for a single listing without subscribing to an account-level Premium
plan. Prices live in code as safe defaults and can be overridden by admins through the
`promotion_packages` PlatformSetting (a JSON list using the same shape).
"""

from decimal import Decimal

from sqlalchemy.orm import Session

from app.models import PlatformSetting

# Cheap ways in, better value per day the longer you promote. Boost Premium gives more than TOP (sponsored
# slots, Premium badge, automatic daily bump) so it costs a little more for the same length.
# `member_price` is what Premium subscribers pay: they already have most Boost features through their plan.
# Premium subscribers are only offered Boost (TOP is a subset of what their plan already includes).
DEFAULT_PACKAGES: list[dict] = [
    {"code": "top_3", "name": "TOP promo", "tier": "top", "days": 3, "price": "1499.00", "sort_order": 1,
     "tagline": "Featured for 3 days at the top of search, category and home."},
    {"code": "top_7", "name": "TOP promo", "tier": "top", "days": 7, "price": "3099.00", "sort_order": 2,
     "tagline": "Featured for 7 days at the top of search, category and home."},
    {"code": "top_14", "name": "TOP promo", "tier": "top", "days": 14, "price": "4499.00", "sort_order": 3,
     "tagline": "Featured for 14 days at the top of search, category and home."},
    {"code": "top_30", "name": "TOP promo", "tier": "top", "days": 30, "price": "5999.00", "sort_order": 4,
     "tagline": "Featured for 30 days — the best value per day."},
    {"code": "premium_7", "name": "Boost Premium", "tier": "premium", "days": 7, "price": "3999.00",
     "member_price": "1999.00", "sort_order": 5,
     "tagline": "Everything in TOP, plus sponsored slots, a Premium badge and a daily bump."},
    {"code": "premium_14", "name": "Boost Premium", "tier": "premium", "days": 14, "price": "5999.00",
     "member_price": "2999.00", "sort_order": 6,
     "tagline": "Everything in TOP, plus sponsored slots, a Premium badge and a daily bump."},
    {"code": "premium_28", "name": "Boost Premium", "tier": "premium", "days": 28, "price": "7999.00",
     "member_price": "3999.00", "sort_order": 7,
     "tagline": "Everything in TOP, plus sponsored slots, a Premium badge and a daily bump."},
]


def _normalise(item: dict) -> dict | None:
    try:
        code = str(item["code"]).strip()[:30]
        name = str(item["name"]).strip()[:60]
        tier = str(item["tier"]).strip().lower()
        days = int(item["days"])
        price = Decimal(str(item["price"]))
        tagline = str(item.get("tagline", "")).strip()[:200]
        sort_order = int(item.get("sort_order", 99))
        member_price = Decimal(str(item["member_price"])) if item.get("member_price") not in (None, "") else None
    except (KeyError, TypeError, ValueError, ArithmeticError):
        return None
    if not code or not name or tier not in ("top", "premium"):
        return None
    if not 1 <= days <= 365 or price <= 0:
        return None
    if member_price is not None and not 0 < member_price <= price:
        member_price = None
    return {"code": code, "name": name, "tier": tier, "days": days, "price": price, "member_price": member_price,
            "tagline": tagline, "sort_order": sort_order}


def offer_for(pkg: dict, premium: bool) -> dict | None:
    """The package as this seller may buy it, or None if it isn't offered to them.

    Premium subscribers get Boost at the member price and no TOP; everyone else gets the list price.
    """
    if premium:
        if pkg["tier"] != "premium":
            return None
        return {**pkg, "list_price": pkg["price"], "price": pkg["member_price"] or pkg["price"],
                "member": pkg["member_price"] is not None}
    return {**pkg, "list_price": pkg["price"], "member": False}


def get_packages(db: Session) -> list[dict]:
    row = db.get(PlatformSetting, "promotion_packages")
    raw = row.value if row and isinstance(row.value, list) and row.value else DEFAULT_PACKAGES
    out = [p for p in (_normalise(item) for item in raw if isinstance(item, dict)) if p]
    if not out:
        out = [p for p in (_normalise(item) for item in DEFAULT_PACKAGES) if p]
    return sorted(out, key=lambda p: p["sort_order"])


def get_package(db: Session, code: str) -> dict | None:
    return next((p for p in get_packages(db) if p["code"] == code), None)
