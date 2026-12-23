"""Features switched off for launch and shown as "Coming soon" (COMING_SOON setting)."""

from fastapi import Depends

from app.core.config import settings
from app.core.errors import AppError

LABELS = {
    "checkout": "Protected checkout",
    "flex": "Goods Flex",
    "payouts": "Seller payouts",
    "premium": "Premium plans",
    "promotions": "Paid promotions",
}


class ComingSoon(AppError):
    status_code = 403
    code = "coming_soon"


def is_live(feature: str) -> bool:
    return feature not in settings.coming_soon


def ensure_live(feature: str) -> None:
    if not is_live(feature):
        raise ComingSoon(f"{LABELS[feature]} is coming soon.", details={"feature": feature})


def require_live(feature: str):
    """Route dependency: `dependencies=[require_live("checkout")]`."""
    if feature not in LABELS:
        raise ValueError(f"Unknown feature {feature!r}")
    return Depends(lambda: ensure_live(feature))
