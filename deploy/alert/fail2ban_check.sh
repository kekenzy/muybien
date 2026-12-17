#!/bin/sh
# fail2ban の jail が、ログを実際に読めているかを1日1回確かめる（/usr/local/bin/muybien-fail2ban-check に置き、root で動かす）。
# jail は「有効」でも、backend が違うとログファイルを読まず、1件も遮断しないまま気づけないため。
#   - ログファイルを読む jail: fail2ban-client status の File list に、実在するファイルがあること
#   - journal を読む jail（JOURNAL_JAILS）: Journal matches に条件があること
# 外れていたら1分おいて見直し（fail2ban の起動し直しの最中のことがある）、それでもだめなら [ALERT] で知らせる。
# 使い方: /usr/local/bin/muybien-fail2ban-check            … 問題があれば通知する
#         /usr/local/bin/muybien-fail2ban-check --dry-run  … 結果を出すだけで、通知しない
set -u
EXPECTED_JAILS="sshd nginx-limit-req muybien-auth muybien-scan"
JOURNAL_JAILS=""
f2b() { docker exec muybien-fail2ban fail2ban-client "$@"; }
exists() { docker exec muybien-fail2ban test -f "$1"; }

add() { problems="${problems}- $1
"; }
check() {
  problems=""
  if ! status=$(f2b status 2>/dev/null); then add "fail2ban が応答しない"; return; fi
  jails=$(printf '%s\n' "$status" | sed -n 's/.*Jail list:[[:space:]]*//p' | tr ',' ' ')
  jails=" $(echo $jails) "
  for j in $EXPECTED_JAILS; do
    case "$jails" in *" $j "*) ;; *) add "$j: jail が動いていない" ;; esac
  done
  for j in $jails; do
    s=$(f2b status "$j" 2>/dev/null)
    case " $JOURNAL_JAILS " in
      *" $j "*)
        printf '%s\n' "$s" | grep -q 'Journal matches:.*_SYSTEMD_UNIT=' || add "$j: journal を読んでいない"
        continue ;;
    esac
    files=$(printf '%s\n' "$s" | sed -n 's/.*File list:[[:space:]]*//p')
    if [ -z "$files" ]; then add "$j: ログファイルを読んでいない（File list がない。backend を確かめる）"; continue; fi
    for f in $files; do exists "$f" || add "$j: File list の $f が存在しない"; done
  done
}

check
if [ -n "$problems" ]; then sleep "${RETRY_WAIT:-60}"; check; fi
if [ -z "$problems" ]; then
  echo "OK: すべての jail がログを読めています（$(echo $jails)）。通知はしません"
  exit 0
fi
printf 'NG:\n%s' "$problems"
if [ "${1:-}" = "--dry-run" ]; then echo "（--dry-run のため通知しません）"; exit 1; fi
summary="fail2ban がログを読めていません（遮断が効いていないおそれ）"
body="何が: 1日1回の確認で、次の問題がありました
${problems}自動でしたこと: なし
確認: sudo docker exec muybien-fail2ban fail2ban-client status <jail> と、jail の設定の backend・logpath"
exec /usr/bin/python3 /home/ec2-user/muybien/deploy/alert/muybien_alert.py --env-file /home/ec2-user/muybien/.env.prod notify --kind error --force --summary "$summary" --body "$body"
