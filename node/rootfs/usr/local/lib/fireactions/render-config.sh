#!/bin/bash
# /etc/fireactions/site.env と github-app-key.pem から config.yaml と network-policy.nft を作る。
# site.env を変えたらこれを実行し、systemctl restart fireactions（nft は自動で入れ直す）。
set -euo pipefail
cd /etc/fireactions
. ./site.env
: "${GITHUB_ORG:?}" "${GITHUB_APP_ID:?}" "${POOL_NAME:?}" "${POOL_REPLICAS:?}" "${VM_VCPUS:?}" "${VM_MEM_MIB:?}" \
  "${RUNNER_IMAGE:?}" "${RUNNER_LABELS:?}" "${S3_ENDPOINT:?}" "${S3_REGION:?}" "${S3_ACCESS_KEY:?}" "${S3_SECRET_KEY:?}" \
  "${SCCACHE_BUCKET:?}" "${PRIVATE_SUBNET:?}"
[ -s github-app-key.pem ] || { echo "github-app-key.pem が無い" >&2; exit 1; }

s3_host=$(sed -E 's#^[a-z]+://##; s#[:/].*##' <<<"$S3_ENDPOINT")
s3_port=$(sed -nE 's#^[a-z]+://[^:/]+:([0-9]+).*#\1#p' <<<"$S3_ENDPOINT"); s3_port=${s3_port:-80}
labels=$(tr ',' '\n' <<<"$RUNNER_LABELS" | sed 's/^/    - /')

umask 077
cat > config.yaml <<YAML
# render-config.sh が site.env から生成した。直接編集せず site.env を直す。
bind_address: 127.0.0.1:8080
containerd:
  address: /run/containerd/containerd.sock
  namespace: fireactions
metrics:
  enabled: true
  address: 127.0.0.1:8081
github:
  app_id: ${GITHUB_APP_ID}
  app_private_key: |
$(sed 's/^/    /' github-app-key.pem)
pools:
- name: ${POOL_NAME}
  replicas: ${POOL_REPLICAS}
  runner:
    name: ${POOL_NAME}
    image: ${RUNNER_IMAGE}
    image_pull_policy: IfNotPresent
    group_id: 1
    organization: ${GITHUB_ORG}
    labels:
${labels}
  firecracker:
    binary_path: /usr/local/bin/firecracker
    kernel_image_path: /var/lib/fireactions/vmlinux
    # noapic は付けない（このカーネルは ACPI で virtio-mmio を列挙する）。root=/rw/ip= は fireactions が足す
    kernel_args: "console=ttyS0 reboot=k panic=1 pci=off psi=1"
    machine_config:
      mem_size_mib: ${VM_MEM_MIB}
      vcpu_count: ${VM_VCPUS}
    metadata:
      pool: ${POOL_NAME}
      # ランナーイメージの s3-env.sh が MMDS から読んで runner の環境に入れる（イメージには焼かない）
      s3:
        endpoint: ${S3_ENDPOINT}
        region: ${S3_REGION}
        access_key: ${S3_ACCESS_KEY}
        secret_key: ${S3_SECRET_KEY}
        sccache_bucket: ${SCCACHE_BUCKET}
log_level: info
YAML

umask 022
# microVM は外へは出られるが、ノード自身と内部網には S3 以外届かない
cat > network-policy.nft <<NFT
table inet fireactions_policy
flush table inet fireactions_policy
table inet fireactions_policy {
    chain input {
        type filter hook input priority filter - 5; policy accept;
        ct state established,related accept
        iifname "fireactions-br0" ip saddr 192.168.128.0/23 drop
    }
    chain forward {
        type filter hook forward priority filter - 5; policy accept;
        ct state invalid drop
        ct state established,related accept
        iifname "fireactions-br0" ip saddr 192.168.128.0/23 ip daddr ${s3_host} tcp dport ${s3_port} accept
        iifname "fireactions-br0" ip saddr 192.168.128.0/23 ip daddr ${PRIVATE_SUBNET} drop
    }
}
NFT
systemctl is-active -q fireactions-network-policy && systemctl reload fireactions-network-policy || true
echo "rendered /etc/fireactions/config.yaml and network-policy.nft"
