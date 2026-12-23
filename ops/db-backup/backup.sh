#!/bin/sh
# Dump the database, check the dump can be read back, and upload it to S3 storage in a separate
# account. Exits non-zero on any failure, so the Render cron run or GitHub Actions run is marked
# failed and you are notified.
#
# Environment:
#   DATABASE_URL            database to back up (Render: internal connection string)
#   BACKUP_S3_BUCKET        destination bucket (separate account; versioning + 30-day lifecycle rule)
#   BACKUP_S3_PREFIX        key prefix (default goodsng/postgres)
#   BACKUP_S3_ENDPOINT_URL  optional, for S3-compatible storage (Cloudflare R2, Backblaze B2, ...)
#   AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY / AWS_DEFAULT_REGION
#                           credentials that may only PUT into that prefix (no delete, no read)
#   BACKUP_AGE_RECIPIENT    optional age public key (age1...): encrypt the file before upload,
#                           so the storage provider alone can't read it. Keep the private key offline.
#   BACKUP_DRY_RUN=1        dump and check, but don't upload (for testing)
set -eu

: "${DATABASE_URL:?DATABASE_URL is required}"
[ "${BACKUP_DRY_RUN:-0}" = "1" ] || : "${BACKUP_S3_BUCKET:?BACKUP_S3_BUCKET is required}"

log() { printf '{"event":"%s"%s}\n' "$1" "${2:+,$2}"; }

# Always encrypt the connection (Render's internal URL has no sslmode). Strip a SQLAlchemy driver suffix.
url=$(printf '%s' "$DATABASE_URL" | sed 's#^postgresql+psycopg://#postgresql://#')
case "$url" in
  *sslmode=*) ;;
  *\?*) url="$url&sslmode=${BACKUP_SSLMODE:-require}" ;;
  *) url="$url?sslmode=${BACKUP_SSLMODE:-require}" ;;
esac

stamp=$(date -u +%Y-%m-%dT%H%M%SZ)
file="/tmp/goodsng-$stamp.dump"
trap 'rm -f "$file" "$file.age"' EXIT

started=$(date +%s)
pg_dump --format=custom --compress=6 --no-owner --no-privileges --dbname="$url" --file="$file"

# A dump that can't be listed, or has no table data, is not a backup.
tables=$(pg_restore --list "$file" | grep -c " TABLE DATA " || true)
if [ "${tables:-0}" -lt 1 ]; then
  log backup_failed '"reason":"no table data in dump"'
  exit 1
fi
bytes=$(wc -c < "$file" | tr -d ' ')

upload="$file"
suffix=".dump"
if [ -n "${BACKUP_AGE_RECIPIENT:-}" ]; then
  age --encrypt --recipient "$BACKUP_AGE_RECIPIENT" --output "$file.age" "$file"
  upload="$file.age"
  suffix=".dump.age"
fi

key="${BACKUP_S3_PREFIX:-goodsng/postgres}/$(date -u +%Y/%m)/goodsng-$stamp$suffix"
if [ "${BACKUP_DRY_RUN:-0}" = "1" ]; then
  log backup_dry_run "\"tables\":$tables,\"bytes\":$bytes,\"key\":\"$key\""
  exit 0
fi

set -- s3 cp "$upload" "s3://$BACKUP_S3_BUCKET/$key" --only-show-errors
[ -n "${BACKUP_S3_ENDPOINT_URL:-}" ] && set -- "$@" --endpoint-url "$BACKUP_S3_ENDPOINT_URL"
# Server-side encryption on AWS S3; S3-compatible stores encrypt at rest themselves.
[ -z "${BACKUP_S3_ENDPOINT_URL:-}" ] && set -- "$@" --sse AES256
aws "$@"

log backup_ok "\"tables\":$tables,\"bytes\":$bytes,\"key\":\"$key\",\"seconds\":$(( $(date +%s) - started ))"
