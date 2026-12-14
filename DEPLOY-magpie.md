# Magpie 部署

Magpie 使用原生安装和 systemd 用户服务，由宿主机 Caddy 提供 HTTPS 入口，遵循 [ops 部署规范](DEPLOY-STANDARD.md)。

## 基本信息

| 项目 | 配置 |
| --- | --- |
| 目录 | `/opt/magpie` |
| 运行账户 | 安装时交互选择，可为 root 或任意 Linux 用户 |
| 域名 | 安装时输入，仅保存在服务器本地 `/opt/magpie/.env` |
| Web / API | `127.0.0.1:8130` |
| Gateway | `127.0.0.1:8131` |
| 预留 | `8132-8139` |
| 公网端口 | TCP 80、443，由宿主机 Caddy 监听 |
| 数据 | 所选用户的 Magpie 配置目录，通常为 `~/.config/magpie` |
| 服务 | 所选用户的 `magpie.service` |
| Caddy | `/etc/caddy/sites/magpie.caddy` |

## 首次部署

先执行 [host/bootstrap.sh](host/bootstrap.sh)，将域名 DNS A 记录指向 VPS 并放行 TCP 80、443。然后以 root 执行：

```bash
curl -fsSL https://raw.githubusercontent.com/keepraw/ops/main/host/install-magpie.sh -o install-magpie.sh
sudo bash install-magpie.sh
```

按提示选择运行账户并输入域名。账户不存在时脚本会询问是否创建。脚本安装 Magpie 官方 TUI 版本（已有安装则复用），启用用户 linger，配置端口，检查回环监听和未认证 API 响应，再生成并验证 Caddy 站点。使用末尾输出的私密 Web 登录链接；链接中的 Web Key 等同于管理凭据，不要分享。

脚本不把真实域名、服务器 IP、密钥或 `.env` 写入公开仓库。重复执行会复用现有账户和域名；更换账户需先规划数据迁移。

## 升级

以运行账户登录，使用 Magpie 自带更新机制：

```bash
magpie update
magpie daemon status
```

## 备份

使用 Magpie 自带的加密备份：

```bash
magpie backup
```

按提示设置并保管备份口令，将备份复制到独立安全存储。也可使用 Magpie Sync and backup。不要将明文配置、密钥或备份口令提交到 ops。

## 恢复

1. 在新服务器运行 [host/bootstrap.sh](host/bootstrap.sh)。
2. 运行 [host/install-magpie.sh](host/install-magpie.sh)，选择运行账户并输入域名。
3. 以目标账户运行 `magpie restore <备份文件>`，输入备份口令。
4. 确认 Gateway 地址为 `127.0.0.1:8131`，Web 地址为 `127.0.0.1:8130`。
5. 重新运行安装脚本，验证 Caddy 站点并将 DNS 指向新服务器。
6. 使用脚本输出的私密 Web 登录链接访问。

## 下线

以运行账户执行 `magpie daemon uninstall`。以 root 删除 `/etc/caddy/sites/magpie.caddy` 并执行 `systemctl reload caddy`。备份后再删除所选用户的 Magpie 配置目录和 `/opt/magpie`，最后删除 DNS 记录。
