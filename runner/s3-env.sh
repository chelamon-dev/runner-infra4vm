#!/bin/bash
# MMDS の metadata.s3（fireactions の pool metadata）から S3 の設定を読み、runner の .env に入れる。
# 無ければ何もせず終わる（VM の起動は止めない。sccache は認証エラーになるのでそこで気付く）。
set -euo pipefail
MMDS=http://169.254.169.254
ENV_FILE=/opt/runner/.env
token=$(curl --noproxy '*' -fsS --max-time 10 -X PUT -H 'X-Metadata-Token-TTL-Seconds: 60' "$MMDS/latest/api/token") || { echo "MMDS token を取得できない" >&2; exit 0; }
md=$(curl --noproxy '*' -fs --max-time 10 -H "X-Metadata-Token: $token" -H 'Accept: application/json' "$MMDS/latest/meta-data/s3") || { echo "metadata に s3 が無い" >&2; exit 0; }
get() { jq -er ".$1 | select(type == \"string\" and length > 0)" <<<"$md"; }
endpoint=$(get endpoint); region=$(get region); ak=$(get access_key); sk=$(get secret_key); bucket=$(get sccache_bucket)
ssl=false; [[ $endpoint == https://* ]] && ssl=true

# 再実行で重複しないよう消してから足す。ベースイメージの WebDAV 設定は S3 と競合するので外す
sed -i -E '/^(SCCACHE_WEBDAV_|SCCACHE_BUCKET=|SCCACHE_ENDPOINT=|SCCACHE_REGION=|SCCACHE_S3_USE_SSL=|AWS_|RCLONE_CONFIG_S3_)/d' "$ENV_FILE" /etc/environment
cat >> "$ENV_FILE" <<EOT
SCCACHE_BUCKET=$bucket
SCCACHE_ENDPOINT=$endpoint
SCCACHE_REGION=$region
SCCACHE_S3_USE_SSL=$ssl
AWS_ACCESS_KEY_ID=$ak
AWS_SECRET_ACCESS_KEY=$sk
AWS_REGION=$region
AWS_ENDPOINT_URL=$endpoint
RCLONE_CONFIG_S3_TYPE=s3
RCLONE_CONFIG_S3_PROVIDER=Other
RCLONE_CONFIG_S3_ENV_AUTH=true
RCLONE_CONFIG_S3_REGION=$region
RCLONE_CONFIG_S3_ENDPOINT=$endpoint
EOT
echo "S3 の設定を注入した ($endpoint, sccache bucket $bucket)"
