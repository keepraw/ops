#!/usr/bin/env bash
# 新 VPS 初始化（Debian / Ubuntu）：安装 Docker 和宿主机 Caddy，
# 并把 /etc/caddy/Caddyfile 设成只导入 /etc/caddy/sites/*.caddy。
# 可以重复执行。已有的 Caddyfile 不是 Caddy 安装时的默认内容时，不改它，报错退出。
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "请在 root 终端按 README.md 的初始化步骤下载并执行 bash bootstrap.sh。" >&2
  exit 1
fi
. /etc/os-release
case "$ID" in
  debian | ubuntu) ;;
  *) echo "只支持 Debian 和 Ubuntu，当前是 $ID。" >&2; exit 1 ;;
esac

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq ca-certificates curl gnupg

if ! command -v docker > /dev/null; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL "https://download.docker.com/linux/$ID/gpg" -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update -qq
  apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-compose-plugin
fi

if ! command -v caddy > /dev/null; then
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key \
    | gpg --dearmor --yes -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt \
    > /etc/apt/sources.list.d/caddy-stable.list
  apt-get update -qq
  apt-get install -y -qq caddy
fi

MAIN=/etc/caddy/Caddyfile
WANT='import sites/*.caddy'
mkdir -p /etc/caddy/sites
current=$(grep -v '^[[:space:]]*#' "$MAIN" 2> /dev/null | tr -d '[:space:]' || true)
if [ "$current" = "$(printf '%s' "$WANT" | tr -d '[:space:]')" ]; then
  :
elif [ -z "$current" ] || [ "$current" = ':80{root*/usr/share/caddyfile_server}' ]; then
  printf '%s\n' "$WANT" > "$MAIN"
else
  echo "$MAIN 已有自定义内容，没有改动。" >&2
  echo "请把里面的每个站点挪到 /etc/caddy/sites/<项目名>.caddy，再把 $MAIN 改成只有一行：$WANT" >&2
  exit 1
fi

caddy validate --adapter caddyfile --config "$MAIN"
if [ -d /run/systemd/system ]; then
  systemctl enable -q --now docker caddy
  systemctl reload caddy
fi

echo "完成。Docker：$(docker --version)"
echo "Caddy：$(caddy version)"
echo "站点配置放在 /etc/caddy/sites/<项目名>.caddy"
