"""Home page promo banners: public list plus admin CRUD (Admin → Home banners)."""

import re
import uuid
from datetime import datetime
from typing import Literal

from fastapi import APIRouter, Depends, File, Request, UploadFile
from pydantic import BaseModel, Field, field_validator, model_validator
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.core.cache import cache
from app.core.deps import DB, client_ip, require_admin_2fa, require_permission
from app.core.errors import AppError, NotFound
from app.core.features import is_live
from app.core.security import clean_text
from app.core.time import utcnow
from app.integrations.storage import delete_stored_image, store_image
from app.models import HomeBanner, User
from app.models.enums import AdminPermission
from app.modules.audit import audit

router = APIRouter(tags=["banners"])
CACHE_KEY = "banners:home"
CACHE_TTL = 60  # scheduled banners appear/disappear within a minute

# Same-site path ("/flex/about", "/search?q=phones") or an https link. Nothing else (no javascript:, data:, //host).
_LINK = re.compile(r"^(/(?!/)[^\s]*|https://[^\s/]+[^\s]*)$")


def banner_out(b: HomeBanner) -> dict:
    return {
        "id": str(b.id), "eyebrow": b.eyebrow, "title": b.title, "body": b.body, "cta_label": b.cta_label,
        "link_url": b.link_url, "theme": b.theme, "image_url": b.image_url, "sort_order": b.sort_order,
        "is_active": b.is_active,
        "starts_at": b.starts_at.isoformat() if b.starts_at else None,
        "ends_at": b.ends_at.isoformat() if b.ends_at else None,
    }


def live_banners(db: Session) -> list[dict]:
    cached = cache.get_json(CACHE_KEY)
    if cached is not None:
        return cached
    now = utcnow()
    rows = db.scalars(
        select(HomeBanner)
        .where(HomeBanner.is_active.is_(True),
               or_(HomeBanner.starts_at.is_(None), HomeBanner.starts_at <= now),
               or_(HomeBanner.ends_at.is_(None), HomeBanner.ends_at > now))
        .order_by(HomeBanner.sort_order, HomeBanner.created_at)
    ).all()
    out = [banner_out(b) for b in rows]
    cache.set_json(CACHE_KEY, out, ttl=CACHE_TTL)
    return out


# Pages that only make sense once a feature is live. Banners linking to them are hidden while the
# feature is "Coming soon", so a launch never advertises something users can't do yet.
FEATURE_PAGES = {
    "checkout": ("/buyer-protection", "/checkout"),
    "flex": ("/flex",),
    "premium": ("/premium",),
}


def _promotes_switched_off_feature(link_url: str) -> bool:
    path = link_url.split("?")[0].split("#")[0]
    return any(not is_live(f) and any(path == p or path.startswith(p + "/") for p in pages)
               for f, pages in FEATURE_PAGES.items())


@router.get("/banners")
def list_banners(db: DB):
    """Banners currently showing on the home page, in order."""
    return [b for b in live_banners(db) if not _promotes_switched_off_feature(b["link_url"])]


# ---------------- admin ----------------
class BannerIn(BaseModel):
    eyebrow: str | None = Field(None, max_length=40)
    title: str = Field(min_length=3, max_length=120)
    body: str | None = Field(None, max_length=300)
    cta_label: str | None = Field(None, max_length=40)
    link_url: str = Field(min_length=1, max_length=500)
    theme: Literal["forest", "lime", "light"] = "forest"
    is_active: bool = True
    starts_at: datetime | None = None
    ends_at: datetime | None = None

    @field_validator("eyebrow", "title", "body", "cta_label")
    @classmethod
    def _clean(cls, v: str | None) -> str | None:
        v = clean_text(v.strip()) if v else None
        return v or None

    @field_validator("link_url")
    @classmethod
    def _link(cls, v: str) -> str:
        v = v.strip()
        if not _LINK.match(v):
            raise ValueError("Use a page on this site starting with / (e.g. /flex/about) or a full https:// link")
        return v

    @model_validator(mode="after")
    def _window(self):
        if self.starts_at and self.ends_at and self.ends_at <= self.starts_at:
            raise ValueError("The end date must be after the start date")
        return self


class ReorderIn(BaseModel):
    ids: list[uuid.UUID] = Field(max_length=100)


admin = APIRouter(prefix="/admin/banners", tags=["admin"], dependencies=[Depends(require_admin_2fa)])
perm = Depends(require_permission(AdminPermission.PROMOTIONS_MANAGE))


def _get(db: Session, banner_id: uuid.UUID) -> HomeBanner:
    b = db.get(HomeBanner, banner_id)
    if not b:
        raise NotFound("Banner not found")
    return b


def _changed(db: Session) -> None:
    db.commit()
    cache.invalidate("banners:")


@admin.get("")
def admin_list(db: DB, user: User = perm):
    rows = db.scalars(select(HomeBanner).order_by(HomeBanner.sort_order, HomeBanner.created_at)).all()
    return [banner_out(b) for b in rows]


@admin.post("", status_code=201)
def admin_create(data: BannerIn, request: Request, db: DB, user: User = perm):
    last = db.scalars(select(HomeBanner.sort_order).order_by(HomeBanner.sort_order.desc())).first()
    b = HomeBanner(**data.model_dump(), sort_order=(last + 1) if last is not None else 0)
    db.add(b)
    db.flush()
    audit(db, user, "banner.create", "banner", b.id, data.model_dump(mode="json"), client_ip(request))
    _changed(db)
    return banner_out(b)


@admin.patch("/{banner_id}")
def admin_update(banner_id: uuid.UUID, data: BannerIn, request: Request, db: DB, user: User = perm):
    b = _get(db, banner_id)
    for k, v in data.model_dump().items():
        setattr(b, k, v)
    audit(db, user, "banner.update", "banner", b.id, data.model_dump(mode="json"), client_ip(request))
    _changed(db)
    return banner_out(b)


@admin.delete("/{banner_id}", status_code=204)
def admin_delete(banner_id: uuid.UUID, request: Request, db: DB, user: User = perm):
    b = _get(db, banner_id)
    key = b.image_key
    audit(db, user, "banner.delete", "banner", b.id, {"title": b.title}, client_ip(request))
    db.delete(b)
    _changed(db)
    if key:
        delete_stored_image(key)


@admin.post("/reorder")
def admin_reorder(data: ReorderIn, request: Request, db: DB, user: User = perm):
    rows = {b.id: b for b in db.scalars(select(HomeBanner)).all()}
    if set(data.ids) != set(rows) or len(data.ids) != len(rows):
        raise AppError("Send every banner id exactly once", code="reorder_mismatch")
    for i, bid in enumerate(data.ids):
        rows[bid].sort_order = i
    audit(db, user, "banner.reorder", "banner", None, {"ids": [str(i) for i in data.ids]}, client_ip(request))
    _changed(db)
    return [banner_out(rows[i]) for i in data.ids]


@admin.post("/{banner_id}/image")
async def admin_image(banner_id: uuid.UUID, request: Request, db: DB, file: UploadFile = File(...),
                      user: User = perm):
    """Optional background photo. Validated, virus-scanned and re-encoded to WebP like every upload."""
    b = _get(db, banner_id)
    stored = store_image(await file.read(), "banners")
    old = b.image_key
    b.image_url, b.image_key = stored.url, stored.key
    audit(db, user, "banner.image", "banner", b.id, {}, client_ip(request))
    _changed(db)
    if old:
        delete_stored_image(old)
    return banner_out(b)


@admin.delete("/{banner_id}/image")
def admin_remove_image(banner_id: uuid.UUID, request: Request, db: DB, user: User = perm):
    b = _get(db, banner_id)
    old = b.image_key
    b.image_url = b.image_key = None
    audit(db, user, "banner.image_remove", "banner", b.id, {}, client_ip(request))
    _changed(db)
    if old:
        delete_stored_image(old)
    return banner_out(b)


router.include_router(admin)
