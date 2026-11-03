#!/bin/sh
# containerd devmapper 用の LVM thin pool を THINPOOL_DISK（site.env）に作る。既にあれば何もしない。
set -eu
. /etc/fireactions/site.env
: "${THINPOOL_DISK:?}"
modprobe dm_thin_pool
if vgs fireactions >/dev/null 2>&1; then exit 0; fi
[ -b "$THINPOOL_DISK" ] || { echo "no such disk: $THINPOOL_DISK" >&2; exit 1; }
vgcreate fireactions "$THINPOOL_DISK"
lvcreate --yes --type thin-pool --extents 90%FREE --name thinpool fireactions
