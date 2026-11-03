#!/bin/bash
# fireactions ノード（VM）のセットアップ。release の node-<tag>.tar.gz を展開した場所で root が実行する。
# 前提: /etc/fireactions/site.env と github-app-key.pem（cloud-init の user-data が置く）。
# 再実行してよい（バイナリは入れ直し、thin pool は既にあれば触らない）。
set -euo pipefail
cd "$(dirname "$0")"
. ./versions.env

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -yq --no-install-recommends lvm2 thin-provisioning-tools dmsetup iptables nftables curl ca-certificates

fetch() { # <url> <sha256> <dest>
  curl -fsSL -o "$3" "$1"
  echo "$2  $3" | sha256sum -c - >/dev/null
}
dl=$(mktemp -d); trap 'rm -rf "$dl"' EXIT
fetch "https://github.com/containerd/containerd/releases/download/v${CONTAINERD_VERSION}/containerd-${CONTAINERD_VERSION}-linux-amd64.tar.gz" "$CONTAINERD_SHA256" "$dl/containerd.tgz"
tar -xzf "$dl/containerd.tgz" -C "$dl"
install -m 0755 "$dl"/bin/{containerd,ctr,containerd-shim-runc-v2} /usr/local/bin/
fetch "https://github.com/firecracker-microvm/firecracker/releases/download/v${FIRECRACKER_VERSION}/firecracker-v${FIRECRACKER_VERSION}-x86_64.tgz" "$FIRECRACKER_SHA256" "$dl/firecracker.tgz"
tar -xzf "$dl/firecracker.tgz" -C "$dl" --strip-components=1
install -m 0755 "$dl/firecracker-v${FIRECRACKER_VERSION}-x86_64" /usr/local/bin/firecracker
install -m 0755 "$dl/jailer-v${FIRECRACKER_VERSION}-x86_64" /usr/local/bin/jailer
fetch "https://github.com/hostinger/fireactions/releases/download/v${FIREACTIONS_VERSION}/fireactions-v${FIREACTIONS_VERSION}-linux-amd64.tar.gz" "$FIREACTIONS_SHA256" "$dl/fireactions.tgz"
tar -xzf "$dl/fireactions.tgz" -C "$dl" fireactions
install -m 0755 "$dl/fireactions" /usr/local/bin/fireactions
fetch "https://github.com/containernetworking/plugins/releases/download/v${CNI_PLUGINS_VERSION}/cni-plugins-linux-amd64-v${CNI_PLUGINS_VERSION}.tgz" "$CNI_PLUGINS_SHA256" "$dl/cni.tgz"
mkdir -p "$dl/cni" /opt/cni/bin && tar -xzf "$dl/cni.tgz" -C "$dl/cni"
install -m 0755 "$dl"/cni/{bridge,host-local,firewall} /opt/cni/bin/
install -m 0755 tc-redirect-tap /opt/cni/bin/tc-redirect-tap
install -D -m 0644 vmlinux /var/lib/fireactions/vmlinux

cp -a rootfs/. /
chmod 0755 /usr/local/lib/fireactions/*.sh
sysctl --system >/dev/null
systemctl daemon-reload
/usr/local/lib/fireactions/render-config.sh
systemctl enable --now fireactions-thinpool containerd fireactions-network-policy fireactions
systemctl restart fireactions
echo "installed: fireactions v${FIREACTIONS_VERSION}, firecracker v${FIRECRACKER_VERSION}, containerd v${CONTAINERD_VERSION}, kernel ${KERNEL_VERSION}"
