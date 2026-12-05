#!/bin/bash
# MuyBien Lightsail デプロイ共通設定
# 環境変数で上書き可能（例: SSH_HOST=muy PROD_DOMAIN=example.com ./scripts/deploy.sh）

# SSH 接続先（~/.ssh/config の Host エイリアス）
SSH_HOST="${SSH_HOST:-muy}"
SSH_USER="${SSH_USER:-ec2-user}"

# サーバー上のプロジェクトディレクトリ
PROD_DIR="${PROD_DIR:-/home/ec2-user/muybien}"

# 本番ドメイン（Let's Encrypt / nginx 設定用。未設定なら手動設定）
PROD_DOMAIN="${PROD_DOMAIN:-}"

# docker-compose ファイル名
COMPOSE_FILE="${COMPOSE_FILE:-docker-compose.prod.yml}"

# ローカルプロジェクトルート（scripts/ の親ディレクトリ）
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# rsync 除外パターン（本番で使うものだけを送る）
# 注意: 除外したパスは --delete でも本番から消えない。新しく除外したら、本番に残った分は手で消す。
RSYNC_EXCLUDES=(
  # フロントは nginx が配る dist だけ送る（ソース・package.json などは送らない）
  --include='/myapp-web/'
  --include='/myapp-web/app/'
  --include='/myapp-web/app/dist/***'
  --exclude='/myapp-web/***'
  # スマホアプリ（Muybien Memo）はサーバーで使わない
  --exclude='/myapp-mobile'
  # Claude Code の作業用フォルダ（worktree のコピー一式が入る）
  --exclude='.claude'
  # 文書・手元用のファイル
  --exclude='/*.md'
  --exclude='/docs'
  --exclude='/env.prod.example'
  --exclude='.git'
  --exclude='node_modules'
  --exclude='__pycache__'
  --exclude='*.pyc'
  --exclude='.env'
  --exclude='.env.prod'
  --exclude='myapp-api/django/log'
  --exclude='myapp-api/django/staticfiles'
  --exclude='myapp-api/django/media'
  --exclude='.DS_Store'
)
