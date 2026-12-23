# Goods.ng — Deployment Runbook

## Environments

| | Development | Staging | Production |
|---|---|---|---|
| `ENVIRONMENT` | development | staging | production |
| Providers | mock | **real provider test/sandbox keys** | live keys, licensed escrow + lending partners |
| Dev routes (`/api/v1/dev/*`), OTP echo | on | off | off |
| API docs `/docs` | on | on | off |
| Boot guard | — | rejects dev secrets | rejects dev secrets, missing Redis, **any mock provider** |

## Topology

- **Frontend:** Vercel. Root `frontend/`, build `pnpm build`. Set `API_INTERNAL_URL` (backend URL) and `NEXT_PUBLIC_SITE_URL`. The `/api/v1` and `/media` rewrites proxy to the backend. Alternative: `frontend/Dockerfile`.
- **Backend:** container platform (Cloud Run, ECS/Fargate, Fly, Render, Railway…) using `backend/Dockerfile`, with at least 2 instances behind HTTPS. The worker runs the same image with `python -m app.worker` (1+ replicas; jobs take advisory locks).
- **Database:** managed PostgreSQL 15+ with PITR enabled, private networking and TLS. Each API process opens `DB_POOL_SIZE + DB_MAX_OVERFLOW` connections, so total = that × `WEB_CONCURRENCY` × replicas: size it against `max_connections` and put **PgBouncer** (transaction pooling) in front once you run more than a handful of API replicas. Add read replicas for search/browse before write throughput becomes the limit.
- **Cache:** managed Redis (required in production).
- **Storage:** S3-compatible object storage (`STORAGE_BACKEND=s3`). Public listing images go in `S3_BUCKET` and should be served behind a CDN (`MEDIA_BASE_URL`). KYC documents go in the separate `S3_PRIVATE_BUCKET`; block all public access and enable provider-side encryption. Bundled category photos are served from the API image and do not depend on upload storage.
- **Upload limits:** each input is capped by `MAX_UPLOAD_MB` (8 MB), decoded with Pillow (40 MP decompression-bomb guard), and re-encoded to WebP at 1280px (thumbnail 400px). Listing photos are watermarked with the seller's business name and **Goods.ng** before encoding. `MAX_IMAGES_PER_SELLER` (default 200) caps total listing photos per seller, and the worker purges soft-deleted listings after `DELETED_LISTING_RETENTION_DAYS` (default 30).
- **Secrets:** use a secret manager (not committed `.env` files). `DATA_ENCRYPTION_KEY` must be backed up separately — losing it makes encrypted KYC identifiers unreadable.

## Deploy on Vercel

Vercel hosts the Next.js app and the FastAPI API as two projects from the same repo (Vercel's
Python runtime turns the ASGI app into a function). Postgres comes from the Neon Marketplace
integration and media from Vercel Blob — all on the free Hobby plan.

1. **API project:** root directory `backend`, framework preset **FastAPI**
   (`backend/pyproject.toml` sets `tool.vercel.entrypoint`). Add a Neon store from the Vercel
   Marketplace; it sets `DATABASE_URL`. Replace it with `DATABASE_URL_UNPOOLED`: Neon's pooler
   rejects the app's `statement_timeout` startup parameter.
2. **Web project:** root directory `frontend`, framework preset **Next.js**. Set
   `API_INTERNAL_URL=https://<api-project>.vercel.app` and
   `NEXT_PUBLIC_SITE_URL=https://<web-project>.vercel.app` (the latter is baked in at build time).
3. **Media:** create a public Blob store (it sets `BLOB_READ_WRITE_TOKEN`), then set
   `STORAGE_BACKEND=vercel-blob`. Add the store host to `OG_IMAGE_HOSTS` on the web project and
   allow `https://*.blob.vercel-storage.com` in `next.config.ts`'s `img-src`.
4. **Migrations and seed:** run them from a workstation against Neon —
   `DATABASE_URL=... ENVIRONMENT=staging alembic upgrade head`, then
   `DATABASE_URL=... ENVIRONMENT=staging python -m app.seed --demo` and
   `STORAGE_BACKEND=vercel-blob python -m app.seed_images`.
5. Set `ENVIRONMENT=staging`, provider mocks, `CAPTCHA_PROVIDER=off` for a demo, and
   `DB_POOL_SIZE=1`/`DB_MAX_OVERFLOW=0` so serverless instances do not exhaust Neon connections.

Limits: no background worker, in-memory rate limiting (no Redis), and the API function must finish
within the plan's duration limit. Use a container platform (Render, Cloud Run, Fly) when those
matter.

## Soft beta on Vercel + Neon (no card)

A temporary way to let real users in before there is a card on file. The existing Vercel projects
(web and API) stay as they are, but the API is moved from the demo database to a **new, empty**
Neon database. Move to the Render blueprint (below) before advertising widely or switching on any
money feature.

**Known gaps while on the soft beta:**

| Gap | Why | Fixed by |
| --- | --- | --- |
| Uploads are not virus-scanned | clamd needs ~2 GB RAM; no free host runs it | Render `goodsng-clamav` |
| ID documents sit in the public Blob store, at unguessable `private/` paths | a Blob store has one access mode (see `VercelBlobStorage`) | S3 private bucket (`goodsng-s3`) |
| Only 6 hours of point-in-time restore | Neon free plan | nightly backup below; Render/Neon paid plan |
| Vercel Hobby is for non-commercial use only | Vercel fair-use rules | Vercel Pro, or Render |
| Scheduled jobs run once a day | Vercel Hobby cron | Render worker |
| Phone/email codes and password resets only reach the logs | `SMS_PROVIDER`/`EMAIL_PROVIDER=console` | Termii; Resend or Postmark |

Until ID documents have private storage, consider holding back seller verification uploads, or
deleting them from the Blob store once reviewed.

### 1. Create the beta database

1. At [neon.com](https://neon.com), create a project (free plan, no card): name `goodsng-beta`,
   **Postgres 17**, region **AWS Europe Central 1 (Frankfurt)**. If you choose another Postgres
   version, set the GitHub repository variable `BACKUP_PG_MAJOR` to match (see step 4).
2. Under **Connect**, turn **Connection pooling off** and copy the **direct** connection string
   (`...neon.tech/neondb?sslmode=require...`). The app sets `statement_timeout` at connect, which
   Neon's pooler rejects. Don't reuse the demo database: it holds the demo accounts.

### 2. Prepare it (from a workstation)

```bash
cd backend
export DATABASE_URL='<direct connection string>'   # postgresql:// is fine; the app adds +psycopg
ENVIRONMENT=staging .venv/bin/alembic upgrade head
ENVIRONMENT=staging .venv/bin/python -m app.seed          # categories and plans only. Never --demo
ADMIN_URL=<the API project's ADMIN_URL, or the site URL> \
  ENVIRONMENT=staging .venv/bin/python -m app.create_super_admin --email <admin email> --name "<name>"
unset DATABASE_URL
```

The last command prints a one-time link (72 hours) for setting the admin password.

### 3. Point the Vercel API project at it

In the API project's **Settings → Environment Variables** (Production):

- `DATABASE_URL`: the direct connection string. If Vercel won't let you edit it because the demo's
  Neon store manages it, first disconnect that store from the API project (**Storage** → the store →
  **Disconnect**; this doesn't delete it), then add the variable yourself.
- `COMING_SOON=checkout,flex,payouts,premium,promotions`
- New secrets, so nothing from the demo carries over (this signs everyone out):
  - `JWT_SECRET`, `OTP_SECRET`, `MOCK_PROVIDER_SECRET`, `CRON_SECRET`:
    `python3 -c "import secrets; print(secrets.token_urlsafe(48))"` (one each)
  - `DATA_ENCRYPTION_KEY`:
    `backend/.venv/bin/python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"`.
    Keep a copy offline: losing it makes encrypted KYC identifiers unreadable.
- Keep `ENVIRONMENT=staging` (production refuses to boot without S3, ClamAV and Redis),
  `DB_POOL_SIZE=1` and `DB_MAX_OVERFLOW=0`.

Then **Redeploy** the API project (environment changes apply only to new deployments) and check:

```bash
curl https://<api-project>.vercel.app/health/ready     # "database":"ok"
curl https://<api-project>.vercel.app/api/v1/features  # lists the five coming-soon features
```

The site should show no demo listings and the money features as "Coming soon".

### 4. Nightly backup (GitHub Actions)

`.github/workflows/db-backup.yml` runs the same `ops/db-backup` image as the Render cron job, every
night at 02:30 Lagos time. It refuses to run unencrypted.

1. **Bucket, upload-only keys and age key:** as in "Nightly off-site backup" below (bucket in a
   separate account with versioning and a 30-day rule; keys that may only `s3:PutObject` on
   `goodsng/postgres/*`; `age-keygen`, private key kept offline).
2. In GitHub, **Settings → Secrets and variables → Actions → New repository secret**, add:
   `BACKUP_DATABASE_URL` (the direct Neon string), `BACKUP_S3_BUCKET`,
   `BACKUP_AWS_ACCESS_KEY_ID`, `BACKUP_AWS_SECRET_ACCESS_KEY`, `BACKUP_AWS_DEFAULT_REGION`,
   `BACKUP_AGE_RECIPIENT` (the `age1...` public key) and, for R2/B2 only, `BACKUP_S3_ENDPOINT_URL`.
   If the Neon project isn't Postgres 17, add the **variable** `BACKUP_PG_MAJOR` (e.g. `18`).
3. **Actions → DB backup → Run workflow** with *dry run* ticked: the log should show
   `backup_dry_run` with a table count. Run it again without *dry run*: `backup_ok`, and a
   `.dump.age` file appears in the bucket. Then do one restore into a scratch database
   (commands under "Nightly off-site backup").
4. GitHub emails the account that last edited the schedule when a scheduled run fails. In a
   public repository GitHub disables scheduled workflows after 60 days without repository
   activity; it emails first, and re-enabling takes one click under **Actions**.

### 5. Retire the demos

Once the beta checks out, delete the demo Neon database (it holds demo accounts with a published
password) and the Render free-tier services (`goodsng-*-free`). Both are permanent.

### Moving off the soft beta

Apply `render.yaml` (needs a card), then move the data across: take a fresh backup with the
workflow, restore it into `goodsng-db`, and point the domain at `goodsng-web`. Keep
`DATA_ENCRYPTION_KEY` the same on both, or the KYC identifiers can't be read.

## Deploy on Render

`render.yaml` at the repo root is a [Render Blueprint](https://render.com/docs/blueprints) that
creates the API, worker and web app (all from the existing Dockerfiles), the ClamAV upload
scanner (`goodsng-clamav`, a private service), the nightly database backup job, plus managed
PostgreSQL and Key Value (Redis).

1. Push the repo to GitHub, then in Render choose **New → Blueprint**, select the repo and click
   **Apply**. The services and datastores are created together. The first build takes a few
   minutes; the API later runs `alembic upgrade head` as its pre-deploy command.
2. Open `goodsng-web`'s `onrender.com` URL. If the first API deploy raced database provisioning,
   redeploy `goodsng-api`.
3. Load reference data (categories, plans) once from **goodsng-api → Shell**: `python -m app.seed`.
   This is the launch database, so never add `--demo` here. Then create the first super admin
   (see "Staff accounts & the first super admin").
4. To use a custom domain, add it to `goodsng-web`, then update `NEXT_PUBLIC_SITE_URL` (build-time)
   and the API's `FRONTEND_URL`/`CORS_ORIGINS` to `https://your-domain` and redeploy. These values
   default to the `onrender.com` URL via `RENDER_EXTERNAL_URL`.
   **Admin subdomain:** leave the `goodsng-admin` group blank at first; the console is then at
   `/admin` on the site and invite links use the site URL. To move it to `admin.goods.ng`, add that
   domain to `goodsng-web` too, set `ADMIN_URL` and `NEXT_PUBLIC_ADMIN_URL` in `goodsng-admin` to
   `https://admin.goods.ng`, and redeploy `goodsng-web` and `goodsng-api`. Only use a domain that
   `goodsng-web` serves: the site redirects `/admin` there, so pointing it at another deployment
   (such as the Vercel demo) sends staff to the wrong database.
5. Before applying the paid Blueprint, configure its `goodsng-s3` and `goodsng-public-media`
   environment groups in Render. Set separate public and private bucket names, the provider's
   region and (if needed) S3-compatible endpoint, storage credentials, and the HTTPS public media
   URL/CDN origin. Keep credentials in Render, not in this repository or chat. The public bucket
   should allow anonymous object reads only; the private bucket must block all public access.
   The API and worker use object storage, so product uploads survive redeploys and the worker can
   purge expired listing photos. The web service receives only `MEDIA_BASE_URL` for its CSP,
   not storage credentials. Bundled category images remain in the API Docker image and are
   served at `/media/categories`.
   The Blueprint uses `ENVIRONMENT=staging`, mock payment/escrow/BNPL providers and console
   SMS/email. It is **not production-ready**: before switching to `ENVIRONMENT=production`,
   configure real providers, a captcha, SMS/email and `TRUSTED_PROXY_CIDRS` as described above.

### Free-tier variant

`render.free.yaml` runs a demo on Render's free plans: API + web (no worker, no disk), free
Postgres and free Key Value. Select it as the **Blueprint Path** when creating the Blueprint.

- No background worker, so escrow auto-release, unpaid-order expiry, payout processing and promo
  expiry need an external scheduler. Call `/internal/cron?scope=frequent` (and `?scope=daily`) with
  `Authorization: Bearer $CRON_SECRET`; the Vercel backend project also has a daily Vercel cron.
- No persistent disk: photos are lost whenever the API sleeps (15 minutes idle) or redeploys.
- Free Postgres expires 30 days after creation and has no backups.
- Free services cannot receive private traffic, so the web app calls the API's public
  `onrender.com` URL.
- Migrations and seeding run on boot; set `SEED_DEMO=0` in `render.free.yaml` for an empty site.
- Both web services sleep after 15 minutes idle (about a minute to wake), and the workspace gets
  750 free instance hours per month.

Notes specific to the paid Blueprint:

- Product uploads use the configured public S3 bucket; KYC documents use a separate private
  bucket. Do not reuse the public bucket for private documents or expose storage credentials to
  the frontend.
- Plans and region (`frankfurt`) are chosen for a small production-like deployment; adjust
  `plan` values in `render.yaml` to change cost/capacity.
- Secrets marked `generateValue: true` are created on first sync. Back up
  `DATA_ENCRYPTION_KEY` separately — losing it makes encrypted KYC identifiers unreadable.

### The launch database (Render Postgres)

Render Postgres (`goodsng-db` in `render.yaml`) is the production database once there is a card on
file. Until then the soft beta runs on a Neon free database (see "Soft beta on Vercel + Neon").

- **Connection:** the API and worker use the database's internal (private network) URL, which only
  works from services in the same region, so keep every service in `frankfurt`. With
  `ENVIRONMENT=production` the app adds `sslmode=require` to a URL without one, so the connection
  is always encrypted. `ipAllowList: []` blocks connections from the internet; to run a one-off
  command from a workstation, add your IP temporarily and use the external URL.
- **Plan:** use a paid instance type. The free type has no backups or point-in-time recovery and
  expires.
- **Point-in-time recovery:** included on paid instances. The window depends on the workspace plan
  (3 days on Hobby, 7 days on Pro and above). A restore creates a **new** database, so you can
  check it before pointing the services at it; you can't restore to within 10 minutes of now.
- **Off-site copy:** point-in-time recovery doesn't cover mistakes found after the window closes,
  and **deleting the database deletes its backups**. The `goodsng-db-backup` cron job covers this;
  see "Nightly off-site backup" below.
- **Data:** run `python -m app.seed` (reference data only) once, then create the first super admin.
  Do not run `app.seed --demo` on this database.

## Provider configuration (Goods Flex)

| Variable | Development | Staging / production |
|---|---|---|
| `BANK_DATA_PROVIDER` | `mock` | `mono` |
| `MONO_SECRET_KEY` | — | `test_sk_…` in staging, `live_sk_…` in production |
| `MONO_PUBLIC_KEY` | — | Mono public key (served to the browser only for the Connect widget) |
| `BNPL_PROVIDER` | `mock` | licensed lender adapter (not bundled) |
| `SMS_PROVIDER` | `console` | `termii` (`TERMII_API_KEY`, `TERMII_SENDER_ID`) |
| `EMAIL_PROVIDER` | `console` | `resend` (`RESEND_API_KEY`, `RESEND_FROM`), `postmark` (`POSTMARK_SERVER_TOKEN`) or `smtp` (`SMTP_HOST`, `SMTP_FROM`, credentials) |

The Mono secret key is used only by the API. Never prefix it with `NEXT_PUBLIC_` or expose it to the browser. The `bank_data_provider` boot guard refuses `mock` in production and requires `MONO_SECRET_KEY` when Mono is selected.

## Sign in with Google

1. In Google Cloud Console → APIs & Services → Credentials, create an **OAuth client ID** of type *Web application*.
2. Authorised redirect URI: `${FRONTEND_URL}/api/v1/auth/google/callback` (e.g. `https://goods.ng/api/v1/auth/google/callback`; add the staging URL to a separate client).
3. Configure the OAuth consent screen (app name Goods.ng, support email, privacy policy and terms URLs; scopes `openid email profile`) and publish it.
4. Set `GOOGLE_CLIENT_ID` and `GOOGLE_CLIENT_SECRET` on the API only — never as `NEXT_PUBLIC_*`.

**Mobile app.** The app uses Google's native sign-in sheet and sends the ID token to `POST /api/v1/auth/google/mobile`, which checks its signature, issuer, expiry and audience. In the same Google Cloud project also create:
- an **iOS** OAuth client (bundle ID `ng.goods.goodsNgMobile`): set `GOOGLE_IOS_CLIENT_ID` on the API, build the app with `--dart-define=GOOGLE_IOS_CLIENT_ID=<it>`, and put its reversed form in `mobile/ios/Flutter/GoogleSignIn.xcconfig`;
- an **Android** OAuth client (package name + the SHA-1 of your release keystore, and of the debug keystore for testing). Nothing to configure in the app: it asks the API for the web client ID and uses it as `serverClientId`.

Without these, development/test use a clearly-labelled mock consent screen and staging/production hide the button. Staff accounts cannot use Google sign-in; accounts with 2FA still have to enter their code.

## "I'm not a robot" check on sign-in

The sign-in form asks for a captcha when the browser hasn't signed in successfully in the last 24 hours, or after 3 wrong passwords on the account. It's enforced by the API before the password is checked.

- **Google reCAPTCHA v2 (checkbox):** create a v2 "I'm not a robot" key at google.com/recaptcha/admin for your domains, then set `CAPTCHA_PROVIDER=recaptcha`, `CAPTCHA_SITE_KEY` and `CAPTCHA_SECRET_KEY`.
- **Cloudflare Turnstile** (privacy-friendly alternative): create a widget in the Cloudflare dashboard, then set `CAPTCHA_PROVIDER=turnstile` with its site key and secret.

Production refuses to start with `mock` or `off`. The site's Content-Security-Policy already allows both providers' scripts and frames.

## Advertising on Google & Facebook

Goods.ng advertises quality-checked Premium listings from its own ad accounts.

1. **Google Merchant Center** — create an account, verify and claim `goods.ng`, set Nigeria / NGN as the target, add a *scheduled fetch* feed with the Google feed URL shown in **Admin › Platform settings › Ads** (`/api/v1/feeds/google.xml`). Then link Merchant Center to **Google Ads** and create a Performance Max (or Shopping) campaign — a feed alone doesn't run ads. Nigeria is marked *beta* by Google, so some placements may not be available yet.
2. **Meta** — in Business Manager create a Pixel and a catalog (Commerce Manager → data source → scheduled feed with `/api/v1/feeds/meta.csv`), verify the domain, then run Advantage+ catalog ads.
3. Enter the **Meta Pixel ID**, **GA4 ID**, **Google Ads tag ID** and **purchase conversion label** in Admin › Platform settings, and tick *Publish product feeds*.
4. Server-side purchases (Meta Conversions API): set `META_CAPI_ACCESS_TOKEN` (and optionally `META_GRAPH_VERSION`) on the API and run the worker. Only orders whose buyer accepted marketing cookies are reported; emails/phones are SHA-256 hashed.
5. Optional: set `FEED_TOKEN` and append `?token=…` to the feed URLs to stop casual scraping.

Tracking scripts never load until a visitor accepts marketing cookies (banner + "Cookie settings" in the footer; NDPA). Feeds contain only Premium listings with a verified seller, 3+ photos and a real description; property, vehicles, jobs and services are excluded by default.

## Security configuration

| Variable | Development | Staging / production |
|---|---|---|
| `TRUSTED_PROXY_CIDRS` | empty | load balancer CIDRs, e.g. `10.0.0.0/8` |
| `ADMIN_2FA_REQUIRED` | `false` | `true` (boot guard requires it) |
| uvicorn proxy flags | — | leave `--proxy-headers` off; the app reads `X-Forwarded-For` only from `TRUSTED_PROXY_CIDRS` |

`X-Forwarded-For` is ignored unless the peer is in `TRUSTED_PROXY_CIDRS`; the app then walks the chain right-to-left. Admins must enable TOTP 2FA at `/account` before the admin API accepts their session. The frontend sends a CSP and HSTS header; if you add analytics or error tracking, extend `script-src`/`connect-src` in `frontend/next.config.ts` rather than disabling the policy.

## Admin console subdomain

The admin console is served from its own subdomain (e.g. `https://admin.goods.ng`) by `frontend/src/proxy.ts`.

1. **DNS:** add `admin.goods.ng` pointing at the frontend (on Vercel: add the domain to the same project; it issues the certificate).
2. **Frontend env (build + runtime):** `ADMIN_URL=https://admin.goods.ng` and `NEXT_PUBLIC_ADMIN_URL=https://admin.goods.ng`. `NEXT_PUBLIC_*` values are baked in at build time, so redeploy after changing them.
3. **Behaviour:**
   - `admin.goods.ng/` → console overview; `admin.goods.ng/<section>` → that section (`/users`, `/disputes`, …).
   - `goods.ng/admin/...` → 308 redirect to the subdomain; `admin.goods.ng/admin/...` → 308 to the clean URL.
   - Other paths on the admin host (`/login`, `/orders/<id>`, `/item/...`) are served normally, so admin links to order detail pages keep working.
   - Every admin-host response carries `X-Robots-Tag: noindex, nofollow`.
   - Sessions are per host (the refresh cookie is host-only), so admin sign-in is separate from the shop.
4. **Optional hardening:** restrict `admin.goods.ng` at the edge (Vercel Firewall / Cloudflare Access / office VPN IP allow-list) and set `ADMIN_2FA_REQUIRED=true`.

Leaving `ADMIN_URL` unset keeps the console at `/admin` on the main domain (useful for local development without subdomains). For local testing with the subdomain, use `http://admin.localhost:3000`; browsers resolve `*.localhost` automatically, and `next.config.ts` allows it as a dev origin.

## Staff accounts & the first super admin

Staff (admin) accounts are separate from customer accounts. Nobody can sign up as staff, and customers can never be promoted. After the first deploy to an environment, create the first super admin from a trusted shell:

```bash
python -m app.create_super_admin --email ceo@goods.ng --name "Ada Founder"
```

It prints a one-time link (valid 72 hours) for setting the password. Set `ADMIN_URL` on the API so invitation links point at the admin subdomain. From then on, the super admin invites staff from **Admin team** and assigns them roles (Operations Manager, Finance, Customer Support, Trust & Safety, KYC Officer, Marketing, Auditor or a custom role). The command refuses to run if an active super admin already exists, unless you pass `--force` (for access recovery).

## Release procedure

1. CI must pass (`.github/workflows/ci.yml`): lint, tests against Postgres, migration round-trip, frontend lint/typecheck/unit/build, and the Playwright E2E suite (protected checkout, negotiation, direct-contact gate, mandatory guarantor + one-plan rule).
2. **Back up** (or confirm a recent PITR point) before migrations.
3. Run migrations as a one-off release job: `alembic upgrade head`. Migrations must be backward-compatible with the running version (expand → deploy → contract).
4. Deploy the API and worker images, wait for `/health/ready` (checks DB and reports cache backend and providers).
5. Deploy the frontend.
6. Smoke test: home, search, item page, login, a staging test payment end to end.

## Webhooks

Configure provider webhooks to `https://<api-domain>/api/v1/payments/webhooks/<provider>/webhook`. Signatures are verified (Paystack HMAC-SHA512, Flutterwave `verif-hash`), and invalid signatures get 403. Events are de-duplicated. If a webhook is missed, the unpaid-order expiry job and the buyer's return page both re-verify with the provider.

## Rollback

- Application: redeploy the previous image tag (images are immutable; tag by git SHA).
- Database: prefer forward fixes. `alembic downgrade -1` exists for every migration but **must not be run in production on financial tables without a DBA review**. Ledger, escrow-event and audit tables are append-only by design.
- Feature kill-switches: disable Protected Checkout or Goods Flex per listing via admin moderation. Set `listing_moderation_required` in Platform Settings to stop new listings going live.

## Backups and recovery

### Nightly off-site backup (`goodsng-db-backup`)

A Render cron job (`ops/db-backup/`) runs at 02:30 Lagos time. It dumps the database with
`pg_dump -Fc` over an encrypted connection, refuses to upload a dump that can't be read back or
has no table data, optionally encrypts it with [age](https://age-encryption.org), and uploads it
to `goodsng/postgres/YYYY/MM/` in the backup bucket. Any failure exits non-zero, so the run shows
as failed; turn on failure emails in Render's notification settings.

Set up once, before launch:

1. **Bucket in a separate account** (AWS S3, Cloudflare R2 or Backblaze B2), in a different
   region from Frankfurt if you can. Block public access, turn on versioning, and add a lifecycle
   rule that deletes objects after 30 days.
2. **Upload-only keys:** a user whose policy allows only `s3:PutObject` on
   `goodsng/postgres/*`. No read or delete, so a leaked key can't read or wipe the backups.
3. **Encryption key:** run `age-keygen -o goodsng-backup.key`. Put the `age1…` public key in
   `BACKUP_AGE_RECIPIENT`; keep the private key file offline (password manager or a safe) with
   `DATA_ENCRYPTION_KEY`. Without it the backups can't be opened.
4. Fill in the job's `sync: false` variables in Render, then trigger a run and check the
   `backup_ok` log line and the object in the bucket.

**Restore** (into a new database, never over the live one):

```bash
aws s3 cp s3://<bucket>/goodsng/postgres/<yyyy>/<mm>/<file>.dump.age .
age --decrypt -i goodsng-backup.key -o goodsng.dump <file>.dump.age
pg_restore --no-owner --no-privileges --exit-on-error -d "<new database URL>" goodsng.dump
```

Then point a staging API at it and run `/admin/reconciliation`. Do this before launch and in each
quarterly drill.

- Managed PITR (7–35 days) plus a daily logical dump (`pg_dump -Fc`) to a separate account or region, encrypted, with 30-day retention.
- **Quarterly restore drill** into staging, then run `/admin/reconciliation` and check that the ledger is balanced.
- Object storage: versioning enabled, cross-region replication for `private/`.

## Upload virus scanning

Production refuses to boot unless `ANTIVIRUS_PROVIDER=clamav`. If clamd is down, uploads fail with 503 `scan_unavailable` rather than being stored unchecked; alert on that code.

**On Render** the blueprint runs this for you as `goodsng-clamav`: a private service (no public URL) on the official `clamav/clamav:1.4` image, on the 2 GB plan. The API and the worker get `ANTIVIRUS_PROVIDER=clamav`, `CLAMAV_HOST` (the service's private hostname) and `CLAMAV_PORT=3310` automatically. Things to know:

- **First start takes a few minutes.** freshclam downloads the signature database (a few hundred MB) before clamd opens port 3310. Until then, uploads get 503 `scan_unavailable`; browsing is unaffected. Restarts and redeploys download it again, because the service has no disk.
- **Memory.** clamd keeps the signatures in RAM (about 1.5 GB) and briefly needs more while it reloads them after an update. If the service is killed for running out of memory, usually right after a signature update, move it to the 4 GB plan (`2c-4g`).
- **Signature updates.** `FRESHCLAM_CHECKS=12` checks for new signatures about every two hours.
- **Upgrading ClamAV.** Change the image tag in `render.yaml` (for example to a newer release line) and redeploy.
- **Check it works.** After deploy, upload the EICAR test file as a product image from a test seller account. It must be refused with `malware_detected`. A normal photo must go through.

Elsewhere, run a clamd next to the API (e.g. the same image) and point the API at it with `CLAMAV_HOST`/`CLAMAV_PORT` (default 3310) or `CLAMAV_SOCKET`.

## Public launch with "Coming soon" features

Goods.ng can open to real users before the licensed partners are signed. `COMING_SOON` switches
the money features off: their endpoints return 403 `coming_soon`, `GET /api/v1/features` lists
them, and the website and apps show a "Coming soon" notice instead of the buttons.

| Value | Switches off | Turn on when |
|---|---|---|
| `checkout` | Protected Checkout, orders and offers | the payment + escrow partner is live and sandbox-tested |
| `flex` | Goods Flex applications and set-up | the licensed lender and Mono are live |
| `payouts` | seller bank accounts and withdrawals | the payout partner is live |
| `premium` | paid Premium plans (staff can still grant Premium) | online payments are live |
| `promotions` | paid TOP/Boost (free Premium credits still work) | online payments are live |

What users can do at launch: register, browse and search, list items, chat with sellers, save
listings, report listings and reviews. Seller ID and business (CAC) checks are reviewed by staff
in the admin console, so "Verified" badges keep their meaning.

`ENVIRONMENT=production` accepts a mock payment, escrow, financing, open-banking or payout
provider **only** while every feature that would use it is in `COMING_SOON`, and it requires a
random `MOCK_PROVIDER_SECRET`. Everything else in the production boot guard still applies, so a
launch for real users needs these accounts first:

1. **SMS (Termii)** and **email (Resend, Postmark or SMTP)**. Without them nobody receives a
   verification code, and sellers cannot verify their phone.
2. **Captcha** (Cloudflare Turnstile or reCAPTCHA) keys.
3. **S3 storage** with a CDN, **ClamAV** for upload scanning, **Redis**, `TRUSTED_PROXY_CIDRS`.
4. `ADMIN_2FA_REQUIRED=true` and a super admin with 2FA (`python -m app.create_super_admin`).
5. **No demo data**: do not run `app.seed --demo` on the launch database (reference data only:
   `python -m app.seed`).
6. Terms and Privacy reviewed for a launch without Protected Checkout (they currently describe it).

`render.yaml` already sets `COMING_SOON` to all five features. It still runs as
`ENVIRONMENT=staging` with console SMS/email, which is fine for a beta with invited testers. Switch
to `production` once the accounts above exist.

## Go-live checklist

1. **Domain:** `goods.ng` currently returns SERVFAIL. Fix the nameservers at the registrar, then point `goods.ng`/`www` at the website and `api.goods.ng` at the API (the mobile release build uses `https://api.goods.ng/api/v1`).
2. **Database:** managed Postgres with `sslmode=require`, daily backups and point-in-time recovery; run `alembic upgrade head` on each release.
3. **Secrets:** fresh random `JWT_SECRET`, `OTP_SECRET`, `DATA_ENCRYPTION_KEY` (never reuse dev values; losing `DATA_ENCRYPTION_KEY` makes encrypted fields unreadable, so store it in a vault).
4. **Providers:** live payment, escrow, payout, SMS (Termii), email, captcha and S3 keys (the boot guard lists anything missing).
5. **Security services:** clamd (above), Redis, `TRUSTED_PROXY_CIDRS`, `ADMIN_2FA_REQUIRED=true`, Sentry DSNs.
6. **Data:** remove demo/seed accounts and listings; create the first super admin and enable 2FA.
7. **Third parties:** penetration test, legal review of Terms/Privacy, DPO appointment (NDPA).
8. **Mobile:** see `mobile/RELEASE.md` (signing keystore, store listings, privacy labels).

## Monitoring and alerting

- Logs: structured JSON on stdout, with `request_id` on every line (also returned in the `x-request-id` header). Ship them to your log platform.
- Error tracking: Sentry is wired into the API, worker, website and mobile app and stays off until a DSN is set. Set `SENTRY_DSN` (+ optional `RELEASE` = git SHA) on the API and worker; `SENTRY_DSN` and `NEXT_PUBLIC_SENTRY_DSN` on the website (the CSP allows the DSN host automatically); build the apps with `--dart-define=SENTRY_DSN=...`. Nothing personal is sent (no bodies, cookies, query strings, user info, local variables or screenshots).
- Alert on: 5xx rate, p95 latency, `/health/ready` failures, worker job failures (`job_failed` log), `payment_amount_mismatch`, `webhook_invalid_signature` spikes, non-empty reconciliation lists, overdue BNPL instalment growth, spikes in `guarantor_limit_reached` or `provider_error` from Mono, and a drop in successful bank connections.
- Uptime checks on `/health` and the homepage.
