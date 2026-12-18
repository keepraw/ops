#!/usr/bin/env bash
# 只读检查：列出这台机器上实际在跑的东西，用来和各项目的 DEPLOY.md、registry.md 对照。
# 不修改任何东西。
set -uo pipefail

section() { printf '\n== %s ==\n' "$1"; }

section "机器"
hostname
# shellcheck source=/dev/null
. /etc/os-release && echo "$PRETTY_NAME"
ip -o -4 addr show scope global 2> /dev/null | awk '{print $2, $4}'

section "监听端口（非回环监听还需核对防火墙）"
ss -H -ltnup 2> /dev/null | awk '{
  addr = $5; proc = $7
  scope = (addr ~ /^127\.|^\[::1\]/) ? "local " : "非回环"
  print scope, $1, addr, proc
}' | sort -u

if command -v docker > /dev/null; then
  section "Compose 项目"
  docker compose ls -a 2> /dev/null
  section "容器"
  docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'
  section "Docker 网络（不含默认的三个）"
  docker network ls --format '{{.Name}}' | grep -vxE 'bridge|host|none'
  section "Docker 卷"
  docker volume ls --format '{{.Name}}'
else
  section "Docker"
  echo "未安装"
fi

section "反向代理"
for name in caddy nginx apache2 haproxy; do
  if systemctl is-active -q "$name" 2> /dev/null; then echo "$name：在运行（systemd）"; fi
done
if [ -f /etc/caddy/Caddyfile ]; then
  echo "--- /etc/caddy/Caddyfile"
  if [[ $(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' /etc/caddy/Caddyfile) == 'import sites/*.caddy' ]]; then
    echo '主配置仅导入项目站点'
  else
    echo '主配置需人工核对，省略内容'
  fi
  echo "--- 站点文件权限"
  find /etc/caddy/sites -maxdepth 1 -name '*.caddy' -printf '%m %u:%g %f\n' 2>/dev/null
fi

section "部署配置权限（仅元数据）"
find /opt -mindepth 2 -maxdepth 2 -name .env -printf '%m %u:%g %p\n' 2>/dev/null
if (( EUID != 0 )); then
  section "当前登录账号的用户服务"
  loginctl show-user "$(id -u)" -p Linger
  systemctl --user list-units --type=service --state=running --no-legend | awk '{print $1}'
fi

if [ -d /etc/nginx ]; then
  echo "--- Nginx 的 server_name"
  grep -rhE '^[[:space:]]*server_name' /etc/nginx 2> /dev/null | sort -u
fi

section "/opt 下的目录"
ls -1 /opt 2> /dev/null

section "正在运行的 systemd 服务（已去掉常见系统服务）和定时器"
systemctl list-units --type=service --state=running --no-legend 2> /dev/null \
  | awk '{print $1}' | grep -vE '^(systemd|dbus|cron|ssh|getty|user@|polkit|rsyslog|networkd|unattended|snapd|multipathd|ModemManager|udisks|chrony|irqbalance|serial-getty|containerd|docker|caddy|nginx)' || true
systemctl list-timers --all --no-legend 2> /dev/null | awk '{print $(NF-1), $NF}'
