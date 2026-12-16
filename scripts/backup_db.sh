#!/bin/bash
# デプロイ前の DB 退避。deploy.sh が、ファイルを転送する前に SSH 越しにサーバー上で実行する。
# ~/backups に pg_dump を取り、直近 20 回分を残す。取れなければ 0 以外で終わり、デプロイを止める。
# 写真などのアップロードファイルは含まない。
set -euo pipefail

DB_CONTAINER="${DB_CONTAINER:-muybien-db}"
DOCKER="docker"
if ! docker info >/dev/null 2>&1; then
    DOCKER="sudo docker"
fi

names=$($DOCKER ps -a --format '{{.Names}}')
if ! grep -qx "$DB_CONTAINER" <<<"$names"; then
    echo "ℹ️  DB のコンテナがまだ無いので、退避はしません（初回のデプロイ）。"
    exit 0
fi

mkdir -p ~/backups
out=~/backups/db_before_deploy_$(date +%Y%m%d_%H%M%S).sql.gz
umask 077
if ! $DOCKER exec "$DB_CONTAINER" sh -c 'pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB"' </dev/null | gzip > "$out.tmp"; then
    rm -f "$out.tmp"
    exit 1
fi
mv "$out.tmp" "$out"
echo "✅ DB を退避しました: $out"
{ ls -t ~/backups/db_before_deploy_*.sql.gz 2>/dev/null || true; } \
    | tail -n +21 | while read -r old; do rm -f -- "$old"; done
