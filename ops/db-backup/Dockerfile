# Nightly off-site backup of the Goods.ng database (Render cron job "goodsng-db-backup").
# Same major version as the server, so pg_dump can read it.
FROM postgres:17-alpine
RUN apk add --no-cache aws-cli age
COPY backup.sh /usr/local/bin/backup.sh
RUN chmod 755 /usr/local/bin/backup.sh
USER postgres
WORKDIR /tmp
ENTRYPOINT ["/usr/local/bin/backup.sh"]
