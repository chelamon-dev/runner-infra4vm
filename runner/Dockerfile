# ランナーイメージ: chelamon-dev/runner-infra の公開イメージに、S3 の key を MMDS から受け取る層を足す。
# S3（sccache・BuildKit・job 間の受け渡し）の設定は s3-env.sh が起動時に /opt/runner/.env へ入れる。
ARG BASE=ghcr.io/chelamon-dev/fireactions-runner@sha256:94c039e83b47c0c58a6e190790285d9bdb3d28ac76f161a4c30c4f97a6def1c5
FROM ${BASE}
RUN apt-get update && apt-get install -y --no-install-recommends rclone && rm -rf /var/lib/apt/lists/*
# ベースイメージは管理ノードのキャッシュ（192.168.128.1: crates proxy、registry mirror、WebDAV の sccache）を
# 前提にしている。ここには無いので外し、sccache は S3、リンカは mold（gcc の -fuse-ld）にする。
RUN rm -f /opt/rust/cargo/config.toml /home/runner/.cargo/config.toml /etc/skel/.cargo/config.toml \
 && printf '{ "log-driver": "json-file", "log-opts": { "max-size": "64m", "max-file": "3" } }\n' > /etc/docker/daemon.json \
 && : > /etc/buildkit/buildkitd.toml \
 && sed -i '/^SCCACHE_WEBDAV_/d' /opt/runner/.env \
 && echo 'CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_RUSTFLAGS=-C link-arg=-fuse-ld=mold' >> /opt/runner/.env
COPY --chmod=0755 s3-env.sh /usr/local/lib/fireactions/s3-env.sh
COPY agent-s3.conf /etc/systemd/system/fireactions-agent.service.d/s3.conf
