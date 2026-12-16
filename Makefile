API_CONTAINER=muybien-api
WEB_CONTAINER=muybien-web

# docker グループ未所属時は sudo（本番サーバー等）
# 遅延評価(=)にして、$(DOCKER) を使わないターゲット（ios-install 等）実行時に
# docker info の応答待ちで make 全体が固まらないようにする
DOCKER = $(shell docker info >/dev/null 2>&1 && echo docker || echo sudo docker)

.DEFAULT_GOAL := help

.PHONY: help local-urls alert-test prod-alert-test

help:
	@echo ""
	@echo "使い方: make <コマンド>"
	@echo ""
	@echo "ローカル開発"
	@printf "  %-22s %s\n" "up" "コンテナを起動する"
	@printf "  %-22s %s\n" "down" "コンテナを停止する"
	@printf "  %-22s %s\n" "restart" "コンテナを再起動する"
	@printf "  %-22s %s\n" "db-up" "DB コンテナだけ起動する"
	@printf "  %-22s %s\n" "init-db" "DB の起動と muybiendb の有無を確認する"
	@printf "  %-22s %s\n" "migrate" "マイグレーションを適用する"
	@printf "  %-22s %s\n" "makemigrations" "マイグレーションファイルを生成する"
	@printf "  %-22s %s\n" "createsuperuser" "スーパーユーザーを作成する"
	@printf "  %-22s %s\n" "logs" "全コンテナのログを表示する"
	@printf "  %-22s %s\n" "api-logs" "API ログを表示する"
	@printf "  %-22s %s\n" "api-bash" "API コンテナのシェルを開く"
	@printf "  %-22s %s\n" "web-bash" "フロントコンテナのシェルを開く"
	@printf "  %-22s %s\n" "local-urls" "ローカル URL を表示する"
	@printf "  %-22s %s\n" "build-front" "フロントを本番用にビルドする"
	@printf "  %-22s %s\n" "docker-refresh" "未使用イメージとビルドキャッシュを削除する（ボリュームは残す）"
	@echo ""
	@echo "本番（Lightsail）"
	@printf "  %-22s %s\n" "deploy" "本番へデプロイする（イメージを丸ごと作り直すときは BUILD=1）"
	@printf "  %-22s %s\n" "prod-logs" "本番ログを表示する"
	@printf "  %-22s %s\n" "prod-migrate" "本番マイグレーションを適用する"
	@printf "  %-22s %s\n" "prod-createsuperuser" "本番スーパーユーザーを作成する"
	@printf "  %-22s %s\n" "prod-bash" "本番 API コンテナのシェルを開く"
	@printf "  %-22s %s\n" "prod-down" "本番コンテナを停止する"
	@printf "  %-22s %s\n" "prod-alert-test" "本番からテスト通知を送る（stellastudio4xx@gmail.com 宛て）"
	@echo ""
	@echo "スマホアプリ"
	@printf "  %-22s %s\n" "ios-install" "iPhone にインストールする（DEVICE=端末ID）"
	@printf "  %-22s %s\n" "android-install" "Android にインストールする（DEVICE=端末ID）"
	@printf "  %-22s %s\n" "ios-sim" "iOS シミュレータで起動する"
	@printf "  %-22s %s\n" "ios-release" "App Store 提出用 IPA をビルドする"
	@echo ""
local-urls:
	@echo ""
	@echo "ローカル URL:"
	@echo "  フロント           http://localhost:5173"
	@echo "  Lab ログイン       http://localhost:5173/lab/login"
	@echo "  顧客ポータル       http://localhost:5173/portal/login"
	@echo "  API                http://localhost:8000/v1/api/contact"
	@echo "  Django Admin       http://localhost:8000/admin/"
	@echo "  Mailpit            http://localhost:8025"
	@echo ""

# up:
# 	docker-compose up --build -d
# 	@$(MAKE) --no-print-directory local-urls

up:
	docker-compose --profile db up --build -d
	@$(MAKE) --no-print-directory local-urls

db-up:
	docker-compose --profile db up -d myapp-db

init-db:
	@echo "DB の起動を待機中..."
	@i=0; while [ $$i -lt 30 ]; do \
		$(DOCKER) exec muybien-db pg_isready -U postgres >/dev/null 2>&1 && break; \
		i=$$((i + 1)); sleep 1; \
	done
	@$(DOCKER) exec muybien-db pg_isready -U postgres >/dev/null 2>&1 \
		|| (echo "❌ muybien-db が起動していません。make up を実行してください。" && exit 1)
	@$(DOCKER) exec muybien-db psql -U postgres -tc "SELECT 1 FROM pg_database WHERE datname = 'muybiendb'" | grep -q 1 \
		|| $(DOCKER) exec muybien-db psql -U postgres -c "CREATE DATABASE muybiendb;"
	@echo "DB muybiendb を確認しました"

migrate: init-db
	$(DOCKER) exec $(API_CONTAINER) python manage.py migrate

makemigrations:
	$(DOCKER) exec $(API_CONTAINER) python manage.py makemigrations

createsuperuser:
	$(DOCKER) exec -it $(API_CONTAINER) python manage.py createsuperuser

down:
	docker-compose --profile db down

restart: down up

# 未使用の Docker リソースをクリア（イメージ・コンテナ・ネットワーク・ビルドキャッシュ）
# ※ ボリュームは削除しない（DB データ保護）
docker-refresh:
	@echo "未使用の Docker リソースを削除します（ボリュームは対象外）..."
	$(DOCKER) system prune -af
	$(DOCKER) builder prune -af
	@echo "完了"

logs:
	docker-compose logs -f --tail=200

api-logs:
	$(DOCKER) logs -f $(API_CONTAINER)

api-bash:
	$(DOCKER) exec -it $(API_CONTAINER) bash

web-bash:
	$(DOCKER) exec -it $(WEB_CONTAINER) sh

# ─────────────────────────────────────────
# フロントエンドビルド（デプロイ前に実行）
# ─────────────────────────────────────────
build-front:
	cd myapp-web/app && npm run build

# ─────────────────────────────────────────
# 本番デプロイ（muy = EC2）
# ─────────────────────────────────────────
prod-deploy:
	@bash scripts/deploy.sh

prod-logs:
	@bash scripts/prod-logs.sh

prod-migrate:
	@bash scripts/prod-migrate.sh

prod-createsuperuser:
	@bash scripts/prod-createsuperuser.sh

prod-bash:
	@bash scripts/prod-bash.sh

prod-down:
	@bash scripts/prod-down.sh

deploy: prod-deploy

# 異常・攻撃の通知のテスト（docs/ALERTS.md）。ローカルは Mailpit に届く。
# prod-alert-test は stellastudio4xx@gmail.com へ実際に送る（Django 側 1 通 + サーバー側 1 通）
alert-test:
	$(DOCKER) exec $(API_CONTAINER) python manage.py alert test

prod-alert-test:
	@bash scripts/prod-alert-test.sh

# ─────────────────────────────────────────
# Flutterアプリ（Muybien Memo）実機インストール／シミュレータ起動／リリース
# ─────────────────────────────────────────
ios-install:
	@bash scripts/deploy.sh --ios --run $(DEVICE)

android-install:
	@bash scripts/deploy.sh --android --run $(DEVICE)

# iOSシミュレータでローカルAPI(localhost:8000)に繋いでデバッグ起動（DEVICE=シミュレータ名/UDIDで指定可）
ios-sim:
	@bash scripts/deploy.sh --ios-sim "$(DEVICE)"

# App Store 提出用 IPA をビルド（exportOptions.plist が無ければ Xcode の Team ID から自動生成）
ios-release:
	@bash scripts/deploy.sh --ios-release
