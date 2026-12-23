from app.core import monitoring


def test_monitoring_off_without_dsn():
    assert monitoring.init_monitoring("api") is False


def test_events_are_scrubbed_of_secrets_and_pii():
    event = {
        "request": {
            "data": {"password": "Passw0rd!x"},
            "cookies": {"gng_rt": "secret"},
            "query_string": "token=abc",
            "headers": {"Authorization": "Bearer abc", "User-Agent": "x"},
        },
        "user": {"id": "u1", "email": "a@b.c", "ip_address": "1.2.3.4"},
    }
    out = monitoring.scrub_event(event)
    assert "data" not in out["request"] and "cookies" not in out["request"]
    assert out["request"]["query_string"] == "[scrubbed]"
    assert out["request"]["headers"]["Authorization"] == "[scrubbed]"
    assert out["request"]["headers"]["User-Agent"] == "x"
    assert out["user"] == {"id": "u1"}
