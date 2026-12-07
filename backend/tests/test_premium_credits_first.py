"""Credits first: Premium sellers use the free featured listings in their plan before any paid TOP promo."""

from tests.conftest import simulate_payment


def _premium(s, plan="premium_monthly"):
    r = s.post("/subscriptions", {"plan_code": plan})
    assert r.status_code == 201, r.text
    simulate_payment(s, r.json()["payment_reference"])


def _feature(s, p):
    return s.post("/subscriptions/feature-listing", {"product_id": p["id"]})


def test_free_seller_has_no_credits_and_can_buy_top(make_seller, make_product):
    s = make_seller()
    p = make_product(s)
    c = s.get("/promotions/credits").json()
    assert c == {"premium": False, "quota": 0, "used": 0, "remaining": 0, "days": 7, "period_end": None}
    assert s.post("/promotions", {"product_id": p["id"], "package_code": "top_7"}).status_code == 201


def test_credits_count_down_as_listings_are_featured(make_seller, make_product):
    s = make_seller()
    _premium(s)
    p = make_product(s)
    c = s.get("/promotions/credits").json()
    assert c["premium"] is True and (c["quota"], c["used"], c["remaining"]) == (3, 0, 3) and c["period_end"]

    assert _feature(s, p).status_code == 200
    c = s.get("/promotions/credits").json()
    assert (c["used"], c["remaining"]) == (1, 2)
    # /subscriptions/me reports the same numbers
    active = s.get("/subscriptions/me").json()["active"]
    assert (active["featured_used"], active["featured_remaining"]) == (1, 2)


def test_premium_seller_cannot_pay_while_credits_remain(make_seller, make_product):
    s = make_seller()
    _premium(s)
    products = [make_product(s, title=f"Credits first listing {i}") for i in range(4)]

    r = s.post("/promotions", {"product_id": products[0]["id"], "package_code": "top_7"})
    assert r.status_code == 409 and r.json()["error"]["code"] == "use_featured_credit"
    assert "3 free featured listings" in r.json()["error"]["message"]

    for p in products[:3]:
        assert _feature(s, p).status_code == 200
    # credits used up: Premium sellers move on to Boost at member prices, never TOP
    r = s.post("/promotions", {"product_id": products[3]["id"], "package_code": "top_7"})
    assert r.json()["error"]["code"] == "package_not_offered"


BOOST_DESC = "A long, detailed description with everything a serious buyer needs to know. " * 2


def _use_all_credits(s, make_product):
    for i in range(3):
        assert _feature(s, make_product(s, title=f"Credit spender listing {i}")).status_code == 200


def test_free_feature_is_a_boost_premium(make_seller, make_product):
    s = make_seller()
    _premium(s)
    p = make_product(s)
    r = _feature(s, p)
    assert r.status_code == 200 and r.json()["promoted_tier"] == "premium"
    row = next(i for i in s.get("/seller/products").json()["items"] if i["id"] == p["id"])
    assert row["is_featured"] is True and row["promoted_tier"] == "premium"


def test_options_menu_per_seller_type(make_seller, make_product):
    free = make_seller()
    o = free.get("/promotions/options").json()
    codes = [p["code"] for p in o["packages"]]
    assert codes == ["top_3", "top_7", "top_14", "top_30", "premium_7", "premium_14", "premium_28"]
    assert all(p["price"] == p["list_price"] and p["member"] is False for p in o["packages"])

    prem = make_seller()
    _premium(prem)
    o = prem.get("/promotions/options").json()
    assert o["credits"]["remaining"] == 3 and o["packages"] == []  # free features first, nothing to pay for

    _use_all_credits(prem, make_product)
    o = prem.get("/promotions/options").json()
    assert [(p["code"], p["price"], p["list_price"]) for p in o["packages"]] == [
        ("premium_7", "1999.00", "3999.00"), ("premium_14", "2999.00", "5999.00"), ("premium_28", "3999.00", "7999.00")]


def test_premium_seller_pays_member_price_for_boost(make_seller, make_product, db):
    from tests.test_promotions import _make_boost_eligible

    s = make_seller()
    _premium(s)
    p = make_product(s, description=BOOST_DESC)
    _make_boost_eligible(s, p, db)
    r = s.post("/promotions", {"product_id": p["id"], "package_code": "premium_28"})
    assert r.status_code == 409 and r.json()["error"]["code"] == "use_featured_credit"  # credits first

    _use_all_credits(s, make_product)
    r = s.post("/promotions", {"product_id": p["id"], "package_code": "premium_28"})
    assert r.status_code == 201, r.text
    assert r.json()["amount"] == "3999.00"
    simulate_payment(s, r.json()["payment_reference"])
    row = next(i for i in s.get("/seller/products").json()["items"] if i["id"] == p["id"])
    assert row["promoted_tier"] == "premium"

    # TOP isn't sold to Premium sellers: Boost at member price is cheaper and gives more
    other = make_product(s, title="Another premium seller listing")
    r = s.post("/promotions", {"product_id": other["id"], "package_code": "top_7"})
    assert r.status_code == 409 and r.json()["error"]["code"] == "package_not_offered"


def test_free_seller_pays_list_price_for_boost(make_seller, make_product, db):
    from tests.test_promotions import _make_boost_eligible

    s = make_seller()
    p = make_product(s, description=BOOST_DESC)
    _make_boost_eligible(s, p, db)
    r = s.post("/promotions", {"product_id": p["id"], "package_code": "premium_7"})
    assert r.status_code == 201 and r.json()["amount"] == "3999.00"


def test_credit_not_spent_on_already_featured_listing(make_seller, make_product):
    s = make_seller()
    _premium(s)
    p = make_product(s)
    assert _feature(s, p).status_code == 200
    r = _feature(s, p)
    assert r.status_code == 409 and r.json()["error"]["code"] == "already_featured"
    assert s.get("/promotions/credits").json()["used"] == 1
