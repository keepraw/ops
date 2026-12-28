#!/usr/bin/env bash
# 用临时目录和命令替身测试宿主脚本。Caddy 验证和 Compose 解析使用真实程序。
set -euo pipefail
cd "$(dirname "$0")/.."
if (( EUID == 0 )); then echo "请用普通账号运行测试。" >&2; exit 1; fi
for file in host/*.sh; do bash -n "$file"; done
shellcheck host/*.sh
command -v caddy >/dev/null
docker compose version
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp LOG=$tmp/log
unset COMPOSE_PROJECT_NAME
mkdir "$tmp"/{bin,system,opt,caddy}
cp templates/compose.yaml "$tmp/"
touch "$tmp/.env"
if docker compose -f "$tmp/compose.yaml" config -q 2>"$tmp/error"; then exit 1; fi
grep -q COMPOSE_PROJECT_NAME "$tmp/error"
echo COMPOSE_PROJECT_NAME=ops-test > "$tmp/.env"
sed -i 's/8100/8180/' "$tmp/compose.yaml"
docker compose -f "$tmp/compose.yaml" config --format json > "$tmp/config.json"
python3 - "$tmp/config.json" <<'PYTHON'
import json, sys
with open(sys.argv[1]) as src:
    config = json.load(src)
assert config["name"] == "ops-test"
port = config["services"]["app"]["ports"][0]
assert port["host_ip"] == "127.0.0.1" and str(port["published"]) == "8180"
PYTHON

sed -e "s|/etc/caddy|$tmp/caddy|g" -e "s|/run/systemd/system|$tmp/system|g" \
  host/bootstrap.sh > "$tmp/bootstrap.sh"
sed -e "s|/etc/caddy|$tmp/caddy|g" -e "s|/opt|$tmp/opt|g" -e "s|/etc/nginx|$tmp/nginx|g" \
  host/audit.sh > "$tmp/audit.sh"
cat > "$tmp/bin/stub" <<'STUB'
#!/usr/bin/env bash
echo "${0##*/} $*" >> "$LOG"
case ${0##*/} in
  id) echo 0 ;;
  dpkg-query)
    [[ ${!#} != "${MISSING_PACKAGE:-}" ]] || exit 1
    printf installed ;;
  apt-get|ip|loginctl|hostname|git|curl) ;;
  ss) [[ ${FAIL_SS:-} != yes ]] ;;
  docker)
    if [[ $* == 'compose version' && ${NO_PLUGIN:-} == yes ]]; then exit 1; fi
    [[ $* != *'compose ls'* || ${FAIL_COMPOSE:-} != yes ]] ;;
  runuser)
    [[ $1 == -u && $2 == test-user && $3 == -- ]] || exit 1
    shift 3
    exec "$@" ;;
  systemctl)
    case "$*" in
      'show caddy.service '*) echo test-user ;;
      'show docker.service '*) echo "${STATE:-active}" ;;
      'enable -q --now caddy') [[ ${FAIL_START:-} != yes ]] ;;
      'reload caddy') [[ ${FAIL_RELOAD:-} != yes ]] ;;
    esac ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$tmp/bin/stub"
for cmd in id dpkg-query apt-get ip loginctl hostname ss docker runuser systemctl curl git; do
  ln -s stub "$tmp/bin/$cmd"
done
export PATH=$tmp/bin:$PATH
expect_failure() {
  if "$@" > "$tmp/out" 2>&1; then
    echo "预期失败但命令成功：$*" >&2
    exit 1
  fi
}
main=$tmp/caddy/Caddyfile
sites=$tmp/caddy/sites
printf ':80 {\n root * /usr/share/caddy\n file_server\n}\n' > "$tmp/default"
cp "$tmp/default" "$main"
(umask 077; MISSING_PACKAGE=git bash "$tmp/bootstrap.sh" --caddy-only)
grep -Fxq 'apt-get update -qq' "$LOG"
grep -Fxq 'apt-get install -y -qq --no-remove --no-upgrade git' "$LOG"
grep -Fxq 'systemctl reload caddy' "$LOG"
[[ $(stat -c %a "$sites") == 755 ]]
grep -Fx 'import sites/*.caddy' "$main"
if grep -q docker "$LOG"; then exit 1; fi
cp templates/site.caddy "$sites/test.caddy"
: > "$LOG"
bash "$tmp/bootstrap.sh"
grep -q '^docker compose version$' "$LOG"
grep -q '^systemctl enable -q --now docker$' "$LOG"
grep -q '^runuser -u test-user -- caddy validate ' "$LOG"
if grep -Eq '^apt-get |^systemctl reload caddy$' "$LOG"; then exit 1; fi

: > "$LOG"
NO_PLUGIN=yes expect_failure bash "$tmp/bootstrap.sh"
grep -q 'Compose v2' "$tmp/out"
if grep -Eq '^apt-get |^systemctl enable ' "$LOG"; then exit 1; fi

# 在临时项目里执行升级示例，确认 Caddy 转发到 Compose 更新后的端口。
mkdir -p "$tmp/app/deploy"
sed 's/8100/8180/' templates/site.caddy > "$tmp/app/deploy/site.caddy"
awk '/^## 升级$/ {upgrade=1} /^## 备份$/ {exit}
     /^```/ && upgrade {code=!code; next} code' templates/DEPLOY.md |
  sed -e "s|/opt/<项目名>|$tmp/app|g; s|/etc/caddy|$tmp/caddy|g" \
      -e 's|<项目名>|test|g; s|<域名>|example.test|g; s|-u caddy |-u test-user |g' > "$tmp/upgrade.sh"
bash "$tmp/upgrade.sh"
caddy adapt --config "$main" | grep -q '127.0.0.1:8180'
grep -q '^curl .*https://example.test/health' "$LOG"

chmod 000 "$sites"
expect_failure bash "$tmp/bootstrap.sh" --caddy-only
grep -q '列出并进入' "$tmp/out"
chmod 755 "$sites"
cp "$tmp/default" "$main"
echo 'invalid {' > "$sites/bad.caddy"
expect_failure bash "$tmp/bootstrap.sh" --caddy-only
cmp "$main" "$tmp/default"
rm "$sites/bad.caddy"
FAIL_START=yes expect_failure bash "$tmp/bootstrap.sh" --caddy-only
cmp "$main" "$tmp/default"
FAIL_RELOAD=yes expect_failure bash "$tmp/bootstrap.sh" --caddy-only
grep -q '已恢复' "$tmp/out"
cmp "$main" "$tmp/default"
if compgen -G "$tmp/caddy/.Caddyfile.*" >/dev/null; then exit 1; fi
echo 'http://custom.test' > "$main"
expect_failure bash "$tmp/bootstrap.sh" --caddy-only
grep -Fx 'http://custom.test' "$main"

: > "$LOG"
STATE=inactive bash "$tmp/audit.sh" > "$tmp/out"
grep -q '服务未运行' "$tmp/out"
if grep -q '^docker ' "$LOG"; then exit 1; fi
STATE=failed expect_failure bash "$tmp/audit.sh"
if grep -q '^docker ' "$LOG"; then exit 1; fi
bash "$tmp/audit.sh" > "$tmp/out"
grep -q '^docker --host unix:///run/docker.sock compose ls' "$LOG"
FAIL_COMPOSE=yes FAIL_SS=yes expect_failure bash "$tmp/audit.sh"
grep -q '检查失败：监听端口' "$tmp/out"
grep -q '检查失败：Compose 项目' "$tmp/out"
grep -q '定时器' "$tmp/out"
echo '检查通过'
