"""Price slash: an optional "was" price shown crossed out next to the current price."""


def _patch(api, p, body):
    return api.patch(f"/seller/products/{p['id']}", body)


def test_listing_without_slash_has_no_discount(make_seller, make_product):
    p = make_product(make_seller())
    assert p["compare_at_price"] is None and p["discount_percent"] is None


def test_create_with_slash_shows_on_card_and_detail(client, make_seller, make_product):
    p = make_product(make_seller(), price="120000.00", compare_at_price="150000.00")
    assert p["compare_at_price"] == "150000.00" and p["discount_percent"] == 20

    detail = client.get(f"/api/v1/products/{p['slug']}").json()
    assert detail["compare_at_price"] == "150000.00" and detail["discount_percent"] == 20
    card = next(i for i in client.get("/api/v1/products").json()["items"] if i["id"] == p["id"])
    assert card["compare_at_price"] == "150000.00" and card["discount_percent"] == 20


def test_discount_is_rounded_down(make_seller, make_product):
    # 1/3 off is 33.3% — never advertised as 34%
    p = make_product(make_seller(), price="100000.00", compare_at_price="150000.00")
    assert p["discount_percent"] == 33


def test_invalid_slashes_rejected(make_seller, make_product, leaf_category):
    s = make_seller()
    p = make_product(s, price="100000.00")
    for was, why in (("100000.00", "equal"), ("90000.00", "lower"), ("100500.00", "under 1%"), ("1500000.00", "over 90%")):
        r = _patch(s, p, {"compare_at_price": was})
        assert r.status_code == 400, why
        assert r.json()["error"]["code"] == "invalid_compare_at_price", why
    # same rule on create
    r = s.post("/seller/products", {**{k: p[k] for k in ("title", "description", "condition", "state", "city")},
                                    "category_id": leaf_category, "price": "100000", "compare_at_price": "50000"})
    assert r.status_code == 400


def test_slash_then_cut_price_again_and_clear(make_seller, make_product):
    s = make_seller()
    p = make_product(s, price="200000.00")
    r = _patch(s, p, {"price": "150000.00", "compare_at_price": "200000.00"})
    assert r.status_code == 200, r.text
    assert r.json()["discount_percent"] == 25
    # a further cut keeps the original "was" price
    r = _patch(s, p, {"price": "100000.00"})
    assert r.json()["compare_at_price"] == "200000.00" and r.json()["discount_percent"] == 50
    # null removes the slash
    r = _patch(s, p, {"compare_at_price": None})
    assert r.json()["compare_at_price"] is None and r.json()["discount_percent"] is None


def test_price_edits_drop_a_slash_that_no_longer_holds(make_seller, make_product):
    s = make_seller()
    p = make_product(s, price="150000.00", compare_at_price="200000.00")
    # raising the price to (or past) the "was" price ends the sale
    r = _patch(s, p, {"price": "200000.00"})
    assert r.status_code == 200 and r.json()["compare_at_price"] is None
    # a price drop on its own never invents a slash
    r = _patch(s, p, {"price": "180000.00"})
    assert r.json()["compare_at_price"] is None


def test_on_sale_filter_and_facet(client, make_seller, make_product):
    s = make_seller()
    make_product(s, title="Samsung Galaxy A55 Sale", price="300000", compare_at_price="350000")
    make_product(s, title="Samsung Galaxy A35 Full Price", price="250000")

    r = client.get("/api/v1/products", params={"on_sale": True})
    assert [i["title"] for i in r.json()["items"]] == ["Samsung Galaxy A55 Sale"]
    facets = client.get("/api/v1/products/facets").json()
    assert facets["flags"]["on_sale"] == 1


def test_admin_can_set_and_validate_slash(make_seller, make_product, make_admin):
    p = make_product(make_seller(), price="100000.00")
    admin = make_admin(["listings.moderate"])
    r = admin.patch(f"/admin/products/{p['id']}", {"compare_at_price": "125000.00"})
    assert r.status_code == 200, r.text
    assert r.json()["compare_at_price"] == "125000.00"
    assert admin.patch(f"/admin/products/{p['id']}", {"compare_at_price": "90000.00"}).status_code == 400
