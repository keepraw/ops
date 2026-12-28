# ops

各项目共用的 [VPS 部署规范](DEPLOY-STANDARD.md)、[端口登记表](registry.md)和[工程规则](AGENTS-common.md)。

## 初始化服务器

宿主环境已就绪时跳过初始化，直接按项目文档部署。

在新的 Debian 或 Ubuntu VPS 上，登录 root 并在自己的家目录运行 [`host/bootstrap.sh`](host/bootstrap.sh)，安装 Docker 和宿主机 Caddy。普通账号没有 sudo 权限时，可用 `su -` 切换到 root 或使用服务商控制台。

```bash
curl -fsSL https://raw.githubusercontent.com/keepraw/ops/main/host/bootstrap.sh -o bootstrap.sh &&
  bash bootstrap.sh
```

只部署原生服务时用 `bash bootstrap.sh --caddy-only`，跳过 Docker 安装、检查与启用。两种方式都准备 Git、Python 3 和 iproute2。已有 Docker 缺少 Compose 插件时，默认模式停止并提示管理员补齐。

重复初始化只补装缺少的软件包。每次都用 Caddy 服务账号检查站点目录和配置，仅在替换主配置时重载 Caddy。项目修改站点后仍需单独验证和重载。

已有目录权限不足时，按提示处理后再运行。替换默认主配置后，如果 Caddy 启动或重载失败，脚本会恢复原主配置。

## 部署新项目

先确定[谁运行服务、谁能读写数据](DEPLOY-STANDARD.md#账号与文件权限)。root 管理系统，日常任务默认使用普通账号。个人上传可以复用该账号的 [rclone 授权](DEPLOY-STANDARD.md#rclone-与外部凭据)，敏感备份使用独立凭据。

常驻项目有本机监听时，在[端口登记表](registry.md#端口登记)中找到下一段空闲端口，填上项目名和用途。再从 [`templates/`](templates/) 复制适用的文件到项目仓库。

| 模板 | 用法 |
| --- | --- |
| [`AGENTS.md`](templates/AGENTS.md) | 在顶部注释处插入 [`AGENTS-common.md`](AGENTS-common.md) 全文，保留首尾标记，再填写“本项目”部分。 |
| [`DEPLOY.md`](templates/DEPLOY.md) | 填写部署信息和实际使用的命令。 |
| [`compose.yaml`](templates/compose.yaml) | 在项目的 `.env.example` 中列出 `COMPOSE_PROJECT_NAME`，部署时填入本机唯一的项目名，将示例端口换成登记端口。使用预构建镜像时，把 `build` 换成固定版本或摘要的 `image`。 |
| [`site.caddy`](templates/site.caddy) | 复制到 `deploy/site.caddy`，填写域名和端口。由安装脚本生成站点配置的项目不复制此文件。 |

最后按项目 `DEPLOY.md` 中的“首次部署”步骤上线。

## 变更部署

升级沿用原运行账号和配置。已有 Magpie、OpenClaw 等[用户服务](DEPLOY-STANDARD.md#8-不使用-docker-的项目)无需重装。更换账号、端口、域名或下线时，同步更新项目的 `DEPLOY.md`。端口分配有变动时，一并更新 [`registry.md`](registry.md)。

## 核对服务器配置

将只读脚本 [`host/audit.sh`](host/audit.sh) 下载到服务器，在 root 终端执行 `bash audit.sh`。对照各项目的 `DEPLOY.md` 和端口登记表，核对容器、监听端口和 Caddy 站点。用户服务另在运行账号下用 `systemctl --user` 检查。

脚本只查询已运行的本机系统 Docker。未安装或已停止时会提示并跳过。检查失败时继续列出其他结果，最后返回退出码 `1`。退出码 `0` 表示已执行的查询成功，仍需人工核对结果。

## 同步工程规则

通用规则只在 [`AGENTS-common.md`](AGENTS-common.md) 中修改。同步时，用该文件全文替换各项目 `AGENTS.md` 中从 `ops:common:start` 到 `ops:common:end` 的整段内容，保留“本项目”部分。

如果项目和 ops 位于同一父目录，在项目根目录执行以下命令。没有差异输出表示通用规则已同步。

```bash
sed -n '/^<!-- ops:common:start /,/^<!-- ops:common:end -->/p' AGENTS.md | diff -u ../ops/AGENTS-common.md -
```

## 本地检查

在装有 ShellCheck、Caddy、Python 3 和 Docker Compose 的 Debian 或 Ubuntu 上，用普通账号执行 `bash tests/check.sh`。测试在临时目录中解析配置，模拟安装、重载和审计，不需要启动 Docker 或 Caddy 服务。
