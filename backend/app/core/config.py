import json
from decimal import Decimal
from functools import lru_cache
from typing import Annotated, Literal

from pydantic import field_validator, model_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict


class Settings(BaseSettings):
    """All configuration comes from environment variables (or a local .env in development)."""

    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    environment: Literal["development", "test", "staging", "production"] = "development"
    app_name: str = "Goods.ng API"
    api_prefix: str = "/api/v1"
    frontend_url: str = "http://localhost:3000"
    admin_url: str | None = None  # admin console origin, e.g. https://admin.goods.ng (used in staff invites)
    public_api_url: str = "http://localhost:8000"
    # NoDecode: accept both comma-separated values and a JSON array (platform env vars vary).
    cors_origins: Annotated[list[str], NoDecode] = ["http://localhost:3000"]

    database_url: str = "postgresql+psycopg://localhost/goodsng_dev"
    # Per-process pool. Total connections = (pool_size + max_overflow) x workers x replicas,
    # so tune these against the database's max_connections (or PgBouncer's pool size).
    db_pool_size: int = 10
    db_max_overflow: int = 20
    db_pool_timeout: int = 30
    db_statement_timeout_ms: int = 15000
    # Production must use an encrypted DB connection (sslmode=require/verify-full in DATABASE_URL).
    # Only set false for a private network where TLS is terminated elsewhere.
    database_require_ssl: bool = True
    redis_url: str | None = None

    # Auth
    jwt_secret: str = "dev-only-change-me-please-0123456789abcdef"
    jwt_algorithm: Literal["HS256", "HS384", "HS512"] = "HS256"  # never "none"/asymmetric confusion
    access_token_minutes: int = 15
    refresh_token_days: int = 30
    otp_ttl_minutes: int = 10
    otp_max_attempts: int = 5
    otp_secret: str = "dev-only-otp-pepper"
    # Fernet key for encrypting sensitive KYC data at rest. Generate with Fernet.generate_key().
    data_encryption_key: str = "dev-only:TZ_CTlCrVYuqeNWlywx7e9lU2Q4kOeByWp3nQ-2L25U="

    # Providers. "mock" providers are for development and automated testing only.
    payment_provider: Literal["mock", "paystack", "flutterwave"] = "mock"
    escrow_provider: Literal["mock"] = "mock"
    bnpl_provider: Literal["mock"] = "mock"
    bank_data_provider: Literal["mock", "mono"] = "mock"
    paystack_secret_key: str | None = None
    flutterwave_secret_key: str | None = None
    flutterwave_webhook_hash: str | None = None
    mock_provider_secret: str = "mock-webhook-signing-secret"
    # Goods Flex (BNPL) operating rules. The licensed partner may override its own terms.
    bnpl_booking_fee_rate: Decimal = Decimal("0.03")  # buyer booking fee on the financed amount
    bnpl_merchant_fee_rate: Decimal = Decimal("0.04")  # lender merchant fee on the financed amount
    bnpl_seller_gate_enabled: bool = True  # only KYC-verified sellers with a track record may offer Flex
    bnpl_min_seller_sales: int = 3
    # Mono Connect (open banking). Both keys come from the Mono dashboard.
    mono_secret_key: str | None = None
    # Google sign-in (OIDC). Without credentials, development/test use a clearly-labelled mock consent page
    # and staging/production hide the button.
    google_client_id: str | None = None
    google_client_secret: str | None = None
    # Mobile apps sign in with Google natively and send the ID token. Its audience is the iOS client ID
    # (iOS) or the web client ID above (Android, via serverClientId). Comma-separated in the environment.
    google_ios_client_id: str | None = None
    # "I'm not a robot" check on sign-in for devices that haven't signed in within 24h (or after failed attempts).
    # recaptcha = Google reCAPTCHA v2 checkbox · turnstile = Cloudflare Turnstile · mock = dev-only · off = disabled
    captcha_provider: Literal["off", "mock", "recaptcha", "turnstile"] = "mock"
    captcha_site_key: str | None = None
    captcha_secret_key: str | None = None
    mono_public_key: str | None = None
    # Ads: Meta Conversions API token (secret — env only) and optional token protecting the product feeds.
    meta_capi_access_token: str | None = None
    meta_graph_version: str = "v21.0"
    feed_token: str | None = None
    mono_base_url: str = "https://api.withmono.com"

    # Notifications
    email_provider: Literal["console", "smtp", "postmark", "resend"] = "console"
    sms_provider: Literal["console", "termii"] = "console"
    termii_api_key: str | None = None
    termii_sender_id: str = "GoodsNG"
    termii_base_url: str = "https://api.ng.termii.com"
    smtp_host: str | None = None
    smtp_port: int = 587
    smtp_username: str | None = None
    smtp_password: str | None = None
    smtp_from: str | None = None
    postmark_server_token: str | None = None
    postmark_from: str | None = None
    resend_api_key: str | None = None
    resend_from: str | None = None

    # Error tracking (Sentry). Empty DSN = off.
    sentry_dsn: str | None = None
    sentry_traces_sample_rate: float = 0.0
    release: str | None = None  # e.g. the git SHA, set by the deploy

    # Upload malware scanning
    antivirus_provider: Literal["off", "mock", "clamav"] = "off"
    clamav_host: str = "127.0.0.1"
    clamav_port: int = 3310
    clamav_socket: str | None = None
    clamav_timeout_seconds: float = 15.0

    # Storage
    storage_backend: Literal["local", "s3", "vercel-blob"] = "local"
    local_media_dir: str = "media"
    media_base_url: str = "/media"  # relative: served via the frontend rewrite; set to a CDN URL in production
    s3_bucket: str | None = None
    s3_private_bucket: str | None = None
    s3_endpoint_url: str | None = None
    aws_default_region: str | None = None
    max_upload_mb: int = 8
    # Storage cap per seller. Each photo is re-encoded to a bounded WebP, so a count cap also
    # bounds bytes. Includes photos on soft-deleted listings until they are hard-deleted.
    max_images_per_seller: int = 200
    # Soft-deleted listings (and their photo files) are purged by the worker after this many days.
    deleted_listing_retention_days: int = 30

    # Marketplace economics (defaults; overridable through platform settings)
    platform_commission_rate: Decimal = Decimal("0.05")
    protection_fee_rate: Decimal = Decimal("0.015")
    protection_fee_cap: Decimal = Decimal("5000.00")
    offer_ttl_hours: int = 48
    accepted_offer_checkout_hours: int = 24
    unpaid_order_ttl_minutes: int = 60
    auto_release_days: int = 3
    # Seller wallet: released funds clear for this long before they can be withdrawn, so a buyer can
    # raise a post-delivery complaint. Payouts are executed by the licensed partner, never by us.
    seller_payout_hold_hours: int = 24
    min_payout_amount: Decimal = Decimal("1000.00")
    payout_provider: Literal["mock"] = "mock"
    delivery_provider: Literal["mock"] = "mock"
    # Shared secret for the /internal/cron endpoint (Vercel Cron or an external scheduler).
    cron_secret: str | None = None

    rate_limit_per_minute: int = 240
    # Coarse ceiling per public IP, as a multiple of the per-user/device limit. Keeps a client
    # from dodging limits by rotating its anonymous id, while still allowing shared carrier NAT.
    rate_limit_ip_multiplier: int = 20
    rate_limit_multiplier: int = 1  # dev/test only (e.g. 50 for E2E runs); must be 1 in staging/production

    # Only trust X-Forwarded-For when the direct peer is one of these CIDRs (your load balancer).
    # Empty means ignore the header entirely, which is the safe default.
    trusted_proxy_cidrs: Annotated[list[str], NoDecode] = []

    # Refuse to let admins use the admin API until TOTP 2FA is enabled. Required in production.
    admin_2fa_required: bool = False

    # Features switched off and shown as "Coming soon" (comma-separated or a JSON array), e.g. for a
    # public launch before the licensed partners are live. Their write endpoints return 403
    # `coming_soon`, and GET /features tells the website and apps what to label.
    #   checkout   – protected checkout, orders and offers (needs the payment/escrow partner)
    #   flex       – Goods Flex instalments (needs the licensed lender)
    #   payouts    – seller bank accounts and withdrawals (needs the payout partner)
    #   premium    – paid Premium plans
    #   promotions – paid TOP/Boost promotions
    coming_soon: Annotated[list[Literal["checkout", "flex", "payouts", "premium", "promotions"]], NoDecode] = []

    @field_validator("cors_origins", "trusted_proxy_cidrs", "coming_soon", mode="before")
    @classmethod
    def split_origins(cls, v):
        if isinstance(v, str):
            v = v.strip()
            if v.startswith("["):
                return json.loads(v)
            return [o.strip() for o in v.split(",") if o.strip()]
        return v

    @field_validator("database_url", mode="before")
    @classmethod
    def normalize_database_url(cls, v):
        """Accept the URL shapes used by managed platforms (Render, Heroku, Railway).

        SQLAlchemy defaults a bare ``postgresql://`` URL to psycopg2, which this project does
        not install. Normalise it to the psycopg (v3) driver so a platform-provided
        connection string works without a manual edit.
        """
        if isinstance(v, str):
            if v.startswith("postgres://"):
                return "postgresql+psycopg://" + v[len("postgres://"):]
            if v.startswith("postgresql://"):
                return "postgresql+psycopg://" + v[len("postgresql://"):]
        return v

    @model_validator(mode="after")
    def require_tls_on_database(self):
        """In production, insist on an encrypted database connection.

        Managed platforms often hand out a private-network URL without an sslmode (Render's internal
        connection string, for one). Adding sslmode=require makes the driver refuse an unencrypted
        connection instead of failing the boot check below.
        """
        url = self.database_url
        if self.environment == "production" and self.database_require_ssl and "sslmode=" not in url:
            self.database_url = url + ("&" if "?" in url else "?") + "sslmode=require"
        return self

    @property
    def is_production(self) -> bool:
        return self.environment == "production"

    def validate_for_production(self) -> None:
        """Refuse to boot production with development secrets or mock financial providers."""
        if self.environment not in ("production", "staging"):
            return
        problems = []
        if self.rate_limit_multiplier != 1:
            problems.append("RATE_LIMIT_MULTIPLIER must be 1 outside development/test")
        if self.jwt_secret.startswith("dev-only"):
            problems.append("JWT_SECRET must be set")
        elif len(self.jwt_secret) < 32:
            problems.append("JWT_SECRET must be at least 32 random characters")
        if any(o.strip() == "*" or not o.startswith("https://") for o in self.cors_origins):
            problems.append("CORS_ORIGINS must list explicit https:// origins (no '*')")
        if not self.frontend_url.startswith("https://"):
            problems.append("FRONTEND_URL must be https://")
        if self.admin_url and not self.admin_url.startswith("https://"):
            problems.append("ADMIN_URL must be https://")
        if self.otp_secret.startswith("dev-only"):
            problems.append("OTP_SECRET must be set")
        if self.data_encryption_key.startswith("dev-only"):
            problems.append("DATA_ENCRYPTION_KEY must be set")
        if self.storage_backend == "s3":
            if not self.s3_bucket:
                problems.append("S3_BUCKET is required when STORAGE_BACKEND=s3")
            if not self.s3_private_bucket:
                problems.append("S3_PRIVATE_BUCKET is required when STORAGE_BACKEND=s3")
            elif self.s3_private_bucket == self.s3_bucket:
                problems.append("S3_PRIVATE_BUCKET must differ from the public S3_BUCKET")
            if not self.aws_default_region:
                problems.append("AWS_DEFAULT_REGION is required when STORAGE_BACKEND=s3")
            if not self.media_base_url.startswith("https://"):
                problems.append("MEDIA_BASE_URL must be an HTTPS URL when STORAGE_BACKEND=s3")
            if self.s3_endpoint_url and not self.s3_endpoint_url.startswith("https://"):
                problems.append("S3_ENDPOINT_URL must be HTTPS")
        if self.environment == "production":
            if self.database_require_ssl and not any(m in self.database_url for m in ("sslmode=require", "sslmode=verify-full", "sslmode=verify-ca")):
                problems.append("DATABASE_URL must use sslmode=require (or verify-full) in production")
            if self.storage_backend != "s3":
                problems.append("STORAGE_BACKEND=s3 is required in production")
            if self.antivirus_provider != "clamav":
                problems.append("ANTIVIRUS_PROVIDER must be 'clamav' in production (scan uploads)")
            if not self.redis_url:
                problems.append("REDIS_URL is required in production (shared rate limiting and cache)")
            # A mock provider is only acceptable when every feature that would use it is switched off.
            off = set(self.coming_soon)
            if self.mock_provider_secret == "mock-webhook-signing-secret":
                problems.append("MOCK_PROVIDER_SECRET must be set to a random value in production "
                                "(the default is public, so anyone could forge mock webhooks)")
            if self.payment_provider == "mock" and not {"checkout", "premium", "promotions"} <= off:
                problems.append("PAYMENT_PROVIDER cannot be 'mock' in production unless COMING_SOON "
                                "includes checkout, premium and promotions")
            if self.escrow_provider == "mock" and "checkout" not in off:
                problems.append("A licensed escrow partner integration is required in production "
                                "(or add checkout to COMING_SOON)")
            if self.bnpl_provider == "mock" and "flex" not in off:
                problems.append("A licensed financing partner integration is required in production "
                                "(or add flex to COMING_SOON)")
            if self.bank_data_provider == "mock" and "flex" not in off:
                problems.append("A real open-banking provider is required in production (or add flex to COMING_SOON)")
            if self.bank_data_provider == "mono" and not self.mono_secret_key:
                problems.append("MONO_SECRET_KEY is required when BANK_DATA_PROVIDER=mono")
            if self.payout_provider == "mock" and "payouts" not in off:
                problems.append("A licensed seller-payout partner integration is required in production "
                                "(or add payouts to COMING_SOON)")
            if self.captcha_provider in ("mock", "off"):
                problems.append("CAPTCHA_PROVIDER must be 'recaptcha' or 'turnstile' in production")
            elif not (self.captcha_site_key and self.captcha_secret_key):
                problems.append("CAPTCHA_SITE_KEY and CAPTCHA_SECRET_KEY are required for the captcha provider")
            if not self.trusted_proxy_cidrs:
                problems.append("TRUSTED_PROXY_CIDRS must list your load balancer CIDRs in production")
            if not self.admin_2fa_required:
                problems.append("ADMIN_2FA_REQUIRED must be true in production")
            if self.sms_provider == "console":
                problems.append("SMS_PROVIDER must be 'termii' in production")
            elif self.sms_provider == "termii" and not self.termii_api_key:
                problems.append("TERMII_API_KEY is required when SMS_PROVIDER=termii")
            if self.email_provider == "console":
                problems.append("EMAIL_PROVIDER must be 'smtp', 'postmark' or 'resend' in production")
            elif self.email_provider == "smtp" and not (self.smtp_host and self.smtp_from):
                problems.append("SMTP_HOST and SMTP_FROM are required when EMAIL_PROVIDER=smtp")
            elif self.email_provider == "postmark" and not self.postmark_server_token:
                problems.append("POSTMARK_SERVER_TOKEN is required when EMAIL_PROVIDER=postmark")
            elif self.email_provider == "resend" and not (self.resend_api_key and self.resend_from):
                problems.append("RESEND_API_KEY and RESEND_FROM are required when EMAIL_PROVIDER=resend")
        if problems:
            raise RuntimeError("Unsafe configuration: " + "; ".join(problems))


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
