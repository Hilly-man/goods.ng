# Nightly off-site backup of the Goods.ng database: the Render cron job "goodsng-db-backup" and the
# GitHub Actions workflow .github/workflows/db-backup.yml both run this image.
# PG_MAJOR must be at least the server's major version, or pg_dump refuses to dump it.
ARG PG_MAJOR=17
FROM postgres:${PG_MAJOR}-alpine
RUN apk add --no-cache aws-cli age
COPY backup.sh /usr/local/bin/backup.sh
RUN chmod 755 /usr/local/bin/backup.sh
USER postgres
WORKDIR /tmp
ENTRYPOINT ["/usr/local/bin/backup.sh"]
