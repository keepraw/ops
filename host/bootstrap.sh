#!/usr/bin/env bash
# 新 VPS 初始化（Debian / Ubuntu）：安装 Docker 和宿主机 Caddy，
# 并把 /etc/caddy/Caddyfile 设成只导入 /etc/caddy/sites/*.caddy。
# 可以重复执行。已有的 Caddyfile 不是 Caddy 安装时的默认内容时，不改它，报错退出。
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

umask 022
export DEBIAN_FRONTEND=noninteractive
install_missing() {
  local pkg
  local -a missing=()
  for pkg in "$@"; do
    if [[ $(dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null) != installed ]]; then
      missing+=("$pkg")
    fi
  done
  if (( ${#missing[@]} )); then
    apt-get update -qq
    apt-get install -y -qq --no-remove --no-upgrade "${missing[@]}"
  fi
}
install_missing ca-certificates curl gnupg git python3 iproute2

if (( with_docker )) && ! command -v docker > /dev/null; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL "https://download.docker.com/linux/$ID/gpg" -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" \
    > /etc/apt/sources.list.d/docker.list
  install_missing docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
fi

if (( with_docker )) && ! docker compose version >/dev/null 2>&1; then
  echo "请为已有 Docker 安装匹配的 Compose v2 插件，再运行 bash bootstrap.sh。不会替换已有引擎。" >&2
  exit 1
fi

if ! command -v caddy > /dev/null; then
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key \
    | gpg --dearmor --yes -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt \
    > /etc/apt/sources.list.d/caddy-stable.list
  install_missing caddy
fi

MAIN=/etc/caddy/Caddyfile
WANT='import sites/*.caddy'
if [[ -L /etc/caddy || -L $MAIN || -L /etc/caddy/sites || ! -f $MAIN || ! -r $MAIN ]]; then
  echo "请先核对 Caddy 目录和主配置文件。" >&2
  exit 1
fi
current=$(sed '/^[[:space:]]*#/d' "$MAIN" | tr -d '[:space:]')
replace=0
if [[ -z $current || $current == ':80{root*/usr/share/caddyfile_server}' ]]; then
  replace=1
elif [[ $current != "${WANT// /}" ]]; then
  echo "$MAIN 已有自定义内容，没有改动。" >&2
  echo "请把里面的每个站点挪到 /etc/caddy/sites/<项目名>.caddy，再把 $MAIN 改成只有一行：$WANT" >&2
  exit 1
fi

service_user=caddy
if [ -d /run/systemd/system ]; then
  service_user=$(systemctl show caddy.service -p User --value)
  service_user=${service_user:-root}
fi
# 空目录允许首次安装。目录不可读时，Caddy 也可能把通配符当作空匹配。
if [[ ! -d /etc/caddy/sites ]]; then mkdir -m 0755 /etc/caddy/sites; fi
if ! runuser -u "$service_user" -- test -r /etc/caddy/sites ||
   ! runuser -u "$service_user" -- test -x /etc/caddy/sites; then
  echo "请先让 $service_user 可以列出并进入 /etc/caddy/sites，再重新运行。" >&2
  exit 1
fi

candidate=$MAIN
backup=
rollback=0
cleanup() {
  if (( rollback )); then
    if ! mv -f "$backup" "$MAIN"; then
      echo "恢复失败，请手动从 $backup 恢复 $MAIN。" >&2
      return
    fi
    echo "已恢复原 $MAIN。" >&2
    if systemctl is-active -q caddy; then
      systemctl reload caddy || echo "未能重新加载原配置，请检查 Caddy 服务。" >&2
    fi
  fi
  if [[ $candidate != "$MAIN" ]]; then rm -f "$candidate"; fi
  if [[ -n $backup ]]; then rm -f "$backup"; fi
}
trap cleanup EXIT
if (( replace )); then
  # 与主配置同目录，确保相对导入路径一致，并可原子替换。
  candidate=$(mktemp /etc/caddy/.Caddyfile.new.XXXXXXXX)
  printf '%s\n' "$WANT" > "$candidate"
  chmod 0644 "$candidate"
fi
runuser -u "$service_user" -- caddy validate --adapter caddyfile --config "$candidate"
if [ -d /run/systemd/system ] && (( with_docker )); then
  systemctl enable -q --now docker
fi
if (( replace )); then
  backup=$(mktemp /etc/caddy/.Caddyfile.old.XXXXXXXX)
  cp -p "$MAIN" "$backup"
  rollback=1
  mv -f "$candidate" "$MAIN"
fi
if [ -d /run/systemd/system ]; then
  systemctl enable -q --now caddy
  if (( replace )); then systemctl reload caddy; fi
fi
rollback=0

if (( with_docker )); then docker --version; fi
echo "Caddy：$(caddy version)"
echo "站点配置放在 /etc/caddy/sites/<项目名>.caddy"
