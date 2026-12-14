# ops

各项目共用的 [VPS 部署规范](DEPLOY-STANDARD.md)、[端口登记表](registry.md)和[工程规则](AGENTS-common.md)。

## 初始化服务器

在新的 Debian 或 Ubuntu VPS 上运行 [`host/bootstrap.sh`](host/bootstrap.sh)，安装 Docker 和宿主机 Caddy。

```bash
curl -fsSL https://raw.githubusercontent.com/keepraw/ops/main/host/bootstrap.sh -o bootstrap.sh
sudo bash bootstrap.sh
```

## 部署新项目

先在[端口登记表](registry.md#端口登记)中找到下一段空闲端口，填上项目名和用途。再从 [`templates/`](templates/) 复制适用的文件到项目仓库。

| 模板 | 用法 |
| --- | --- |
| [`AGENTS.md`](templates/AGENTS.md) | 在顶部注释处插入 [`AGENTS-common.md`](AGENTS-common.md) 全文，保留首尾标记，再填写“本项目”部分。 |
| [`DEPLOY.md`](templates/DEPLOY.md) | 填写部署信息和实际使用的命令。 |
| [`compose.yaml`](templates/compose.yaml) | 使用 Docker 的项目按登记的端口设置映射。 |
| [`site.caddy`](templates/site.caddy) | 复制到 `deploy/site.caddy`，填写域名和端口。由安装脚本生成站点配置的项目不复制此文件。 |

Magpie 的原生部署由 ops 脚本管理，见 [DEPLOY-magpie.md](DEPLOY-magpie.md)。

## 变更部署

更换端口、更改域名或下线时，同步更新项目的 `DEPLOY.md`。端口分配有变动时，一并更新 [`registry.md`](registry.md)。

## 核对服务器配置

将只读脚本 [`host/audit.sh`](host/audit.sh) 下载到服务器，执行 `sudo bash audit.sh`。对照各项目的 `DEPLOY.md` 和端口登记表，核对容器、监听端口和 Caddy 站点。

## 同步工程规则

通用规则只在 [`AGENTS-common.md`](AGENTS-common.md) 中修改。同步时，用该文件全文替换各项目 `AGENTS.md` 中从 `ops:common:start` 到 `ops:common:end` 的整段内容，保留“本项目”部分。
