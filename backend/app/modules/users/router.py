import uuid

from fastapi import APIRouter, File, Request, Response, UploadFile
from pydantic import BaseModel, Field

from app.core.cache import check_rate_limit
from app.core.config import settings
from app.core.deps import DB, CurrentUser
from app.core.security import clean_text
from app.core.time import utcnow
from app.integrations.storage import store_image
from app.models import NotificationPreference, Profile
from app.modules.auth.router import user_out
from app.modules.auth.schemas import UserOut
from app.modules.notifications.service import EVENTS, channels_for

router = APIRouter(prefix="/users", tags=["users"])


class ProfileIn(BaseModel):
    full_name: str | None = Field(None, min_length=2, max_length=120)
    bio: str | None = Field(None, max_length=1000)
    state: str | None = Field(None, max_length=60)
    city: str | None = Field(None, max_length=80)
    address: str | None = Field(None, max_length=300)


@router.patch("/me", response_model=UserOut)
def update_me(data: ProfileIn, user: CurrentUser, db: DB):
    if not user.profile:
        user.profile = Profile()
    if data.full_name:
        user.full_name = clean_text(data.full_name)
    if data.city is not None or data.state is not None:
        from app.modules.locations import canonical_city

        data.city = canonical_city(db, data.state or user.profile.state, data.city) if data.city else data.city
    for f in ("bio", "state", "city", "address"):
        v = getattr(data, f)
        if v is not None:
            setattr(user.profile, f, clean_text(v))
    db.commit()
    return user_out(db, user)


@router.post("/me/avatar", response_model=UserOut)
async def upload_avatar(user: CurrentUser, db: DB, file: UploadFile = File(...)):
    """Optional profile photo. The image is validated, EXIF-stripped and re-encoded to WebP by store_image."""
    check_rate_limit(f"avatar:{user.id}", 10, 3600)
    img = store_image(await file.read(), "avatars")
    if not user.profile:
        user.profile = Profile()
    user.profile.avatar_url = img.thumb_url
    db.commit()
    return user_out(db, user)


@router.delete("/me/avatar", response_model=UserOut)
def remove_avatar(user: CurrentUser, db: DB):
    if user.profile:
        user.profile.avatar_url = None
        db.commit()
    return user_out(db, user)


class PrefIn(BaseModel):
    event_type: str
    in_app: bool
    email: bool
    sms: bool


@router.get("/me/notification-preferences")
def get_prefs(user: CurrentUser, db: DB):
    return [{"event_type": e, **channels_for(db, user.id, e)} for e in EVENTS if e != "otp"]


@router.put("/me/notification-preferences")
def set_prefs(data: list[PrefIn], user: CurrentUser, db: DB):
    for p in data:
        if p.event_type not in EVENTS or p.event_type == "otp":
            continue
        pref = db.query(NotificationPreference).filter_by(user_id=user.id, event_type=p.event_type).one_or_none()
        if not pref:
            pref = NotificationPreference(user_id=user.id, event_type=p.event_type)
            db.add(pref)
        pref.in_app, pref.email, pref.sms = p.in_app, p.email, p.sms
    db.commit()
    return get_prefs(user, db)


class ReportIn(BaseModel):
    target_type: str = Field(pattern="^(product|seller|user|review)$")
    target_id: uuid.UUID
    reason: str = Field(min_length=3, max_length=60)
    details: str | None = Field(None, max_length=1000)


@router.post("/reports", status_code=201)
def report(data: ReportIn, user: CurrentUser, db: DB):
    """Report a listing, seller, user or review for moderation."""
    from app.core.cache import cache, check_rate_limit
    from app.core.security import clean_text as ct
    from app.models import Report

    check_rate_limit(f"report:{user.id}", 20, 86400)
    db.add(Report(reporter_id=user.id, target_type=data.target_type, target_id=data.target_id,
                  reason=ct(data.reason), details=ct(data.details)))
    db.flush()
    from app.modules.sellers.trust import maybe_auto_hold

    if maybe_auto_hold(db, data.target_type, data.target_id):
        cache.invalidate("feed:")
    db.commit()
    return {"reported": True}


# ---------------- account deletion & data export ----------------
class DeleteAccountIn(BaseModel):
    confirm: str = Field(description='Type "DELETE" to confirm')
    password: str | None = Field(None, max_length=200)


@router.get("/me/deletion-check")
def deletion_check(user: CurrentUser, db: DB):
    """Whether the account can be deleted now, and what to finish first if not."""
    from app.modules.users.account import deletion_blockers

    blockers = deletion_blockers(db, user)
    return {"can_delete": not blockers, "blockers": blockers}


@router.post("/me/delete", status_code=204)
def delete_me(data: DeleteAccountIn, request: Request, response: Response, user: CurrentUser, db: DB):
    """Permanently delete (anonymise) the signed-in account. Requires the password, or for accounts that
    only sign in with Google, the typed confirmation alone."""
    from app.core.deps import client_ip
    from app.core.errors import AppError
    from app.core.security import verify_password
    from app.modules.audit import audit
    from app.modules.auth.router import REFRESH_COOKIE
    from app.modules.users.account import delete_account, deletion_blockers

    check_rate_limit(f"account:delete:{user.id}", 5, 3600)
    if data.confirm.strip().upper() != "DELETE":
        raise AppError('Type DELETE to confirm', code="confirmation_required")
    if not user.google_sub or data.password:
        if not data.password or not verify_password(data.password, user.password_hash):
            raise AppError("Your password is incorrect", code="invalid_password")
    blockers = deletion_blockers(db, user)
    if blockers:
        raise AppError(blockers[0]["message"], code=blockers[0]["code"], status_code=409,
                       details={"blockers": blockers})
    # Recorded before the personal details are removed, so the deletion itself can be evidenced.
    audit(db, user, "account.delete", "user", user.id, {"seller": user.seller_profile is not None}, client_ip(request))
    delete_account(db, user)
    db.commit()
    response.delete_cookie(REFRESH_COOKIE, path=f"{settings.api_prefix}/auth")


@router.get("/me/export")
def export_me(user: CurrentUser, db: DB):
    """Download everything Goods.ng holds about you as JSON (NDPA 2023 data-subject access)."""
    import json

    from app.modules.users.account import export_data

    check_rate_limit(f"account:export:{user.id}", 5, 86400)
    body = json.dumps(export_data(db, user), indent=2, ensure_ascii=False)
    stamp = utcnow().strftime("%Y%m%d")
    return Response(body, media_type="application/json",
                    headers={"Content-Disposition": f'attachment; filename="goodsng-my-data-{stamp}.json"',
                             "Cache-Control": "no-store"})
