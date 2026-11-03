# runner-infra4vm

[chelamon-dev/runner-infra](https://github.com/chelamon-dev/runner-infra) の fireactions 部分を、PXE の diskless ノードではなく **1 台の VM に cloud-init で入れる**ためのもの。管理ノード・warewulf・compose のキャッシュ群は使わない。S3（Garage など）が別にあることが前提。

| 置き場 | 中身 |
|---|---|
| [node/](node/) | VM に入れるもの。`Containerfile` が microVM カーネル（6.18、runner-infra の `kernel.config`）と tc-redirect-tap をビルドし、release の `node-<tag>.tar.gz` に `install.sh`・`rootfs/`（systemd unit、containerd・CNI の設定、config の生成スクリプト）と一緒に入る。fireactions・Firecracker・containerd・CNI は `install.sh` が [versions.env](versions.env) の SHA256 で検証して upstream から取る |
| [runner/](runner/) | microVM のイメージ `ghcr.io/chelamon-dev/runner-infra4vm/runner`。runner-infra の公開イメージに rclone と `s3-env.sh`（MMDS から S3 の key を受け取って runner の環境に入れる）を足しただけ。鍵はイメージに焼かない |
| [cloud-init/](cloud-init/) | `render.sh` が `site.env`（ノードの設定）・GitHub App の鍵・root の公開鍵から user-data を作る |

## VM を作る（Proxmox の例）

1. GitHub App（organization の self-hosted runners 読み書き、Actions 読み、Metadata 読み。Webhook 不要）を作り、秘密鍵を手元に置く
2. `cp cloud-init/site.env.example site.env` を埋める（S3 の key、pool、台数、ラベル）
3. user-data を作って snippets に置く：
   ```bash
   cloud-init/render.sh site.env github-app-key.pem ~/.ssh/authorized_keys > fireactions-2.yaml
   scp fireactions-2.yaml root@<node>:/mnt/pve/cephfs/snippets/
   ```
4. VM：Ubuntu の cloud image、`cpu: host`（nested KVM）、OS ディスクと **空のディスクをもう 1 本**（`THINPOOL_DISK`、microVM のイメージ置き場）、`--cicustom user=cephfs:snippets/fireactions-2.yaml`。起動すると cloud-init が release を取って `install.sh` を走らせ、数分で runner が organization に現れる

台数を増やすなら `site.env` の `HOSTNAME` を変えて 3〜4 を繰り返す。設定を変えるなら VM の `/etc/fireactions/site.env` を直して `render-config.sh && systemctl restart fireactions`。

## 中身の決まり

- microVM からは外（NAT）と S3 のエンドポイントにしか届かない。ノード自身と `PRIVATE_SUBNET` は nftables で落とす（`render-config.sh` が生成）
- S3 の key は fireactions の pool metadata → MMDS → `s3-env.sh` で runner の `.env` に入る。信頼できないジョブを載せる pool には読み取り専用の key を渡す
- バージョンは [versions.env](versions.env) で固定し、runner-infra と揃える。fireactions はノードと runner イメージの agent で同じ版にする
- release：tag `v*` を push すると [release.yml](.github/workflows/release.yml) が GitHub-hosted runner でカーネルをビルドして release を作る（30 分ほど）。runner イメージは `runner/` の変更と週 1 回の定期で [runner-image.yml](.github/workflows/runner-image.yml) が GHCR に push する

## 確認

```bash
fireactions ps                                     # VM 上。runner が Idle か
journalctl -u fireactions -f
cat /var/lib/fireactions/pools/<pool>/<id>.log     # microVM のコンソール
```
