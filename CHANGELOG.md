# CHANGELOG

## 2027-01-01 — 脆弱性チェックの失敗への対応と axios の更新（未デプロイ）

- 12/28 に「依存ライブラリの脆弱性チェック」が失敗した。原因は Pillow 13.0.0 の CVE-2026-137940（ImageMath の割り算で落ちる）だけで、直る版はまだ無い
- このアプリは ImageMath を使っていない（`lab/views.py` は Image・ImageOps だけ）ので、`audit.yml` の pip-audit で CVE-2026-137940 を除外した。直る版が出たら除外を外して Pillow を上げる
- フロントの axios を 1.21.1 → 1.23.0 に上げた（`package.json` の指定は `^1.23.0`）

## 2027-01-01 — モンスタースイーパーのプライバシーポリシーに、iCloud とみんなのランキング（Game Center）を書き足した

- `public/monstersweeper/privacy/`: 1条を「端末内に保存する情報」に差し替え、通信するのは課金・iCloud・みんなのランキングのときだけ、と足した
- 3条「みんなのランキング（iOS 版）」を新しく足し、以下を1つずつ繰り下げた（全10条）。第三者への提供（5条）に Game Center を除く旨を足した
- 差し替えで消えた「氏名やメールアドレスなど、利用者を特定できる情報は取得しない」の一文を、1条の頭に戻した（日本語・英語とも）
- 英語版も同じ内容にし、改定日 2027年1月1日を入れた。サポート・特商法の表記のページは変えていない

## 2026-12-30 — 公開をモンスタースイーパーの3ページだけにし、ほかはログイン画面へ戻した

- 2026-12-06 の再公開（`LAB_ONLY = false`）から、トップ・プロフィール・ポートフォリオ・お知らせが出ていた（12-28 の #18 のデプロイで新しく出たものではない）
- `src/lib/siteMode.ts`: `LAB_ONLY = true`。SPA は Lab（未ログインは `/lab/login`）だけにし、ほかの URL は `/lab` へ移す
- `/privacy` と `/picsco` も、`LAB_ONLY` の間はルートから外した。`/picsco/` の静的ファイルは nginx で `/lab/login` へ 302
- Lab のログイン画面・パスワード設定画面から、プライバシーポリシーへのリンクを外した
- 公開するのは、nginx が直接返す `/monstersweeper/privacy/`・`support/`・`legal/` だけ。画面のファイルと API は消していない

## 2026-12-27 — モンスタースイーパーのプライバシーポリシー・サポート・特商法の表記を置く

- `myapp-web/app/public/monstersweeper/` に `style.css` と `privacy/`・`support/`・`legal/` の `index.html` を追加（静的なページ。ストアの掲載に使う URL）
- 公開先: `https://muybien.jp/monstersweeper/privacy/`・`/support/`・`/legal/`。nginx の `try_files $uri $uri/` でそのまま返り、SPA には回らない。Django と nginx の設定は変えていない

## 2026-12-14 — 異常通知の宛先を Stella Studio に変更

- `[ALERT][MuyBienBase]…` の通知（Django・fail2ban・死活確認・OS の更新）の宛先の既定値を、個人の Gmail から stellastudio4xx@gmail.com に変更。ほかのアプリと同じ受信箱に集める
- 本番の `.env.prod` に `ALERT_EMAIL` があるときは、そちらが優先される。反映にはデプロイが要る
- `/privacy` に出している個人の連絡先は変えていない

## 2026-12-07 — fail2ban と死活確認を本番に入れた

- 本番で [docs/ALERTS.md](docs/ALERTS.md) の手順1〜6を実施。fail2ban（`sshd`・`nginx-limit-req`・`muybien-auth`・`muybien-scan`）と5分ごとの死活確認が動き始めた。それまでは設定がリポジトリにあるだけで、本番では動いていなかった
- `.env.prod` に `ALERT_SERVER_NAME` を追記し、rsyslog を入れて `/var/log/secure` を出した
- 遮断（192.0.2.1 で試して解除）と通知メール、`make prod-alert-test` の2通が届くことを確認

## 2026-12-07 — `.env` などを探すアクセスを 404 にし、繰り返す IP を遮断する

- nginx（`nginx/conf.d/production.conf`）: `.` で始まるファイル・フォルダ（`/.env`・`/.git/`・`/.aws/` など）を 404 にした。それまでは SPA の `try_files` で `/.env` にトップ画面が 200 で返っていた（`.env.prod` は公開フォルダの外にあり、中身は漏れていない）。`/.well-known/` は除き、80 番の `/.well-known/acme-challenge/`（証明書の更新）は `^~` で先に決めるようにした
- nginx: 80 番へのアクセスも fail2ban が読むログファイル（`/var/log/muybien-nginx/access.log`）に書くようにした（80 番だけを探しに来る IP も数えるため）
- fail2ban: jail `muybien-scan`（`deploy/fail2ban/filter.d/muybien-scan.conf`）を追加。`.env`・`.git/`・`.aws/`・WordPress・phpMyAdmin・PHP のシェルなど、このサイトに無いものへのアクセスが 10分に3回で1日遮断（繰り返せば倍々で最長1週間）し、`[ALERT][MuyBienBase][intrusion]` で通知する
- 反映には、デプロイのあと本番で fail2ban のコンテナの再起動が要る（手順は [docs/ALERTS.md](docs/ALERTS.md)）

## 2026-12-06 — 個人のホームページとして再公開（仕事の受付はしない・Stella Studio と分ける）

- `src/lib/siteMode.ts`: `LAB_ONLY = false` に戻し、新しく `WORK_INTAKE = false` を追加。トップ・プロフィール・ポートフォリオ・お知らせを出し、サービス（料金）・お問い合わせ・顧客ポータル（`/portal`）はルートとメニューから外して、開かれたらトップへ移す
- トップ: 「フリーランス受付中」のバッジ、「サービスを見る」「無料相談」のボタン、実績の数字（納品数など）、お問い合わせへの CTA を出さず、プロフィール・つくったものへのボタンにした。プロフィールの CTA も出さない
- API: 設定 `WORK_INTAKE_ENABLED`（本番の既定は無効）を追加し、無効の間は `/v1/api/contact` と `/v1/api/portal/*` を URL ごと出さない（404）
- 文言: migration `content.0006` で、最初の文言のままの見出しだけを個人サイト向けに書き換える（「Build Faster. Ship Smarter.」→「Hi, I'm Kenji. I build things.」など。Lab で直した値は上書きしない）
- `/privacy`: 運営者を Stella Studio（代表 永井 順子）から永井 謙史 個人に変え、窓口を個人のメールにした。取得する情報・利用目的・委託先を、お問い合わせフォームと顧客ポータルが無い今の形に合わせた（以前に取得した情報は記録として保管している旨を書いた）
- ピクスコの LP（`/picsco`）は、移す先が決まるまで置いておく

## 2026-11-24 — 一旦 Lab だけを公開

- `src/lib/siteMode.ts` の `LAB_ONLY = true` で、Lab（`/lab`）・プライバシーポリシー（`/privacy`）・ピクスコの LP（`/picsco`）だけを出すようにした
- トップ・プロフィール・サービス・ポートフォリオ・お知らせ・お問い合わせ・顧客ポータル（`/portal`）はルートから外し、開かれたら `/lab`（未ログインなら `/lab/login`）へ移す。ヘッダーのメニューとフッターのお問い合わせも出さない。Lab のログイン画面の「サイトに戻る」はプライバシーポリシーへのリンクに変えた
- 画面のファイルと API は消していない。戻すときは `LAB_ONLY` を `false` にしてビルド・デプロイする

## 2026-11-24 — プライバシーポリシーの代表者を変更

- `/privacy` の Stella Studio の代表者を「永井 謙史」から「永井 順子」に変更し、最終改定日（2026年11月24日）を表示。窓口メール・住所の扱い（請求があれば開示）は変えていない
- サイト自体は永井 謙史の個人ポートフォリオのため、`index.html` のタイトル・説明、フッターの ©、プロフィール、README・CLAUDE.md の説明は変えていない

## 2026-11-22 — 異常・攻撃をメールで知らせる

- 件名 `[ALERT][MuyBienBase][dos|intrusion|error|down] 要約` で kekenzy@gmail.com へ通知（司令塔の定期タスクが読む）。同じ種類は15分に1通まで、間の分はまとめて送る
- Django: 500 エラー（`ADMINS` + `AdminEmailHandler` を継承。本文にリクエストの中身・変数は載せない）、回数制限で止めた件数が10分に20件、Lab ログインのアカウントロック
- nginx: `limit_req` を追加（API 全体は毎秒20・まとめて100、ログイン系とお問い合わせは毎分30・まとめて10。`auth/refresh`・`auth/me` は対象外）。fail2ban 用にログをホストの `/var/log/muybien-nginx` にも書く
- fail2ban（Docker）と5分ごとの死活確認の設定・手順を追加（本番への導入は未実施）。詳細は [docs/ALERTS.md](docs/ALERTS.md)

## 2026-11-22 — お問い合わせ通知先の既定値を Gmail に変更

- `core/settings/common.py` の `CONTACT_NOTIFY_EMAIL` の既定値（環境変数がないときの送り先）を、勤務先のメールから stellastudio4xx@gmail.com に変更（`env.prod.example` と同じ値）。本番はすでに環境変数で同じ値を設定しているため、動きは変わらない

## 2026-11-19 — フロントの開発用ツールを更新

- vite 5 → 8・@vitejs/plugin-vue 5 → 6・vue-tsc 2 → 3・@tailwindcss/vite 4.3.5（セキュリティレビューの指摘4の残り。開発サーバーのパストラバーサルなど）
- `vite.config.ts` の `__dirname` を `import.meta.dirname` に置き換え（vite 8 の警告）
- Node は 20.19 以上が必要（Docker の `node:20-alpine` は 20.20）。手元で `make up` するときは、古い依存が残った `node_modules` のボリュームを作り直す

## 2026-11-18 — セキュリティレビューの Medium 指摘の対応

- 招待リンク（`lab/set-password`）で、無効にしたユーザーが自分を有効に戻せないようにし、回数制限を付けた
- サイトコンテンツの URL（`url`・`*_url`）に `javascript:` などを登録できないようにし、画面でも危険な URL はリンクにしない
- nginx でセキュリティヘッダー（HSTS・`nosniff`・`X-Frame-Options`・`Referrer-Policy`）を付け、nginx を 1.30 に更新
- `npm audit fix` で axios・vue などを更新
- CSP・PostgreSQL の更新・開発用ツール（vite・vue-tsc）のメジャー更新は未対応（ご本人の判断待ち）。詳細は [docs/SECURITY_REVIEW.md](docs/SECURITY_REVIEW.md)

## 2026-11-18 — OWASP Top 10:2025 / Mobile Top 10 2024 のセキュリティレビュー

- 結果は [docs/SECURITY_REVIEW.md](docs/SECURITY_REVIEW.md)（High 2・Medium 5・Low 12）
- High を修正: ユーザー管理の編集権限だけで `is_staff` を付けたり、上位ユーザー（スタッフ・スーパーユーザー）を編集・削除したりできたのを禁止
- High を修正: お問い合わせ（`POST /v1/api/contact`）に IP ごと 5 回/時の制限を追加（429 を返す）
- テストを 8 件追加

## 2026-11-12〜13 — プライバシーポリシーの追加

- `/privacy` を追加（`PrivacyView.vue`。全10項：事業者・取得する情報・利用目的・第三者提供・委託先と所在国（AWS 東京リージョン／Stripe 米国）・外部送信（Google Fonts）・安全管理措置（個人情報保護法32条）・開示などの請求・窓口・改定）
- お問い合わせフォームにプライバシーポリシーへの同意チェックを追加。API（`/v1/api/contact`）でも `agree_privacy: true` がなければ 400 を返す。`contact/tests.py` にテストを追加
- フッターにお問い合わせ・プライバシーポリシーへのリンクを追加
- 運営者は Stella Studio（代表 永井 謙史）。個人情報の窓口はお問い合わせフォームと stellastudio4xx＠gmail.com（ページ上は全角の＠で表示）
- 本番の `CONTACT_NOTIFY_EMAIL` を勤務先のメールから個人のメール（stellastudio4xx@gmail.com）に変更。変更前の設定はサーバーの `.env.prod.bak-20261113` に保存。`env.prod.example`・PRODUCTION.md・DEPLOYMENT.md の例も更新
- 制定日は 2026-11-13。同日に本番へデプロイ
- 残り：本番からお問い合わせをテスト送信し、通知メールが個人のメールに届くか確認する（SES がサンドボックスなら送信先アドレスの検証が必要）

## 2026-11-11 — API を Django 5.2 LTS へ移行

- Django 4.2.13 → 5.2.19（4.2 は 2026年4月でサポート終了）。あわせて DRF 3.18.3・simplejwt 5.5.1・django-cors-headers 4.9.0・gunicorn 27.0.0・Pillow 13.0.0・pillow-heif 1.8.1・psycopg2-binary 2.9.13・stripe 15.6.2・boto3 1.44.0 に更新（`pip-audit` で既知の脆弱性なし）
- コードの書き換えは不要だった（5.0〜5.2 で消えた機能は未使用、マイグレーションの追加なし）。API の応答は変わらない
- `lab/tests.py` に JWT（ログイン・ローテーション・失効）とコンタクトフォームのテストを追加
- `scripts/deploy.sh`: `BUILD=1 make deploy` の `BUILD` がサーバー側に渡らず、イメージが作り直されなかったのを修正
- 詳細・確認内容・戻し方: [DJANGO_5_2_MIGRATION.md](DJANGO_5_2_MIGRATION.md)

## 2026-07-14/15 — 永井のLab: RBAC・顧客管理・タスク・日記機能の追加

### 概要

「永井のLab」（管理者用SPA）に、ロールベースの権限管理（RBAC）と複数の管理画面を追加。
これまでは `is_superuser`/`is_staff` のみがフルアクセスできる単一画面（お問い合わせ一覧）だったが、
ロール単位でメニューごとの権限（なし/参照/参照・編集）を割り当てられるようになった。

### バックエンド（`myapp-api/django/lab/`）

- **新規モデル**（`models.py`）
  - `Role` — ロール（名前のみ）
  - `RoleMenuPermission` — ロール×メニューの権限レベル（0=なし, 1=参照, 2=参照・編集）
  - `UserProfile` — Django Userに紐づくLabプロフィール（`roles` M2M）
  - `Customer` — 顧客情報（お問い合わせからの引き継ぎ `source_contact`、Labログイン紐付け `user` を保持）
  - `MENU_CHOICES` にメニュー一覧（`contacts`, `customers`, `tasks`, `diary`, `users`, `roles`）を定義
- **マイグレーション** — `0002_role_userprofile_customer_rolemenupermission` を新規作成・適用（本作業でDBに反映済み）
- **権限チェック**（`permissions.py`）
  - `get_menu_level(user, menu_key)` — superuser/staffは常にフル権限、それ以外はユーザーの全ロールのうち最も強い権限レベルを採用
  - `MenuPermission` — DRFの `BasePermission`。ViewSetの `menu_key` 属性を見て、SAFEメソッドは参照権限、それ以外は編集権限を要求
- **招待フロー**（`invitations.py`）— 顧客をLabユーザーとして招待し、パスワード設定リンク付きメールを送信
- **新規API**（`views.py` / `urls.py`）
  - 顧客管理: `GET/POST /lab/customers`, `GET/PUT/DELETE /lab/customers/<id>`, `POST /lab/customers/<id>/invite`
  - タスク管理: `GET/POST /lab/tasks`, `GET/PUT/DELETE /lab/tasks/<id>`
  - 日記: `GET/POST /lab/diaries`, `GET/PUT/DELETE /lab/diaries/<id>`
  - ユーザー管理: `GET/POST /lab/users`, `GET/PUT/DELETE /lab/users/<id>`
  - 権限（ロール）管理: `GET/POST /lab/roles`, `GET/PUT/DELETE /lab/roles/<id>`
  - 初回パスワード設定: `POST /lab/set-password`（未認証・招待メールのリンクから利用）
- **Django Admin**（`admin.py`）— 上記モデルを管理サイトに登録

### フロントエンド（`myapp-web/app/src/`）

- **新規画面**（`views/lab/`）
  - `LabCustomerView.vue` — 顧客管理（Labへの招待ボタン含む）
  - `LabTaskView.vue` — タスク一覧
  - `LabDiaryView.vue` — 日記
  - `LabUserView.vue` — ユーザー管理
  - `LabRoleView.vue` — 権限管理（ロール作成・メニュー権限設定）
  - `LabSetPasswordView.vue` — 招待メールからの初回パスワード設定
- **`lib/permissions.ts`** — `canRead(menuKey)` / `canWrite(menuKey)` によるRBAC判定を追加
- **`router/index.ts`** — 各Labルートに `meta.menuKey` を設定し、`canRead` でアクセス制御。`LAB_MENU_ROUTES` でメニュー⇄パスを対応付け
- **`layouts/LabLayout.vue`** — ナビゲーションを `canRead` でフィルタ表示するよう変更
- **`views/lab/LabDashboardView.vue`** — 大幅拡張（お問い合わせ一覧の表示・権限対応）
- **バージョン** — `package.json` を `0.1.7` → `0.1.15` に更新

### ドキュメント

- `README.md` / `DOCUMENTATION.md` / `PRODUCTION.md` / `DEPLOYMENT.md` / `CLAUDE.md` に、永井のLabのRBACルール（新メニュー追加時に5箇所同時更新が必要な点など）を追記

### 本セッションでの対応

- `lab` アプリのモデル変更（Role/UserProfile/Customer/RoleMenuPermission）に対してマイグレーションファイルが未生成だったため、`makemigrations` で `0002_...` を生成し、ローカルDBに `migrate` を実行して適用。`makemigrations --check --dry-run` で差分なしを確認済み。
