# 本番環境の設定

Django アプリ（`core/settings/`）が参照する **環境変数** と、本番で必要な **付帯作業** をまとめています。デプロイ手順そのものは [DEPLOYMENT.md](DEPLOYMENT.md) を参照してください。

---

## 前提

- 本番では **`DEBUG=False`**（`core/settings/environments/production.py` で固定）。
- 秘密情報（`SECRET_KEY`、DB パスワード、SES 認証情報など）は **リポジトリに含めず**、サーバの `.env.prod` で管理する。
- `.env.prod` は `docker-compose.prod.yml` の `env_file` 経由でコンテナに渡される。
- `.env.prod` は `.gitignore` 対象。**コミットしない。**
- 本番サーバー（Amazon Linux）では `ec2-user` が **docker グループに未所属** のことがあり、`docker` コマンドには **`sudo`** が必要です（例: `sudo docker exec ...`）。

---

## `.env.prod` と `make prod-deploy` の関係

よくある誤解: **ローカルの `.env.prod` を編集して `make prod-deploy` しても、本番には反映されません。**

| 操作 | `.env.prod` は反映される？ |
|------|---------------------------|
| ローカルで `.env.prod` を編集 → `make prod-deploy` | ❌ **反映されない**（rsync で転送しない） |
| **サーバー上**で `.env.prod` を編集 → `make prod-deploy` | ✅ **反映される**（`docker compose up -d` でコンテナ再作成時に読み込む） |
| サーバー上で `.env.prod` を編集 → `docker compose restart` のみ | ❌ **反映されない**（起動時の環境変数がそのまま） |
| サーバー上で `.env.prod` を編集 → `docker compose up -d myapp-api` | ✅ **反映される** |

### 仕組み

```
[ローカル PC]                         [本番サーバー /home/ec2-user/muybien/]
  env.prod.example  ──参考用──►          .env.prod  ← ここだけが本番の正
  .env.prod（あっても）                  ↑
       │                                 │ docker-compose.prod.yml の env_file
       └── rsync 除外 ──転送されない ──►  myapp-api / myapp-db コンテナ
```

`make prod-deploy` がやること:

1. フロントをビルド
2. **コード**を rsync で転送（`.env.prod` は **除外**）
3. サーバーで `docker compose up --build -d` → その時点の **サーバー上の `.env.prod`** を読んでコンテナ起動

### `.env.prod` を変更したときの手順

**必ずサーバー上のファイルを編集**してください。

```bash
ssh muy
nano /home/ec2-user/muybien/.env.prod
# 保存後、コンテナを再作成（restart だけでは不可）
cd /home/ec2-user/muybien
sudo docker compose -f docker-compose.prod.yml up -d myapp-api
```

またはローカルから:

```bash
make prod-deploy   # コード変更と一緒にデプロイする場合（up -d も実行される）
```

### 現在の設定を確認する

ファイルとコンテナ内の値が一致しているか:

```bash
ssh muy 'grep DEFAULT_FROM_EMAIL /home/ec2-user/muybien/.env.prod'
ssh muy 'sudo docker exec muybien-api python manage.py shell -c "from django.conf import settings; print(settings.DEFAULT_FROM_EMAIL)"'
```

両方の出力が同じなら `.env.prod` は正しく読み込まれています。

---

## 環境変数一覧

設定ファイルのテンプレート: `env.prod.example`

### 必須（本番）

| 変数名 | 説明 | 例・備考 |
|--------|------|----------|
| `SECRET_KEY` | Django の署名・暗号化用 | `setup_lightsail.sh` で自動生成可 |
| `ALLOWED_HOSTS` | 許可するホスト（カンマ区切り） | `yourdomain.com,www.yourdomain.com` |
| `RDS_DB_NAME` | PostgreSQL DB 名 | `muybiendb` |
| `RDS_USERNAME` | DB ユーザー | `postgres` |
| `RDS_PASSWORD` | DB パスワード | 強力なランダム文字列 |
| `RDS_HOSTNAME` | DB ホスト | `myapp-db`（Docker 内部名） |
| `RDS_PORT` | DB ポート | `5432` |
| `POSTGRES_DB` | Docker DB コンテナ用 DB 名 | `RDS_DB_NAME` と同じ値 |
| `POSTGRES_USER` | Docker DB コンテナ用ユーザー | `RDS_USERNAME` と同じ値 |
| `POSTGRES_PASSWORD` | Docker DB コンテナ用パスワード | `RDS_PASSWORD` と同じ値 |

### CORS / フロント URL

| 変数名 | 説明 | 例 |
|--------|------|-----|
| `CORS_ALLOWED_ORIGINS` | 許可するフロントオリジン（カンマ区切り） | `https://yourdomain.com,https://www.yourdomain.com` |
| `FRONTEND_BASE_URL` | 招待メール等に載せるフロントの公開 URL（**必須**。未設定だと `http://localhost:5173`） | `https://yourdomain.com` |

### 決済（顧客ポータル・Stripe）

顧客ポータル（`/portal`）のカード登録機能に使用します。未設定でも他機能（Lab・コンタクトフォーム）には影響しません。

| 変数名 | 説明 | 設定場所 |
|--------|------|----------|
| `STRIPE_SECRET_KEY` | Stripeシークレットキー（サーバー側） | `.env.prod`（バックエンド） |
| `STRIPE_PUBLISHABLE_KEY` | Stripe公開可能キー（参考。実際にフロントが使うのは下記） | `.env.prod`（バックエンド） |
| `VITE_STRIPE_PUBLISHABLE_KEY` | Stripe公開可能キー（フロントエンド） | `myapp-web/app/.env` |

> **注意**: `VITE_STRIPE_PUBLISHABLE_KEY` は **Viteのビルド時**に埋め込まれます。`make prod-deploy` はローカルで `npm run build` してからサーバーへ転送するため、**ローカルの `myapp-web/app/.env` にキーを設定してからビルド**する必要があります（`.env.prod` を本番サーバーで編集しても、フロントの公開鍵は反映されません）。
>
> 本番運用時はStripeの **本番キー**（`pk_live_...` / `sk_live_...`）に切り替えてください。テスト中は `pk_test_...` / `sk_test_...` を使用します。

### メール送信（AWS SES）

本番ではコンタクトフォーム通知に **Amazon SES（Simple Email Service）の SMTP エンドポイント** を使用します。

Django は SMTP クライアントとして SES に接続し、お問い合わせ内容を `CONTACT_NOTIFY_EMAIL` へ送信します。

| 変数名 | 説明 | 設定例（MuyBien） |
|--------|------|-------------------|
| `EMAIL_BACKEND` | Django のメールバックエンド | `django.core.mail.backends.smtp.EmailBackend` |
| `EMAIL_HOST` | SES の SMTP エンドポイント（**リージョンごとに固定**） | `email-smtp.ap-northeast-1.amazonaws.com` |
| `EMAIL_PORT` | SMTP ポート（STARTTLS） | `587` |
| `EMAIL_USE_TLS` | STARTTLS を使う | `True` |
| `EMAIL_USE_SSL` | SMTPS（465）を使う場合のみ `True` | `False` |
| `EMAIL_HOST_USER` | **SES で作成した SMTP ユーザー名** | `AKIAxxxxxxxxxxxx` 形式 |
| `EMAIL_HOST_PASSWORD` | **SES で作成した SMTP パスワード** | 作成時に一度だけ表示される文字列 |
| `DEFAULT_FROM_EMAIL` | 送信元（**SES で検証済み**のアドレス） | `noreply@muybien.jp` |
| `CONTACT_NOTIFY_EMAIL` | お問い合わせ通知先 | `stellastudio4xx@gmail.com` |

> **重要**: `EMAIL_HOST_USER` / `EMAIL_HOST_PASSWORD` は **IAM の通常アクセスキー（コンソールログイン用）とは別物** です。  
> AWS SES コンソールの「SMTP 認証情報を作成」から発行する **SES 専用の SMTP 資格情報** を `.env.prod` に設定します。

### Django Admin

本番の `/admin/` は既定で閉じます。使うときだけ `.env.prod` に `ADMIN_ENABLED=true` を入れて API コンテナを再作成し、作業後は外してください。ローカル開発では常に開いています。

| 変数名 | 説明 | 設定例 |
|--------|------|--------|
| `ADMIN_ENABLED` | `true` / `1` / `yes` のときだけ本番の Django Admin を開く | 普段は未設定。作業時だけ `true` |

### 日記の写真（S3）

未設定のあいだはサーバー内の `/media/` に保存します。設定後の新規写真は非公開 S3 に入り、7 日間の署名付き URL で表示します。手順は [DIARY_PHOTOS.md](DIARY_PHOTOS.md)。

| 変数名 | 説明 | 設定例 |
|--------|------|--------|
| `AWS_S3_DIARY_BUCKET` | 日記写真用バケット。空ならサーバー内 media | `muybien-diary-photos` |
| `AWS_S3_REGION` | バケットのリージョン | `ap-northeast-1` |

Lightsail のインスタンスロールでは通常の S3 に書けません。`diary/*` と `memo/*` を許可した IAM ユーザーのアクセスキーを `.env.prod` に置きます。手順は [DIARY_PHOTOS.md](DIARY_PHOTOS.md)。

---

#### SES 設定の全体像

```
[コンタクトフォーム]
       │
       ▼
[Django / muybien-api] ──SMTP(587/TLS)──► [Amazon SES ap-northeast-1]
       │                                        │
       │                                        ▼
       └──────────────────────────────► [CONTACT_NOTIFY_EMAIL へ配信]
```

1. SES で **送信元ドメイン**（`muybien.jp`）を検証する
2. （必要なら）**サンドボックス解除**を申請する
3. SES コンソールで **SMTP 認証情報** を作成する
4. サーバの `.env.prod` に反映し、API コンテナを再起動する

---

#### 手順 1: AWS リージョンを確認する

SES は **リージョン単位** で設定します。Lightsail インスタンスが東京なら **`ap-northeast-1`（アジアパシフィック・東京）** を使います。

1. [AWS マネジメントコンソール](https://console.aws.amazon.com/) にログイン
2. 右上のリージョンを **「アジアパシフィック（東京）ap-northeast-1」** に変更
3. サービス検索で **「Amazon SES」**（Simple Email Service）を開く

> `EMAIL_HOST` はこのリージョンに合わせる必要があります。  
> 東京: `email-smtp.ap-northeast-1.amazonaws.com`  
> 一覧: [AWS SES SMTP エンドポイント](https://docs.aws.amazon.com/ses/latest/dg/smtp-connect.html)

---

#### 手順 2: 送信元ドメインを検証する

`DEFAULT_FROM_EMAIL`（例: `noreply@muybien.jp`）から送るには、**ドメインまたはメールアドレスの所有者確認** が必要です。ドメイン単位の検証を推奨します。

1. SES コンソール左メニュー → **Identities（ID）** → **Create identity（ID を作成）**
2. **Identity type**: **Domain** を選択
3. **Domain**: `muybien.jp` を入力
4. （推奨）**Easy DKIM** を有効のまま → **Create identity**

**DNS レコードの追加（ムームードメイン / dnsv.jp 利用時）**

SES に表示される **CNAME レコード（DKIM 用 3 件）** を、ドメインの DNS 管理画面に追加します。

| 種別 | 名前（ホスト） | 値 |
|------|---------------|-----|
| CNAME | SES が表示する `xxxx._domainkey.muybien.jp` | SES が表示する値 |

追加後、SES の Identities 画面で `muybien.jp` の **Verification status** が **Verified（検証済み）** になるまで待ちます（数分〜最大 72 時間）。

**SPF（任意だが推奨）**

DNS に TXT レコードを追加：

```
v=spf1 include:amazonses.com ~all
```

---

#### 手順 3: サンドボックス解除（本番運用に必須）

SES は初期状態 **サンドボックス** です。サンドボックス中は次の制限があります。

- **検証済みアドレスにしか送れない**（任意のお客様アドレスへは送れない）
- 送信量に上限あり

コンタクトフォームは **検証済みの `CONTACT_NOTIFY_EMAIL` へ通知** するだけなら、サンドボックスでも動作します。  
ただし将来の拡張や運用安定のため、**本番アクセス（Production access）の申請** を推奨します。

1. SES コンソール左メニュー → **Account dashboard（アカウントダッシュボード）**
2. **Sending limits** 付近の **Request production access（本番アクセスをリクエスト）** をクリック
3. フォーム入力例：
   - **Mail type**: Transactional
   - **Website URL**: `https://muybien.jp`
   - **Use case**: ポートフォリオサイトのお問い合わせフォームからの通知メール
4. 送信 → 通常 **24 時間以内** に AWS から承認メール

---

#### 手順 4: SMTP 認証情報を作成する（ここが `.env.prod` に入る値）

**はい、SMTP 認証情報は AWS SES コンソールで作成します。** IAM ユーザーのアクセスキーをそのまま使うのではなく、SES 専用の SMTP 資格情報を発行します。

1. SES コンソール左メニュー → **SMTP settings（SMTP 設定）**
2. **Create SMTP credentials（SMTP 認証情報を作成）** をクリック
3. **IAM ユーザー名**（自動生成で可）を確認 → **Create user（ユーザーを作成）**
4. 表示される **SMTP username** と **SMTP password** を **必ず控える**
   - パスワードは **この画面でしか表示されません**（再表示不可）
   - 紛失した場合は **新しい SMTP 認証情報を作り直す**

控えた値の対応：

| SES コンソールに表示 | `.env.prod` の変数 |
|---------------------|-------------------|
| SMTP username | `EMAIL_HOST_USER` |
| SMTP password | `EMAIL_HOST_PASSWORD` |

> 裏側では SES 用の IAM ユーザーが自動作成されますが、Django に設定するのは **SMTP username / password** です。  
> IAM アクセスキー ID / シークレットキーを直接 `.env.prod` に書く必要はありません。

---

#### 手順 5: `.env.prod` に反映する

サーバー上で編集：

```bash
ssh muy
nano /home/ec2-user/muybien/.env.prod
```

メール関連を次のように設定（値は実際の SMTP 認証情報に置き換え）：

```env
EMAIL_BACKEND=django.core.mail.backends.smtp.EmailBackend
EMAIL_HOST=email-smtp.ap-northeast-1.amazonaws.com
EMAIL_PORT=587
EMAIL_HOST_USER=AKIAxxxxxxxxxxxxxxxx
EMAIL_HOST_PASSWORD=（SES で表示された SMTP パスワード）
EMAIL_USE_TLS=True
EMAIL_USE_SSL=False
DEFAULT_FROM_EMAIL=noreply@muybien.jp
CONTACT_NOTIFY_EMAIL=stellastudio4xx@gmail.com
```

反映（**`restart` だけでは `.env.prod` は再読み込みされません**。コンテナを再作成してください）：

```bash
ssh muy 'cd /home/ec2-user/muybien && sudo docker compose -f docker-compose.prod.yml up -d myapp-api'
```

---

#### 手順 6: 送信テスト

**方法 A: Django shell から**

```bash
ssh muy 'sudo docker exec muybien-api python manage.py shell -c "
from django.core.mail import send_mail
from django.conf import settings
send_mail(
    subject=\"[MuyBien] SES テスト\",
    message=\"SMTP 設定のテストメールです。\",
    from_email=settings.DEFAULT_FROM_EMAIL,
    recipient_list=[settings.CONTACT_NOTIFY_EMAIL],
    fail_silently=False,
)
print(\"sent to\", settings.CONTACT_NOTIFY_EMAIL)
"'
```

**方法 B: 本番サイトのコンタクトフォームから送信**

https://muybien.jp/contact からテスト送信し、`CONTACT_NOTIFY_EMAIL` に届くか確認。

**方法 C: API 直接（curl）**

```bash
curl -s -X POST https://muybien.jp/v1/api/contact \
  -H "Content-Type: application/json" \
  -d '{"name":"テスト","email":"test@example.com","message":"SES動作確認"}'
```

---

#### よくあるエラーと対処

| 症状 | 原因 | 対処 |
|------|------|------|
| `Authentication Credentials Invalid` | SMTP ユーザー名/パスワードが誤り | SES で SMTP 認証情報を再作成し `.env.prod` を更新 |
| `Email address is not verified` | サンドボックス中に未検証アドレスへ送信 | 送信先を SES で検証するか、本番アクセス申請 |
| `Message rejected: Email address is not verified`（From） | `DEFAULT_FROM_EMAIL` が未検証 | `muybien.jp` ドメイン検証 + From を `@muybien.jp` に |
| 接続タイムアウト | `EMAIL_HOST` のリージョン不一致 | `ap-northeast-1` 用エンドポイントか確認 |
| メールが届かない（エラーなし） | 迷惑メールフォルダ / SPF 未設定 | SPF 追加、SES の送信統計・バウンスを確認 |

ログ確認：

```bash
make prod-logs
# または
ssh muy 'sudo docker logs muybien-api --tail=50'
```

---

#### 参考リンク

- [SMTP 経由で Amazon SES に接続する（AWS 公式）](https://docs.aws.amazon.com/ses/latest/dg/send-email-smtp.html)
- [SES SMTP エンドポイント一覧](https://docs.aws.amazon.com/ses/latest/dg/smtp-connect.html)
- [サンドボックスからの移行（本番アクセス）](https://docs.aws.amazon.com/ses/latest/dg/request-production-access.html)

---

## Django / アプリ固有の本番作業

### 1. マイグレーション

`docker-compose.prod.yml` の起動コマンドに `migrate` が含まれているため、通常デプロイ時に自動実行されます。

手動実行：

```bash
make prod-migrate
# または
ssh muy 'sudo docker exec muybien-api python manage.py migrate --noinput'
```

⚠️ **本番 DB のリセット（`flush`、ボリューム削除等）は絶対に行わないこと。**

### 2. 静的ファイル

`collectstatic` も起動コマンドに含まれています。Nginx が `/static/` を配信します。

### 3. スーパーユーザー / 永井のLab

公開サイトのお問い合わせ管理用に **「永井のLab」**（JWT ログイン）があります。ログインには Django スーパーユーザーが必要です。

| 画面 | URL |
|------|-----|
| Lab ログイン | `https://muybien.jp/lab/login` |
| Lab ダッシュボード | `https://muybien.jp/lab`（お問い合わせ一覧） |
| Django Admin | `https://muybien.jp/admin/`（既定では無効。使うときだけ `.env.prod` に `ADMIN_ENABLED=true` を入れて API コンテナを再作成し、作業後は外す） |

**初回デプロイ後、スーパーユーザー未作成だと Lab にログインできません。** 必ず一度作成してください。

```bash
# ローカルから
make prod-createsuperuser

# または SSH 直接
ssh muy 'sudo docker exec -it muybien-api python manage.py createsuperuser'
```

認証の概要は [README.md](README.md) の「永井のLab（管理者ログイン）」を参照。

顧客（一般ユーザー）向けの **顧客ポータル**（`/portal`）はLabの「顧客管理」から個別に招待して発行するため、本番でも追加のアカウント作成作業は不要です。詳細は [README.md](README.md) の「顧客ポータル（一般ユーザー向けログイン）」を参照。

### 4. 環境変数変更後

`.env.prod` を変更したあとは API コンテナを **再作成**（`up -d`）。`restart` では環境変数は更新されません。

```bash
ssh muy 'cd /home/ec2-user/muybien && sudo docker compose -f docker-compose.prod.yml up -d myapp-api'
```

---

## 本番コンテナ構成

`docker-compose.prod.yml` で以下 3 サービスが起動します：

| サービス | コンテナ名 | 役割 |
|---------|-----------|------|
| nginx | muybien-nginx | リバースプロキシ + SPA 配信 + SSL |
| myapp-api | muybien-api | Django + Gunicorn |
| myapp-db | muybien-db | PostgreSQL |

### ポートマッピング（デフォルト）

| ホスト | コンテナ | 用途 |
|--------|---------|------|
| 8090 | 80 | HTTP（→ HTTPS リダイレクト） |
| 8453 | 443 | HTTPS |

専用サーバーで標準ポートを使う場合は `docker-compose.prod.yml` を `80:80` / `443:443` に変更してください。詳細は [LIGHTSAIL_NETWORK_SETUP.md](LIGHTSAIL_NETWORK_SETUP.md)。

---

## OS のセキュリティ更新（自動）

2026-12-05 に設定。毎月の保守に含める「OS のセキュリティ更新の自動化」。
**アプリ側（Django・Vue・pip・npm）の更新はしない**（年1回のメンテナンスで行う）。

### 動き

| 項目 | 内容 |
|------|------|
| 何を入れるか | Amazon Linux 2023 の **セキュリティ更新だけ**（`dnf-automatic`、`upgrade_type = security`） |
| いつ | **毎日 04:00〜04:30（JST）**（`muybien-os-update.timer`。サーバーの時刻は UTC なので 19:00 UTC） |
| 再起動 | カーネルなど再起動が必要な更新が入ったら（`dnf needs-restarting -r`）、**そのまま自動で再起動**（1〜2分止まる） |
| 再起動のあと | 起動時に `muybien-os-update-boot.service` がサイト（トップと `/v1/api/site-content`）を最大10分確かめる |
| 失敗したとき | `[ALERT][MuyBienBase][error] OS のセキュリティ更新に失敗しました` を送る（[docs/ALERTS.md](docs/ALERTS.md) と同じ宛先・SES） |
| サイトが戻らないとき | `[ALERT][MuyBienBase][error] OS 更新のあと、サイトが応答しません` / `…再起動のあと、サイトが戻っていません` |
| 記録 | `/var/log/muybien-os-update.log`、`sudo journalctl -u muybien-os-update.service` |

成功したとき・再起動したときはメールを送らない（ログだけ）。

### 注意（Amazon Linux 2023 と 512MB の事情）

- **AL2023 は既定で版が固定**される（入れたときの `system-release` の版）。そのままの `dnf-automatic` では新しいリリースの修正が1件も入らない。
  そのため `/etc/dnf/vars/releasever` に `latest` を書き、最新リリースを追う。遅れは `sudo dnf check-release-update` で分かる。
  （設定前は 2026-06-22 版のままで、セキュリティ更新が 138 件たまっていた）
- **512MB では dnf がメモリ不足で落ちる**（最新版のメタデータを読むだけで約 150MB）。そのため **1GB のスワップファイル** `/swapfile` を足した（`/etc/fstab` に登録。zram より優先度を低く `pri=10`）。
- 再起動でサイトが戻るよう、`docker-compose.prod.yml` の 3 コンテナすべてに `restart: unless-stopped` を付けている（以前は API だけ無かった）。
- **SELinux ポリシーの作り直し（`semodule -B`）はメモリを 250MB 前後使う**。pcre2・selinux-policy の更新のときに走り、512MB では止まったようになることがある。
  初回（2026-12-05、138件）は約4時間かかった。そのとき行った対処:
  1. API コンテナを一時的に止める（`sudo docker update --restart always muybien-api && sudo docker stop muybien-api`。
     `unless-stopped` のまま手で止めると再起動後に戻らないので、先に `always` にする。終わったら `unless-stopped` に戻す）
  2. それでも進まないときは `semodule` を止める。SELinux は **Permissive** なので動作には影響しない。後に続く selinux-policy の更新で作り直される
  
  毎日の更新は数件ずつなので、普段はここまでかからない。根本の対策はメモリ 1GB へのプラン変更。

### ファイル

| ファイル | サーバー上の置き場所 |
|----------|----------------------|
| `deploy/os-update/automatic.conf` | `/etc/dnf/automatic.conf` |
| `deploy/os-update/muybien-os-update.sh` | `/home/ec2-user/muybien/deploy/os-update/`（`run` / `after-boot`） |
| `deploy/systemd/muybien-os-update.{service,timer}` | `/etc/systemd/system/` |
| `deploy/systemd/muybien-os-update-boot.service` | `/etc/systemd/system/` |
| `deploy/alert/muybien_alert.py` の `notify` | 失敗の通知に使う |

`dnf-automatic` 付属の `dnf-automatic*.timer` は使わない（無効のまま）。

### 入れ方（サーバーを作り直したとき。`ssh muy` で）

`make prod-deploy` でファイルを置いたあと、1回だけ行う。

```bash
# 1. DB のバックアップ
TS=$(TZ=Asia/Tokyo date +%Y%m%d%H%M)
sudo docker exec muybien-db sh -c 'pg_dump -U "$POSTGRES_USER" "$POSTGRES_DB"' | gzip > ~/backups/muybien_before_os_update_$TS.sql.gz

# 2. スワップ 1GB
sudo fallocate -l 1G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile
sudo swapon --priority 10 /swapfile
echo '/swapfile none swap defaults,pri=10 0 0' | sudo tee -a /etc/fstab

# 3. dnf-automatic と設定
sudo dnf install -y dnf-automatic
echo latest | sudo tee /etc/dnf/vars/releasever
cd /home/ec2-user/muybien
chmod +x deploy/os-update/muybien-os-update.sh
sudo cp deploy/os-update/automatic.conf /etc/dnf/automatic.conf
sudo cp deploy/systemd/muybien-os-update.service deploy/systemd/muybien-os-update.timer \
        deploy/systemd/muybien-os-update-boot.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable muybien-os-update-boot.service
sudo systemctl enable --now muybien-os-update.timer

# 4. 手動で1回動かす（再起動が必要なら、そのまま再起動する）
sudo systemctl start --no-block muybien-os-update.service
sudo tail -f /var/log/muybien-os-update.log
```

### 確かめ方

```bash
systemctl list-timers muybien-os-update.timer      # 次に動く時刻
sudo tail -n 50 /var/log/muybien-os-update.log     # 前回の結果
sudo dnf -q updateinfo list --security | wc -l     # 残っているセキュリティ更新（0 が正常）
sudo dnf -q needs-restarting -r                    # 再起動待ちが無いか
# 通知のテスト（stellastudio4xx@gmail.com へ1通届く）
sudo python3 deploy/alert/muybien_alert.py notify --kind error --force --summary 'テスト通知です（対応は不要です・OS 更新）' --body 'OS 更新の通知のテスト'
```

止めたいとき（大きな作業の前など）: `sudo systemctl stop muybien-os-update.timer`（戻すときは `start`）。

---

## ログの切り替えとジャーナルの上限

2026-12-06 に設定。ディスク（20GB）がログで埋まらないようにする。

| 対象 | 設定 | ファイル（サーバー上の置き場所） |
|------|------|----------------------------------|
| journald | 合計 **200MB まで**（`SystemMaxUse=200M`）、空きを 1GB 残す。設定前は 1.4GB あった | `deploy/journald/muybien.conf`（`/etc/systemd/journald.conf.d/muybien.conf`） |
| コンテナのログ（json-file） | 1コンテナ **10MB × 3 世代**（最大 30MB） | `docker-compose.prod.yml` の `x-logging`。**コンテナを作り直したときに効く**（`make prod-deploy`） |
| nginx のログ `/var/log/muybien-nginx/*.log` | 毎日・14日分・圧縮・`copytruncate` | `deploy/logrotate/muybien-nginx`（`/etc/logrotate.d/`） |
| Django の `app.log` | 毎週・8週分・圧縮・`copytruncate` | `deploy/logrotate/muybien-django`（`/etc/logrotate.d/`） |

- logrotate は OS 付属の `logrotate.timer`（毎日）で動く。
- `copytruncate` なので、ファイル名は変わらない。nginx・Django を止めずに切り替えられ、fail2ban（`backend = polling`）は同じファイルを読み続ける。
  fail2ban は 2026-12-07 に本番へ入れた（[docs/ALERTS.md](docs/ALERTS.md)）。切り替えのあとも検知が続くかは、最初の切り替え（翌日）のあとに
  `sudo docker exec muybien-fail2ban fail2ban-client status muybien-scan` の `Total failed` が増え続けることで確かめる（未確認）。

入れ方（`ssh muy` で、`cd /home/ec2-user/muybien`）:

```bash
sudo mkdir -p /etc/systemd/journald.conf.d
sudo cp deploy/journald/muybien.conf /etc/systemd/journald.conf.d/muybien.conf
sudo systemctl restart systemd-journald
sudo journalctl --vacuum-size=200M && sudo journalctl --disk-usage

sudo cp deploy/logrotate/muybien-nginx deploy/logrotate/muybien-django /etc/logrotate.d/
sudo logrotate -d /etc/logrotate.d/muybien-nginx /etc/logrotate.d/muybien-django   # 試し（何もしない）
```

---

## `.env.prod` 記述例（本番・イメージ）

実際の値は置き換えること。**このブロックをそのままコミットしない。**

```env
SECRET_KEY=（十分に長いランダム文字列）
ALLOWED_HOSTS=muybien.jp,www.muybien.jp,57.182.190.160,localhost

RDS_DB_NAME=muybiendb
RDS_USERNAME=postgres
RDS_PASSWORD=（強力なパスワード）
RDS_HOSTNAME=myapp-db
RDS_PORT=5432

POSTGRES_DB=muybiendb
POSTGRES_USER=postgres
POSTGRES_PASSWORD=（RDS_PASSWORD と同じ）

CORS_ALLOWED_ORIGINS=https://muybien.jp,https://www.muybien.jp

EMAIL_BACKEND=django.core.mail.backends.smtp.EmailBackend
EMAIL_HOST=email-smtp.ap-northeast-1.amazonaws.com
EMAIL_PORT=587
EMAIL_HOST_USER=AKIAxxxxxxxxxxxxxxxx
EMAIL_HOST_PASSWORD=（SES コンソール「SMTP 認証情報を作成」で表示されたパスワード）
EMAIL_USE_TLS=True
EMAIL_USE_SSL=False
DEFAULT_FROM_EMAIL=noreply@muybien.jp
CONTACT_NOTIFY_EMAIL=stellastudio4xx@gmail.com

# Django Admin は未設定だと無効。使うときだけ true
# ADMIN_ENABLED=true

AWS_S3_DIARY_BUCKET=（日記写真用バケット。空ならサーバー内 media）
AWS_S3_REGION=ap-northeast-1

STRIPE_SECRET_KEY=sk_live_（Stripeダッシュボードで発行）
STRIPE_PUBLISHABLE_KEY=pk_live_（Stripeダッシュボードで発行）
```

顧客ポータルのフロントエンドをビルドする前に、ローカルの `myapp-web/app/.env` にも同じ公開可能キーを設定すること（Viteはビルド時に埋め込むため）：

```env
VITE_STRIPE_PUBLISHABLE_KEY=pk_live_（Stripeダッシュボードで発行）
```

---

## 関連ドキュメント

| ドキュメント | 内容 |
|--------------|------|
| [DOCUMENTATION.md](DOCUMENTATION.md) | 索引 |
| [DEPLOYMENT.md](DEPLOYMENT.md) | Lightsail デプロイ |
| [SSL_SETUP.md](SSL_SETUP.md) | HTTPS |
| [LIGHTSAIL_NETWORK_SETUP.md](LIGHTSAIL_NETWORK_SETUP.md) | ネットワーク |
| [DIARY_PHOTOS.md](DIARY_PHOTOS.md) | 日記写真の S3 とアプリ手順 |
