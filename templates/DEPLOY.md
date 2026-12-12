# 部署

本项目遵循 [keepraw/ops 部署规范](https://github.com/keepraw/ops/blob/main/DEPLOY-STANDARD.md)。

## 基本信息

| 项目 | 配置 |
| --- | --- |
| 域名 | `example.keepraw.com` |
| 服务器 | 域名指向的主机 |
| 目录 | `/opt/<项目名>` |
| 本机端口 | `127.0.0.1:81xx` |
| 公网端口 | 除 80 和 443 外无其他端口 |
| 数据 | `/opt/<项目名>/data/` 或具名卷 `<项目名>_xxx` |
| 密钥 | `.env` 中的 `XXX`、`YYY`（只列变量名，不写值） |
| 依赖的外部服务 | 无 |

## 首次部署

<!-- 如果安装脚本负责生成站点配置，将下方 install 命令替换为实际的生成步骤。 -->

```bash
git clone https://github.com/<所有者>/<项目名> /opt/<项目名>
cd /opt/<项目名>
cp .env.example .env    # 按说明填写
docker compose up -d
install -m 644 deploy/site.caddy /etc/caddy/sites/<项目名>.caddy
caddy validate --config /etc/caddy/Caddyfile && systemctl reload caddy
```

部署后用 `curl -fsS https://<域名>/health` 检查服务状态。

## 升级

```bash
cd /opt/<项目名>
git pull
docker compose up -d --build
```

## 备份

写明备份内容、命令、存放位置、执行周期和验证方法。没有数据时写“无需备份”。

## 恢复

1. 在新服务器上运行 keepraw/ops 的 [`host/bootstrap.sh`](https://github.com/keepraw/ops/blob/main/host/bootstrap.sh)。
2. 按“首次部署”中的命令克隆项目仓库。
3. 执行 `...` 恢复 `.env` 和数据。
4. 执行 `docker compose up -d` 启动服务。
5. 复制或重新生成站点配置，重新加载 Caddy。
6. 将域名的 DNS 记录指向新服务器。

## 下线

```bash
cd /opt/<项目名>
docker compose down
rm /etc/caddy/sites/<项目名>.caddy && systemctl reload caddy
```

删除对应的 DNS 记录，更新 keepraw/ops 的 [`registry.md`](https://github.com/keepraw/ops/blob/main/registry.md#端口登记)。
