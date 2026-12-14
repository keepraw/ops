# Magpie 部署

本部署遵循 [keepraw/ops 部署规范](DEPLOY-STANDARD.md)。Magpie 使用原生安装和 systemd 用户服务，由宿主机 Caddy 提供 HTTPS 入口。

## 基本信息

| 项目 | 配置 |
| --- | --- |
| 项目名 | `magpie` |
| 目录 | `/opt/magpie` |
| 运行账户 | 安装时交互选择，可为 root 或任意现有 Linux 用户 |
| 域名 | 安装时交互输入，保存在服务器本地 `/opt/magpie/.env` |
| Web / API 入口 | `127.0.0.1:8130` |
| Gateway | `127.0.0.1:8131` |
| 预留端口 | `8132-8139` |
| 公网端口 | TCP 80、443，由宿主机 Caddy 监听 |
| 配置 | `/opt/magpie/.env` |
| 数据 | 所选用户的 Magpie 配置目录，通常为 `~/.config/magpie` |
| 服务 | 所选用户的 `magpie.service` |
| Caddy 站点 | `/etc/caddy/sites/magpie.caddy` |

## 首次部署

1. 初始化服务器，确保已执行 [host/bootstrap.sh](host/bootstrap.sh)。
2. 将 DNS A 记录指向服务器公网 IPv4，放行 TCP 80、443。
3. 下载并以 root 执行安装脚本：

```bash
curl -fsSL https://raw.githubusercontent.com/keepraw/ops/main/host/install-magpie.sh -o install-magpie.sh
sudo bash install-magpie.sh
```

4. 按提示输入运行账户和域名。账户不存在时，脚本会询问是否创建。
5. 脚本安装 Magpie 官方 TUI 版本（已有安装则复用），启用该用户的 linger，配置 Web/Gateway 端口，检查本机监听和未认证 API 响应，最后生成并验证 Caddy 站点。
6. 使用脚本末尾输出的私密 Web 登录链接进入管理界面。链接中的 Web Key 等同于管理凭据，不要分享。

脚本不会把域名、服务器 IP、密钥或 `.env` 写入公开仓库。重复执行时会读取现有运行账户和域名；更换运行账户需先单独规划数据迁移。

## 升级

以运行账户登录，使用 Magpie 自带更新机制：

```bash
magpie update
magpie daemon status
```

Magpie 的 systemd 用户服务由 Magpie 自己安装和维护；ops 的 drop-in 单独保留，用于读取服务器本地环境配置。

## 备份

使用 Magpie 自带的加密备份：

```bash
magpie backup
```

按提示设置并保管备份口令。备份文件应复制到独立的安全存储位置。也可以使用 Magpie 自带的 Sync and backup 功能。不要将明文配置、密钥或备份口令提交到 ops。

## 恢复

1. 在新服务器上运行 keepraw/ops 的 [host/bootstrap.sh](host/bootstrap.sh)。
2. 下载并运行 [host/install-magpie.sh](host/install-magpie.sh)，选择目标运行账户并输入域名。
3. 以目标账户运行 `magpie restore <备份文件>`，输入备份口令。
4. 确认 Gateway 地址为 `127.0.0.1:8131)，然后以目标账户执行 `magpie daemon install --web --addr 127.0.0.1:8130 --no-tls`。
5. 重新运行安装脚本以生成 Caddy 站点并验证；DNS 指向新服务器。
6. 通过脚本输出的私密 Web 登录链接访问。

## 下线

以运行账户执行：

```bash
magpie daemon uninstall
```

然后以 root 执行：

```bash
rm -f /etc/caddy/sites/magpie.caddy
systemctl reload caddy
rm -rf /opt/magpie
```

如需保留数据，先备份运行账户的 Magpie 配置目录，再删除。最后删除对应 DNS 记录。端口分配变更时同步更新 keepraw/ops 的 [registry.md](registry.md)。
