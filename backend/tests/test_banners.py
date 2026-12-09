from datetime import timedelta

from app.core.time import utcnow
from tests.conftest import png_bytes

BANNER = {"eyebrow": "Detty December", "title": "Up to 30% off phones this week", "body": "Verified sellers only.",
          "cta_label": "Shop phones", "link_url": "/search?q=phones", "theme": "lime"}


def test_admin_creates_and_public_sees_banner(client, make_admin):
    admin = make_admin(["promotions.manage"])
    r = admin.post("/admin/banners", BANNER)
    assert r.status_code == 201, r.text
    live = client.get("/api/v1/banners").json()
    assert [b["title"] for b in live] == [BANNER["title"]]
    assert live[0]["link_url"] == "/search?q=phones" and live[0]["theme"] == "lime"


def test_permission_required(make_user, make_admin):
    assert make_user().post("/admin/banners", BANNER).status_code == 403
    assert make_admin(["users.manage"]).post("/admin/banners", BANNER).status_code == 403
    assert make_admin(["users.manage"]).get("/admin/banners").status_code == 403


def test_inactive_and_scheduled_banners_are_hidden(client, make_admin):
    admin = make_admin(["promotions.manage"])
    now = utcnow()
    admin.post("/admin/banners", {**BANNER, "title": "Switched off", "is_active": False})
    admin.post("/admin/banners", {**BANNER, "title": "Starts tomorrow",
                                  "starts_at": (now + timedelta(days=1)).isoformat()})
    admin.post("/admin/banners", {**BANNER, "title": "Already ended",
                                  "starts_at": (now - timedelta(days=3)).isoformat(),
                                  "ends_at": (now - timedelta(days=1)).isoformat()})
    admin.post("/admin/banners", {**BANNER, "title": "Running now", "ends_at": (now + timedelta(days=1)).isoformat()})
    assert [b["title"] for b in client.get("/api/v1/banners").json()] == ["Running now"]
    assert len(admin.get("/admin/banners").json()) == 4


def test_update_reorder_delete_refresh_public_list(client, make_admin):
    admin = make_admin(["promotions.manage"])
    a = admin.post("/admin/banners", {**BANNER, "title": "First banner"}).json()
    b = admin.post("/admin/banners", {**BANNER, "title": "Second banner"}).json()
    assert [x["title"] for x in client.get("/api/v1/banners").json()] == ["First banner", "Second banner"]

    assert admin.post("/admin/banners/reorder", {"ids": [b["id"], a["id"]]}).status_code == 200
    assert [x["title"] for x in client.get("/api/v1/banners").json()] == ["Second banner", "First banner"]

    r = admin.patch(f"/admin/banners/{a['id']}", {**BANNER, "title": "First, renamed", "is_active": False})
    assert r.status_code == 200
    assert [x["title"] for x in client.get("/api/v1/banners").json()] == ["Second banner"]

    assert admin.delete(f"/admin/banners/{b['id']}").status_code == 204
    assert client.get("/api/v1/banners").json() == []
    assert admin.post("/admin/banners/reorder", {"ids": [b["id"]]}).status_code == 400


def test_unsafe_links_and_bad_windows_rejected(make_admin):
    admin = make_admin(["promotions.manage"])
    for link in ["javascript:alert(1)", "//evil.example", "http://plain.example", "data:text/html,hi", "flex"]:
        assert admin.post("/admin/banners", {**BANNER, "link_url": link}).status_code == 422, link
    assert admin.post("/admin/banners", {**BANNER, "link_url": "https://partner.example/promo"}).status_code == 201
    now = utcnow()
    r = admin.post("/admin/banners", {**BANNER, "starts_at": now.isoformat(),
                                      "ends_at": (now - timedelta(hours=1)).isoformat()})
    assert r.status_code == 422
    assert admin.post("/admin/banners", {**BANNER, "theme": "neon"}).status_code == 422


def test_banner_image_upload_and_remove(client, make_admin):
    admin = make_admin(["promotions.manage"])
    b = admin.post("/admin/banners", BANNER).json()
    r = admin.post(f"/admin/banners/{b['id']}/image", files={"file": ("promo.png", png_bytes(800, 400), "image/png")})
    assert r.status_code == 200, r.text
    assert r.json()["image_url"].endswith(".webp")
    assert client.get("/api/v1/banners").json()[0]["image_url"] == r.json()["image_url"]
    r = admin.delete(f"/admin/banners/{b['id']}/image")
    assert r.status_code == 200 and r.json()["image_url"] is None
    bad = admin.post(f"/admin/banners/{b['id']}/image", files={"file": ("x.png", b"not an image", "image/png")})
    assert bad.status_code in (400, 422)
