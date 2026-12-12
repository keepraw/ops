# 部署规范

本规范适用于 Debian 和 Ubuntu VPS 上的所有项目。新项目按此规范部署，现有项目在下次调整部署时迁移。

## 1. 宿主机 Caddy

80 和 443 端口仅供宿主机 Caddy 监听。证书由 Caddy 自动申请和续期。

[`host/bootstrap.sh`](host/bootstrap.sh) 通过 apt 安装 Caddy，systemd 负责管理服务。

`/etc/caddy/Caddyfile` 只保留 `import sites/*.caddy` 一行，各项目不得修改。

## 2. 站点配置

项目不得在 Compose 中另设 Caddy、Nginx、Traefik 或 HAProxy 等容器充当 HTTP 入口。

如果项目本身提供代理服务（如 multi-vpn-gateway 的代理出口），可以保留对应容器。管理界面仍由宿主机 Caddy 转发。

项目不生成证书，不自建 CA，容器之间不使用 HTTPS。本机回环连接只用明文 HTTP。

`/etc/caddy/sites/<项目名>.caddy` 只包含本项目域名的站点块，请求转发到 `127.0.0.1:<端口>`。每个项目只选一种配置来源。

| 配置来源 | 部署方式 |
| --- | --- |
| 项目仓库 | 将 `deploy/site.caddy` 复制为 `/etc/caddy/sites/<项目名>.caddy`。 |
| 安装脚本 | 若安装时才确定域名，脚本从 `.env` 读取域名，直接生成站点文件。仓库中不放模板。 |

服务器上只保留 `/etc/caddy/sites/<项目名>.caddy`。项目目录和备份中不留副本，恢复时重新复制或生成。

更新站点文件后，先执行 `caddy validate --config /etc/caddy/Caddyfile`，验证通过后执行 `systemctl reload caddy`。

## 3. 端口

每个新项目使用 [`registry.md`](registry.md#端口登记) 中的下一段空闲端口（连续 10 个），分配后立即登记。没有写入权限时，在任务报告中注明端口范围，由仓库所有者登记。

不得自行指定其他端口。端口被占用时，安装脚本不得自动切换端口。

- 容器端口只绑定 `127.0.0.1`，例如 `"127.0.0.1:8100:8000"`。禁止简写为 `"8100:8000"`，否则默认监听所有网络接口。
- 项目内部的数据库、缓存等服务只通过本项目的 Compose 网络访问，不映射端口。
- 确需对公网开放的非 HTTP 端口，必须列在项目 `DEPLOY.md` 的“公网端口”一栏。

## 4. 目录和命名

- 项目目录为 `/opt/<项目名>`。
- Compose 文件命名为 `compose.yaml`，首行写 `name: <项目名>`。
- 不设置 `container_name`，沿用 Compose 默认的容器名 `<项目名>-<服务名>-1`。
- 镜像必须指定版本号，不使用 `latest`。

各项目只使用 Compose 自动创建的默认网络，不自定义网络名，不使用 `external` 网络，也不跨项目共用网络。需要在运行时自行创建容器的项目可以例外，网络名必须以 `<项目名>_` 开头。

## 5. 配置、数据和日志

- 配置只从 `/opt/<项目名>/.env` 读取。将所有配置项及说明写入仓库的 `.env.example`，不提交 `.env`。
- 持久化数据只能存放在 `/opt/<项目名>/data/` 或 Compose 具名卷中。在项目的 `DEPLOY.md` 中列出使用的数据目录和卷。
- 日志只写入标准输出，通过 `docker compose logs` 查看。在 Compose 中为每个服务设置日志上限 `max-size: 10m` 和 `max-file: "3"`。
- 长期运行的服务设置 `restart: unless-stopped`。

## 6. 部署文档

每个项目都必须按 [`templates/DEPLOY.md`](templates/DEPLOY.md) 编写 `DEPLOY.md`。章节名称和顺序固定为基本信息、首次部署、升级、备份、恢复、下线。

“恢复”一节只写以下六步。

1. 在新服务器上运行 `host/bootstrap.sh`。
2. 将项目仓库克隆到 `/opt/<项目名>`。
3. 恢复 `.env` 和数据。
4. 执行 `docker compose up -d` 启动服务。
5. 复制或重新生成站点配置，重新加载 Caddy。
6. 将域名的 DNS 记录指向新服务器。

## 7. 备份

在 `DEPLOY.md` 中列出备份内容（如 `.env`、数据目录、数据库导出文件），说明如何备份、存放在哪里、如何验证备份可用。没有数据的项目写“无需备份”。

## 8. 不使用 Docker 的项目

单文件 PHP 应用、静态网站等项目可以不用 Docker，其他部署要求仍然适用。

项目部署在 `/opt/<项目名>`，只在 `127.0.0.1` 上监听已登记的端口。由宿主机 Caddy 转发请求，用一个与项目同名的 systemd 服务管理进程。

## 9. 部署变更

调整部署时同步更新项目的 `DEPLOY.md`。端口变更时，一并更新 [`registry.md`](registry.md)。

项目之间发生部署冲突时，按本规范检查相关项目，修正不符合要求的配置。不得另设机制来规避冲突。
