"""Error tracking (Sentry). Off unless SENTRY_DSN is set.

Privacy: no default PII, and request bodies, cookies, auth headers and query strings are scrubbed
before an event leaves the server — errors must never carry passwords, tokens, ID numbers or bank details.
"""

import logging

from app.core.config import settings

log = logging.getLogger("goodsng.monitoring")

_SENSITIVE_HEADERS = {"authorization", "cookie", "set-cookie", "x-anon-id", "idempotency-key"}


def scrub_event(event: dict, hint: dict | None = None) -> dict:
    request = event.get("request") or {}
    request.pop("data", None)
    request.pop("cookies", None)
    if request.get("query_string"):
        request["query_string"] = "[scrubbed]"
    headers = request.get("headers")
    if isinstance(headers, dict):
        for k in list(headers):
            if k.lower() in _SENSITIVE_HEADERS:
                headers[k] = "[scrubbed]"
    user = event.get("user")
    if isinstance(user, dict):
        event["user"] = {k: v for k, v in user.items() if k == "id"}
    return event


def init_monitoring(component: str) -> bool:
    if not settings.sentry_dsn:
        return False
    import sentry_sdk

    sentry_sdk.init(
        dsn=settings.sentry_dsn,
        environment=settings.environment,
        release=settings.release or None,
        server_name=component,
        # Collect nothing personal: no user info, bodies, SQL parameters or local variables
        # (a stack frame can hold a password or an account number).
        data_collection={
            "user_info": False,
            "http_bodies": [],
            "database_query_data": False,
            "stack_frame_variables": False,
        },
        traces_sample_rate=settings.sentry_traces_sample_rate,
        before_send=scrub_event,
    )
    log.info("sentry enabled (%s)", component)
    return True
