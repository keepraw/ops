# 部署

本项目遵循 [keepraw/ops 部署规范](https://github.com/keepraw/ops/blob/main/DEPLOY-STANDARD.md)。

## 基本信息

| 项目 | 配置 |
| --- | --- |
| 域名 | `<域名>` |
| 服务器 | 域名指向的主机 |
| 目录 | `/opt/<项目名>` |
| 安装与维护 | root 负责系统操作，列出普通账号可执行的命令 |
| 运行方式 | 填写 Compose 服务、systemd 系统单元或用户单元的名称，以及实际运行账号或容器 UID/GID 的确定方式 |
| 本机端口 | `127.0.0.1:<本机端口>（无监听则写“无”）` |
| 公网端口 | 除 80 和 443 外无其他端口 |
| 数据 | 列出数据目录、卷或用户工作区，注明属主、需要读写的账号和共享范围 |
| 密钥 | `.env` 中的 `XXX`、`YYY`（只列变量名，不写值） |
| 外部授权 | 使用 rclone 等工具时，注明运行账号、配置来源、远端和重新授权方法，不填凭据。没有时写“无” |
| 依赖的外部服务 | 无 |

## 首次部署

<!-- 以下示例为 Compose 项目。每组命令写明账号和工作目录。原生项目将部署、升级、恢复和下线命令换成实际步骤。用户服务注明如何选择账号、启用自启及核对 linger。 -->
<!-- 如果安装脚本负责生成站点配置，将下方 install 命令替换为实际的生成步骤。 -->

先按 [ops](https://github.com/keepraw/ops#初始化服务器) 准备宿主环境，已就绪时跳过。首次部署由 root 在管理员控制的目录执行。目标目录应为空或不存在。

```bash
git clone https://github.com/<所有者>/<项目名> /opt/<项目名> &&
  cd /opt/<项目名> &&
  install -m 600 .env.example .env
```

按说明填写 `.env`。由 root 在项目目录执行以下命令。容器内的运行身份由镜像或 Compose 的 `user` 设置决定。

```bash
docker compose config --quiet &&
  docker compose up -d --build &&
  install -m 644 deploy/site.caddy /etc/caddy/sites/<项目名>.caddy &&
  caddy validate --config /etc/caddy/Caddyfile &&
  systemctl reload caddy
```

部署后用 `curl -fsS https://<域名>/health` 检查服务状态。核对实际运行账号，以服务身份验证数据读写和外部授权。写明安装中断后如何在原目录继续。

## 升级

记录原提交或镜像摘要并备份，保留原账号、数据和授权。以下示例由 root 执行。如需切换账号，另写停机迁移、验收和回退步骤。

```bash
cd /opt/<项目名> &&
  git pull --ff-only &&
  docker compose up -d --build
```

## 备份

记录与数据匹配的版本。写明备份内容、执行账号、凭据来源、命令、存放位置、执行周期和验证方法。敏感备份单独授权。没有数据时写“无需备份”。

## 恢复

1. 由 root 在新服务器上运行 keepraw/ops 的 [`host/bootstrap.sh`](https://github.com/keepraw/ops/blob/main/host/bootstrap.sh)，核对运行账号。
2. 克隆项目仓库，检出备份对应的提交或使用记录的镜像摘要。
3. 执行 `...` 恢复 `.env`、数据和外部授权，核对属主和权限。
4. 在项目目录执行 `docker compose up -d` 启动服务，按首次部署步骤验收运行身份和数据读写。
5. 复制或重新生成站点配置，验证后重新加载 Caddy。
6. 将域名的 DNS 记录指向新服务器，验证访问。

## 下线

由 root 执行。保留数据，不删除其他服务仍在使用的账号、授权和目录。

```bash
cd /opt/<项目名> &&
  docker compose down &&
  rm /etc/caddy/sites/<项目名>.caddy &&
  caddy validate --config /etc/caddy/Caddyfile &&
  systemctl reload caddy
```

删除对应的 DNS 记录，更新 keepraw/ops 的 [`registry.md`](https://github.com/keepraw/ops/blob/main/registry.md#端口登记)。
