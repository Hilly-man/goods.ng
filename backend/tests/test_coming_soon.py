"""COMING_SOON switches money features off for a launch before the licensed partners are live."""

import pytest

from app.core.config import Settings, settings

ALL = ["checkout", "flex", "payouts", "premium", "promotions"]


@pytest.fixture
def coming_soon(monkeypatch):
    def _set(features):
        monkeypatch.setattr(settings, "coming_soon", list(features))
    return _set


def test_features_endpoint_lists_switched_off_features(client, coming_soon):
    assert client.get("/api/v1/features").json()["coming_soon"] == []
    coming_soon(["promotions", "checkout"])
    body = client.get("/api/v1/features").json()
    assert body["coming_soon"] == ["checkout", "promotions"]
    assert body["labels"]["checkout"] == "Protected checkout"


def test_switched_off_features_are_refused(make_seller, make_user, make_product, coming_soon):
    seller = make_seller()
    product = make_product(seller)
    buyer = make_user("Buyer")
    coming_soon(ALL)

    attempts = [
        (buyer, "/checkout/quote", {"product_id": product["id"], "quantity": 1}),
        (buyer, "/checkout", {"product_id": product["id"], "quantity": 1}),
        (buyer, "/negotiations", {"product_id": product["id"], "amount": "1400000.00"}),
        (buyer, "/bnpl/applications", {"product_id": product["id"]}),
        (seller, "/seller/payouts", {"amount": "5000.00"}),
        (seller, "/seller/bank-accounts", {"bank_code": "058", "account_number": "0123456789"}),
        (seller, "/subscriptions", {"plan": "premium"}),
        (seller, "/promotions", {"product_id": product["id"], "package_code": "top_7"}),
    ]
    for api, url, body in attempts:
        r = api.post(url, body)
        assert r.status_code == 403, (url, r.status_code, r.text)
        assert r.json()["error"]["code"] == "coming_soon", url


def test_browsing_and_listing_still_work(make_seller, make_user, make_product, client, coming_soon):
    coming_soon(ALL)
    seller = make_seller()
    product = make_product(seller)
    assert product["id"]
    listing = client.get(f"/api/v1/products/{product['slug']}").json()
    assert listing["bnpl_enabled"] is False  # no Flex badge while Flex is coming soon
    assert listing["protected_checkout_enabled"] is False  # older apps hide "Buy safely" too


def test_checkout_works_when_live(make_seller, make_user, make_product, coming_soon):
    coming_soon(["flex"])
    seller = make_seller()
    product = make_product(seller)
    r = make_user("Buyer").post("/checkout/quote", {"product_id": product["id"], "quantity": 1})
    assert r.status_code == 200, r.text


def _prod(**kw):
    return Settings(environment="production", **kw)


def _problems(s):
    try:
        s.validate_for_production()
    except RuntimeError as e:
        return str(e)
    return ""


def test_production_allows_mock_providers_only_for_switched_off_features():
    assert "licensed escrow partner" in _problems(_prod())
    assert "PAYMENT_PROVIDER cannot be 'mock'" in _problems(_prod())
    p = _problems(_prod(coming_soon=ALL))
    for phrase in ("PAYMENT_PROVIDER cannot", "escrow partner", "financing partner", "open-banking", "payout partner"):
        assert phrase not in p, phrase
    assert "financing partner" in _problems(_prod(coming_soon=["checkout", "payouts", "premium", "promotions"]))


def test_production_needs_a_private_mock_webhook_secret():
    assert "MOCK_PROVIDER_SECRET" in _problems(_prod(coming_soon=ALL))
    assert "MOCK_PROVIDER_SECRET" not in _problems(_prod(coming_soon=ALL, mock_provider_secret="x" * 40))


def test_coming_soon_accepts_comma_separated_env(monkeypatch):
    monkeypatch.setenv("COMING_SOON", "checkout, flex")
    assert Settings().coming_soon == ["checkout", "flex"]


def test_home_banners_for_switched_off_features_are_hidden(client, db, coming_soon):
    from app.core.cache import cache
    from app.models import HomeBanner

    for title, link in [("Protection", "/buyer-protection"), ("Flex", "/flex/about"), ("Phones", "/search?q=phones")]:
        db.add(HomeBanner(title=title, link_url=link, theme="forest", is_active=True, sort_order=0))
    db.commit()
    cache.delete("banners:home")

    titles = lambda: {b["title"] for b in client.get("/api/v1/banners").json()}  # noqa: E731
    assert {"Protection", "Flex", "Phones"} <= titles()
    coming_soon(["checkout", "flex"])
    assert "Phones" in titles() and not {"Protection", "Flex"} & titles()


def test_owner_still_sees_stored_settings_so_saving_keeps_them(make_seller, make_product, client, coming_soon):
    coming_soon(ALL)
    seller = make_seller()
    product = make_product(seller)
    mine = seller.get(f"/seller/products/{product['id']}").json()
    assert mine["protected_checkout_enabled"] is True
    seller.patch(f"/seller/products/{product['id']}", {"title": "Apple iPhone 15 Pro Max 256GB Blue",
                                                     "protected_checkout_enabled": mine["protected_checkout_enabled"]})
    coming_soon([])
    assert client.get(f"/api/v1/products/{product['slug']}").json()["protected_checkout_enabled"] is True
