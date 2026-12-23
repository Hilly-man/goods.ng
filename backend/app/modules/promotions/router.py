import uuid

from fastapi import APIRouter
from pydantic import BaseModel, Field

from app.core.deps import DB, CurrentSeller, CurrentUser
from app.core.features import require_live
from app.modules.promotions import service
from app.modules.promotions.packages import get_packages, offer_for
from app.modules.subscriptions.premium import featured_credits

router = APIRouter(tags=["promotions"])


def _money(v):
    return f"{v:.2f}" if v is not None else None


def _pkg_out(p: dict) -> dict:
    return {**p, **{k: _money(p[k]) for k in ("price", "member_price", "list_price") if k in p}}


@router.get("/promotions/credits")
def credits(seller: CurrentSeller, db: DB):
    """Free featured listings included in the seller's Premium plan for the current period."""
    return featured_credits(db, seller.id)


@router.get("/promotions/options")
def options(seller: CurrentSeller, db: DB):
    """What this seller can do to promote a listing right now — the menu the apps should show.

    Credits first: a Premium seller with free features left is offered only those (each one is a free
    Boost Premium for `credits.days`). Once they are used, Premium sellers get Boost at member prices;
    everyone else gets the full TOP and Boost Premium menu at list prices.
    """
    c = featured_credits(db, seller.id)
    if c["premium"] and c["remaining"]:
        packages = []
    else:
        packages = [o for o in (offer_for(p, c["premium"]) for p in get_packages(db)) if o]
    return {"credits": c, "packages": [_pkg_out(p) for p in packages]}


@router.get("/promotions/packages")
def packages(db: DB):
    """The public price list for one-off, single-listing promotions (list and Premium member prices)."""
    return [_pkg_out(p) for p in get_packages(db)]


class PromoteIn(BaseModel):
    product_id: uuid.UUID
    package_code: str = Field(min_length=2, max_length=30)


@router.post("/promotions", status_code=201, dependencies=[require_live("promotions")])
def promote(data: PromoteIn, seller: CurrentSeller, user: CurrentUser, db: DB):
    return service.create(db, seller, user, data.product_id, data.package_code)
