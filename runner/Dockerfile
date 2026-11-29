# ランナーイメージ: chelamon-dev/runner-infra の公開イメージに、S3 の key を MMDS から受け取る層を足す。
# S3（sccache・BuildKit・job 間の受け渡し）の設定は s3-env.sh が起動時に /opt/runner/.env へ入れる。
ARG BASE=ghcr.io/chelamon-dev/fireactions-runner@sha256:94c039e83b47c0c58a6e190790285d9bdb3d28ac76f161a4c30c4f97a6def1c5
FROM ${BASE}
ARG RUNNER_VERSION=2.338.2
ARG RUNNER_SHA256=baebf204307bac6193480852732f0aba2ae97b6c5597c244f4d5558390147c40
RUN curl -fsSL --retry 3 "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz" -o /tmp/runner.tar.gz \
 && echo "${RUNNER_SHA256}  /tmp/runner.tar.gz" | sha256sum -c - \
 && rm -rf /opt/runner/bin /opt/runner/externals \
 && tar -xzf /tmp/runner.tar.gz -C /opt/runner --no-same-owner \
 && chown -R runner:docker /opt/runner \
 && rm /tmp/runner.tar.gz \
 && test "$(runuser -u runner -- /opt/runner/bin/Runner.Listener --version)" = "${RUNNER_VERSION}"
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
