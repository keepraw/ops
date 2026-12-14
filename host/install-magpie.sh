#!/usr/bin/env bash
set -euo pipefail
umask 077
[[ $(id -u) == 0 ]] || { echo "请用 root 执行" >&2; exit 1; }
[[ -d /run/systemd/system ]] || { echo "需要 systemd" >&2; exit 1; }
. /etc/os-release
[[ $ID == debian || $ID == ubuntu ]] || { echo "仅支持 Debian/Ubuntu" >&2; exit 1; }
main=/etc/caddy/Caddyfile
site=/etc/caddy/sites/magpie.caddy
project=/opt/magpie
config=$project/.env
[[ -f $main && -d /etc/caddy/sites ]] || { echo "请先执行 host/bootstrap.sh" >&2; exit 1; }
[[ $(grep -v '^[[:space:]]*#' "$main" | tr -d '[:space:]') == 'importsites/*.caddy' ]] || { echo "Caddyfile 不符合 ops 规范" >&2; exit 1; }
systemctl is-active --quiet caddy
caddy validate --config "$main"
saved_user= saved_domain=
if [[ -e $project ]]; then
  [[ -d $project && ! -L $project && $(stat -c %u "$project") == 0 ]] || { echo "/opt/magpie 必须是 root 所有的目录" >&2; exit 1; }
fi
if [[ -e $config ]]; then
  [[ -f $config && ! -L $config && $(stat -c %u "$config") == 0 ]] || { echo ".env 必须是 root 所有的普通文件" >&2; exit 1; }
  (( (8#$(stat -c %a "$config") & 0022) == 0 )) || { echo ".env 权限过宽" >&2; exit 1; }
  grep -qEv '^(#|$|MAGPIE_RUN_USER=|MAGPIE_ADDR=|MAGPIE_WEB_URL=|MAGPIE_PUBLIC_URL=|MAGPIE_TRUST_PROXY=)' "$config" && { echo ".env 有未知配置，先人工检查" >&2; exit 1; } || true
  saved_user=$(sed -n 's/^MAGPIE_RUN_USER=//p' "$config" | head -1)
  saved_domain=$(sed -n 's|^MAGPIE_WEB_URL=https://||p' "$config" | head -1)
fi
read -r -p "Magpie 运行用户 [${saved_user:-dev}]: " account
account=${account:-${saved_user:-dev}}
[[ $account =~ ^[a-zA-Z_][a-zA-Z0-9_.-]*\$?$ ]] || { echo "用户名格式错误" >&2; exit 1; }
[[ -z $saved_user || $account == "$saved_user" ]] || { echo "运行用户变更需要单独迁移数据" >&2; exit 1; }
if [[ $account == root ]]; then echo "警告：Magpie 及其 Agent 将以 root 运行"; fi
if ! getent passwd "$account" >/dev/null; then
  read -r -p "用户不存在，是否创建？[y/N] " answer
  [[ $answer == [yY] ]] || exit 1
  useradd -m -s /bin/bash -- "$account"
fi
IFS=: read -r _ _ uid _ _ home _ < <(getent passwd "$account")
[[ -d $home && $home == /* ]] || { echo "用户 home 无效" >&2; exit 1; }
read -r -p "HTTPS 域名 [${saved_domain}]: " domain
domain=${domain:-$saved_domain}; domain=${domain,,}
[[ $domain =~ ^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]([a-z0-9-]{0,61}[a-z0-9])?$ ]] || { echo "请输入不带协议和路径的域名" >&2; exit 1; }
url=https://$domain
command -v loginctl >/dev/null
command -v runuser >/dev/null
command -v ss >/dev/null
if [[ $(dpkg-query -W -f='${Status}' dbus-user-session 2>/dev/null || true) != 'install ok installed' ]]; then apt-get update && apt-get install -y dbus-user-session; fi
loginctl enable-linger "$account"
systemctl start "user@$uid.service"
runtime=/run/user/$uid
as_user() { runuser -u "$account" -- env -i HOME="$home" USER="$account" LOGNAME="$account" PATH="$home/.local/bin:/usr/local/bin:/usr/bin:/bin" XDG_RUNTIME_DIR="$runtime" DBUS_SESSION_BUS_ADDRESS="unix:path=$runtime/bus" MAGPIE_ADDR=127.0.0.1:8131 MAGPIE_WEB_URL="$url" MAGPIE_PUBLIC_URL="$url" MAGPIE_TRUST_PROXY=0 "$@"; }
as_user systemctl --user show-environment >/dev/null
pid=$(as_user systemctl --user show -p MainPID --value magpie.service 2>/dev/null || true)
for port in {8130..8139}; do
  l=$(ss -H -ltnp "sport = :$port")
  [[ -z $l ]] || { [[ $port == 8130 || $port == 8131 ]] && [[ $pid =~ ^[1-9][0-9]*$ ]] && ! grep -qvF "pid=$pid," <<< "$l" || { echo "端口 $port 已占用" >&2; exit 1; }; }
done
magpie=$(as_user sh -c 'command -v magpie' 2>/dev/null || true)
if [[ -z $magpie ]]; then
  as_user bash -o pipefail -c 'curl -fsSL https://usemagpie.ai/install.sh | sh -s -- --tui'
  magpie=$(as_user sh -c 'command -v magpie')
fi
[[ $magpie == /* ]] || { echo "找不到 magpie 命令" >&2; exit 1; }
install -d -m 755 "$project"
printf 'MAGPIE_RUN_USER=%s\nMAGPIE_ADDR=127.0.0.1:8131\nMAGPIE_WEB_URL=%s\nMAGPIE_PUBLIC_URL=%s\nMAGPIE_TRUST_PROXY=0\n' "$account" "$url" "$url" > "$config.tmp"
install -m 644 "$config.tmp" "$config"; rm "$config.tmp"
as_user sh -c 'umask 077; d="$HOME/.config/systemd/user/magpie.service.d"; mkdir -p "$d"; printf "[Service]\nEnvironmentFile=/opt/magpie/.env\n" > "$d/20-ops.conf"'
as_user systemctl --user daemon-reload
as_user "$magpie" daemon install --web --addr 127.0.0.1:8130 --no-tls
as_user "$magpie" lan on
as_user "$magpie" healthcheck --addr 127.0.0.1:8131
pid=$(as_user systemctl --user show -p MainPID --value magpie.service)
for port in 8130 8131; do
  l=$(ss -H -ltnp "sport = :$port")
  [[ -n $l && ! $(grep -vF "pid=$pid," <<< "$l") && $(awk '{print $4}' <<< "$l" | sort -u) == 127.0.0.1:$port ]] || { echo "端口 $port 监听检查失败；未改 Caddy" >&2; exit 1; }
done
code=$(curl -sS --max-time 5 -o /dev/null -w '%{http_code}' http://127.0.0.1:8130/v1/models)
[[ $code == 401 || $code == 403 ]] || { echo "未认证 API 响应异常：HTTP $code；未改 Caddy" >&2; exit 1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
[[ ! -L $site ]] || { echo "Caddy 站点是符号链接" >&2; exit 1; }
[[ ! -e $site || -f $site ]] || { echo "Caddy 站点不是普通文件" >&2; exit 1; }
[[ ! -e $site ]] || cp -p "$site" "$tmp/old"
printf '%s {\n\tencode zstd gzip\n\treverse_proxy 127.0.0.1:8130\n}\n' "$domain" > "$tmp/new"
install -m 644 "$tmp/new" "$site"
if ! caddy validate --config "$main" || ! systemctl reload caddy; then
  [[ ! -e $tmp/old ]] || cp -p "$tmp/old" "$site"
  [[ -e $tmp/old ]] || rm -f "$site"
  systemctl reload caddy || true
  echo "Caddy 更新失败，已恢复旧站点配置" >&2; exit 1
fi
echo "DNS A 记录需指向本机公网 IPv4，防火墙放行 TCP 80/443。"
echo "以下是私密管理链接，不要分享："
as_user "$magpie" daemon web
