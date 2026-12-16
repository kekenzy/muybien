#!/bin/bash
# requirements.txt が API のイメージに入っているものと違うときだけ、ライブラリを入れ直す。
# deploy_lightsail.sh が、コンテナを起動する前にサーバー上で実行する。
#
# イメージを丸ごと作り直すと apt の gcc からやり直しになり、512MB のインスタンスが固まる。
# そこで、今のイメージの上に pip install の層を1つ重ねる。
# - 一覧から消したライブラリはアンインストールされない。きれいにしたいときは BUILD=1 make deploy
# - Dockerfile_prd を変えたときは、これでは反映されない（BUILD=1 make deploy）
# - 1つ前のイメージは <名前>:before-requirements に残る
set -euo pipefail

API_CONTAINER="${API_CONTAINER:-muybien-api}"
REQ="${REQ:-myapp-api/django/requirements.txt}"
REQ_IN_IMAGE="/root/myapp-api/requirements.txt"

DOCKER="docker"
if ! docker info >/dev/null 2>&1; then
    DOCKER="sudo docker"
fi

image=$($DOCKER inspect -f '{{.Config.Image}}' "$API_CONTAINER" 2>/dev/null || true)
if [ -z "$image" ] || ! $DOCKER image inspect "$image" >/dev/null 2>&1; then
    echo "ℹ️  API のイメージがまだ無いので、ライブラリの確認はしません。"
    exit 0
fi

current=$($DOCKER run --rm --network none --entrypoint cat "$image" "$REQ_IN_IMAGE")
if [ "$current" = "$(cat "$REQ")" ]; then
    echo "📦 ライブラリは変わっていません。"
    exit 0
fi

echo "📦 requirements.txt が変わっているので、ライブラリを入れ直します（数分かかることがあります）..."
base="${image%:*}"
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cp "$REQ" "$dir/requirements.txt"
$DOCKER tag "$image" "$base:before-requirements"
cat > "$dir/Dockerfile" <<DOCKERFILE
FROM $base:before-requirements
COPY requirements.txt $REQ_IN_IMAGE
RUN pip install --no-cache-dir -r $REQ_IN_IMAGE
DOCKERFILE
if ! $DOCKER build -t "$image" "$dir"; then
    echo "❌ ライブラリを入れられませんでした。コンテナは今のまま動いています。"
    echo "   requirements.txt を直すか、gcc などが要る場合は BUILD=1 make deploy を試してください。"
    exit 1
fi
echo "✅ ライブラリを入れ直しました。"
