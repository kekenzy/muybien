#!/bin/bash
# OS のセキュリティ更新（Amazon Linux 2023）。手順と設定は PRODUCTION.md の「OS のセキュリティ更新（自動）」。
#
#   run         毎日 04:00 台（JST）に systemd タイマーから呼ぶ。セキュリティ更新だけを入れ、
#               再起動が必要なら再起動する。失敗したら [ALERT][MuyBienBase][error] を送る
#   after-boot  起動時に呼ぶ。この仕組みで再起動したときだけ、サイトが戻ったかを確かめる
#
# アプリ側（Django・Vue・pip・npm）の更新はしない（年1回のメンテナンスで行う）。
set -uo pipefail

APP_DIR=/home/ec2-user/muybien
ENV_FILE=$APP_DIR/.env.prod
ALERT=$APP_DIR/deploy/alert/muybien_alert.py
STATE_DIR=/var/lib/muybien-os-update
LOG=/var/log/muybien-os-update.log
MARKER=$STATE_DIR/rebooting

mkdir -p "$STATE_DIR"

log() { echo "$(date '+%Y-%m-%d %H:%M:%S %Z') $*" | tee -a "$LOG"; }

notify() {  # notify <要約> <本文ファイル>
    /usr/bin/python3 "$ALERT" --env-file "$ENV_FILE" notify --kind error --force \
        --summary "$1" --body-file "$2" || log "通知メールの送信に失敗しました"
}

site_url() {
    local url
    url=$(grep -E '^FRONTEND_BASE_URL=' "$ENV_FILE" 2>/dev/null | tail -1 | cut -d= -f2- | tr -d '"'"'"' ')
    echo "${url:-https://muybien.jp}"
}

# サイト（トップと API）が 200 を返すまで最大 $1 秒待つ
wait_site() {
    local limit=$1 base waited=0
    base=$(site_url)
    while [ "$waited" -lt "$limit" ]; do
        if curl -fsS -o /dev/null --max-time 10 "$base/" &&
           curl -fsS -o /dev/null --max-time 10 "$base/v1/api/site-content"; then
            return 0
        fi
        sleep 15
        waited=$((waited + 15))
    done
    return 1
}

cmd_run() {
    exec 9>"$STATE_DIR/lock"
    flock -n 9 || { log "ほかの更新が動いているので終わります"; exit 0; }

    local out=$STATE_DIR/last-run.txt before after rc
    before=$(rpm -q system-release)
    log "開始（$before）"

    /usr/bin/dnf-automatic /etc/dnf/automatic.conf >"$out" 2>&1
    rc=$?
    cat "$out" >>"$LOG"
    after=$(rpm -q system-release)

    if [ "$rc" -ne 0 ]; then
        log "失敗（終了コード $rc）"
        {
            echo "何が: OS のセキュリティ更新（dnf-automatic）が失敗しました（終了コード $rc。137 はメモリ不足で強制終了）"
            echo "自動でしたこと: なし（再起動もしていません）"
            echo "確かめ方: ssh muy → sudo journalctl -u muybien-os-update.service -n 100 / sudo tail -n 200 $LOG"
            echo
            echo "--- dnf-automatic の出力（末尾） ---"
            tail -n 30 "$out"
        } >"$STATE_DIR/mail.txt"
        notify "OS のセキュリティ更新に失敗しました" "$STATE_DIR/mail.txt"
        exit 1
    fi
    log "更新を終えました（$before → $after）"

    if ! /usr/bin/dnf -q needs-restarting -r >>"$LOG" 2>&1; then
        log "再起動が必要なので、再起動します"
        date '+%s' >"$MARKER"
        sync
        /usr/bin/systemctl reboot
        exit 0
    fi

    # docker などが入れ替わったときに備えて、サイトが動いているかを確かめる
    if ! wait_site 300; then
        log "更新のあと、サイトが応答しません"
        {
            echo "何が: OS のセキュリティ更新のあと、5分待ってもサイトが応答しません"
            echo "URL: $(site_url)/ と $(site_url)/v1/api/site-content"
            echo "自動でしたこと: なし"
            echo "確かめ方: ssh muy → sudo docker ps -a / sudo tail -n 200 $LOG"
        } >"$STATE_DIR/mail.txt"
        notify "OS 更新のあと、サイトが応答しません" "$STATE_DIR/mail.txt"
        exit 1
    fi
    log "完了（再起動なし・サイト応答あり）"
}

cmd_after_boot() {
    [ -f "$MARKER" ] || exit 0
    rm -f "$MARKER"
    log "OS 更新による再起動から立ち上がりました（カーネル $(uname -r)）"
    if wait_site 600; then
        log "再起動のあと、サイトの応答を確かめました"
        return 0
    fi
    log "再起動のあと、10分待ってもサイトが応答しません"
    {
        echo "何が: OS のセキュリティ更新で再起動したあと、10分待ってもサイトが応答しません"
        echo "URL: $(site_url)/ と $(site_url)/v1/api/site-content"
        echo "カーネル: $(uname -r)"
        echo "自動でしたこと: なし"
        echo "確かめ方: ssh muy → sudo docker ps -a（止まっているコンテナがあれば cd $APP_DIR && sudo docker compose -f docker-compose.prod.yml up -d）"
    } >"$STATE_DIR/mail.txt"
    notify "OS 更新の再起動のあと、サイトが戻っていません" "$STATE_DIR/mail.txt"
    exit 1
}

case "${1:-}" in
    run) cmd_run ;;
    after-boot) cmd_after_boot ;;
    *) echo "使い方: $0 run|after-boot" >&2; exit 2 ;;
esac
