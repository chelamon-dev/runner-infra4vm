# ランナーイメージ: chelamon-dev/runner-infra の公開イメージに、S3 の key を MMDS から受け取る層を足す。
# S3（sccache・BuildKit・job 間の受け渡し）の設定は s3-env.sh が起動時に /opt/runner/.env へ入れる。
ARG BASE=ghcr.io/chelamon-dev/fireactions-runner@sha256:94c039e83b47c0c58a6e190790285d9bdb3d28ac76f161a4c30c4f97a6def1c5
FROM ${BASE}
RUN apt-get update && apt-get install -y --no-install-recommends rclone && rm -rf /var/lib/apt/lists/*
COPY --chmod=0755 s3-env.sh /usr/local/lib/fireactions/s3-env.sh
COPY agent-s3.conf /etc/systemd/system/fireactions-agent.service.d/s3.conf
