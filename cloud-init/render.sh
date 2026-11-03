#!/bin/bash
# user-data を作る: render.sh <site.env> <github-app-key.pem> <authorized_keys> > <name>.yaml
# Proxmox: cephfs の snippets に置き、qm set <id> --cicustom user=cephfs:snippets/<name>.yaml[,vendor=...]
# user-data を差し替えると Proxmox が作るホスト名と root の鍵は使われないので、ここで入れる。
set -euo pipefail
site=${1:?site.env}; key=${2:?github-app-key.pem}; keys=${3:?authorized_keys}
. "$site"
repo=chelamon-dev/runner-infra4vm
tgz="node-${RELEASE_TAG}.tar.gz"
sha=$(curl -fsSL "https://github.com/$repo/releases/download/${RELEASE_TAG}/SHA256SUMS" | awk -v f="$tgz" '$2==f{print $1}')
[ -n "$sha" ] || { echo "release ${RELEASE_TAG} に $tgz が無い" >&2; exit 1; }
cat <<YAML
#cloud-config
hostname: ${HOSTNAME}
manage_etc_hosts: true
disable_root: false
users:
  - name: root
    ssh_authorized_keys:
$(grep -v '^#' "$keys" | grep . | sed 's/^/      - /')
write_files:
  - path: /etc/fireactions/site.env
    permissions: "0600"
    content: |
$(grep -v '^#' "$site" | grep . | sed 's/^/      /')
  - path: /etc/fireactions/github-app-key.pem
    permissions: "0600"
    content: |
$(sed 's/^/      /' "$key")
runcmd:
  - mkdir -p /opt/runner-infra4vm && cd /opt/runner-infra4vm && curl -fsSL -o $tgz https://github.com/$repo/releases/download/${RELEASE_TAG}/$tgz && echo "$sha  $tgz" | sha256sum -c - && tar -xzf $tgz && bash install.sh
YAML
