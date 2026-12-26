#!/usr/bin/env bash
# 只读检查：列出这台机器上实际在跑的东西，用来和各项目的 DEPLOY.md、registry.md 对照。
# 不修改任何东西。
set -uo pipefail

section() { printf '\n== %s ==\n' "$1"; }

status=0
failed() {
  echo "检查失败：$1" >&2
  status=1
}

section "机器"
hostname || failed "主机名"
# shellcheck source=/dev/null
if . /etc/os-release; then echo "${PRETTY_NAME:-未知}"; else failed "系统版本"; fi
ip -o -4 addr show scope global 2> /dev/null | awk '{print $2, $4}' || failed 'IPv4 地址'

section "监听端口（非回环监听还需核对防火墙）"
ss -H -ltnup 2> /dev/null | awk '{
  addr = $5; proc = $7
  scope = (addr ~ /^127\.|^\[::1\]/) ? "local " : "非回环"
  print scope, $1, addr, proc
}' | sort -u || failed '监听端口'

# 只查询本机已运行的引擎，避免访问仍在监听的 docker.socket 唤起已停止的服务。
section "Docker"
if ! command -v docker > /dev/null; then
  echo "未安装"
elif ! state=$(systemctl show docker.service -p ActiveState --value) || [[ -z $state ]]; then
  failed "无法确认 Docker 服务状态，跳过 Docker 查询"
elif [[ $state == inactive ]]; then
  echo "服务未运行，跳过 Docker 查询"
elif [[ $state != active ]]; then
  failed "Docker 服务状态为 $state，跳过 Docker 查询"
else
  client=(docker --host unix:///run/docker.sock)
  section "Compose 项目"
  "${client[@]}" compose ls -a || failed "Compose 项目"
  section "容器"
  "${client[@]}" ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' || failed "容器"
  section "Docker 网络（不含默认的三个）"
  "${client[@]}" network ls --format '{{.Name}}' | awk '!/^(bridge|host|none)$/' || failed "Docker 网络"
  section "Docker 卷"
  "${client[@]}" volume ls --format '{{.Name}}' || failed "Docker 卷"
fi

section "反向代理"
for name in caddy nginx apache2 haproxy; do
  if systemctl is-active -q "$name" 2> /dev/null; then
    echo "$name：在运行（systemd）"
  else
    case $? in
      3|4) ;; # 未运行或没有对应单元
      *) failed "$name 服务状态" ;;
    esac
  fi
done
if [ -f /etc/caddy/Caddyfile ]; then
  echo "--- /etc/caddy/Caddyfile"
  if ! main_config=$(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' /etc/caddy/Caddyfile); then
    failed "读取 Caddy 主配置"
  elif [[ $main_config == 'import sites/*.caddy' ]]; then
    echo '主配置仅导入项目站点'
  else
    echo '主配置需人工核对，省略内容'
  fi
  echo "--- 站点文件权限"
  find /etc/caddy/sites -maxdepth 1 -name '*.caddy' -printf '%m %u:%g %f\n' 2>/dev/null || failed "站点文件权限"
fi

section "部署配置权限（仅元数据）"
find /opt -mindepth 2 -maxdepth 2 -name .env -printf '%m %u:%g %p\n' 2>/dev/null || failed "部署配置权限"
if (( EUID != 0 )); then
  section "当前登录账号的用户服务"
  loginctl show-user "$(id -u)" -p Linger || failed "用户 linger"
  systemctl --user list-units --type=service --state=running --no-legend | awk '{print $1}' || failed '用户服务'
fi

if [ -d /etc/nginx ]; then
  echo "--- Nginx 的 server_name"
  { grep -rhE '^[[:space:]]*server_name' /etc/nginx 2> /dev/null || [[ $? == 1 ]]; } |
    sort -u || failed "Nginx 站点"
fi

section "/opt 下的目录"
ls -1 /opt 2> /dev/null || failed "/opt 目录"

section "正在运行的 systemd 服务（已去掉常见系统服务）和定时器"
systemctl list-units --type=service --state=running --no-legend 2> /dev/null \
  | awk '$1 !~ /^(systemd|dbus|cron|ssh|getty|user@|polkit|rsyslog|networkd|unattended|snapd|multipathd|ModemManager|udisks|chrony|irqbalance|serial-getty|containerd|docker|caddy|nginx)/ {print $1}' || failed '系统服务'
systemctl list-timers --all --no-legend 2> /dev/null | awk '{print $(NF-1), $NF}' || failed '系统定时器'
exit "$status"
