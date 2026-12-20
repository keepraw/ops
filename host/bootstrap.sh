#!/usr/bin/env bash
# 新 VPS 初始化（Debian / Ubuntu）：安装 Docker 和宿主机 Caddy，
# 并把 /etc/caddy/Caddyfile 设成只导入 /etc/caddy/sites/*.caddy。
# 只补齐缺少的工具，保留已有的 Docker 和自定义 Caddy 配置。
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "请在 root 终端按 README.md 的初始化步骤下载并执行 bash bootstrap.sh。" >&2
  exit 1
fi
with_docker=1
if [[ $# == 1 && $1 == --caddy-only ]]; then
  with_docker=0
elif (( $# )); then
  echo "用法：bash bootstrap.sh [--caddy-only]" >&2
  exit 2
fi
# shellcheck source=/dev/null
. /etc/os-release
case "$ID" in
  debian | ubuntu) ;;
  *) echo "只支持 Debian 和 Ubuntu，当前是 $ID。" >&2; exit 1 ;;
esac

export DEBIAN_FRONTEND=noninteractive
missing=()
for pkg in ca-certificates curl gnupg git python3 iproute2; do
  if [[ $(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null) != installed ]]; then
    missing+=("$pkg")
  fi
done
install_missing() {
  if (( $# )); then
    apt-get update -qq
    apt-get install -y -qq --no-remove --no-upgrade "$@"
  fi
}
install_missing "${missing[@]}"

missing=()
if (( with_docker )) && ! command -v docker > /dev/null; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL "https://download.docker.com/linux/$ID/gpg" -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" \
    > /etc/apt/sources.list.d/docker.list
  missing+=(docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin)
fi

if ! command -v caddy > /dev/null; then
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key \
    | gpg --dearmor --yes -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt \
    > /etc/apt/sources.list.d/caddy-stable.list
  missing+=(caddy)
fi
install_missing "${missing[@]}"

if (( with_docker )) && ! docker compose version >/dev/null 2>&1; then
  echo "请为已有 Docker 安装匹配的 Compose v2 插件，再运行 bash bootstrap.sh。不会替换已有引擎。" >&2
  exit 1
fi

MAIN=/etc/caddy/Caddyfile
WANT='import sites/*.caddy'
if [[ -L /etc/caddy || -L $MAIN || -L /etc/caddy/sites || ! -f $MAIN || ! -r $MAIN ]]; then
  echo "请先核对 Caddy 目录和主配置文件。" >&2
  exit 1
fi
changed=0
current=$(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' "$MAIN")
if [[ $current == "$WANT" ]]; then
  :
elif [[ -z $current || ${current//[[:space:]]/} == ':80{root*/usr/share/caddyfile_server}' ]]; then
  changed=1
  printf '%s\n' "$WANT" > "$MAIN"
else
  echo "$MAIN 已有自定义内容，没有改动。" >&2
  echo "请把里面的每个站点挪到 /etc/caddy/sites/<项目名>.caddy，再把 $MAIN 改成只有一行：$WANT" >&2
  exit 1
fi

mkdir -p /etc/caddy/sites
caddy validate --adapter caddyfile --config "$MAIN"
if [ -d /run/systemd/system ]; then
  if (( with_docker )); then systemctl enable -q --now docker; fi
  systemctl enable -q --now caddy
  if (( changed )); then systemctl reload caddy; fi
fi

if (( with_docker )); then docker --version; fi
echo "Caddy：$(caddy version)"
echo "站点配置放在 /etc/caddy/sites/<项目名>.caddy"
