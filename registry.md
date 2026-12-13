# 本机端口登记表

本表公开，只登记本机端口。域名、IP、数据目录和备份位置另记在各项目的 `DEPLOY.md` 中。

## 端口登记

按[部署规范第 3 节](DEPLOY-STANDARD.md#3-端口)，每个新项目分配 10 个连续端口，只绑定 `127.0.0.1`。端口号在所有项目间保持唯一，便于日后把项目迁到同一台服务器。

| 端口 | 项目 | 用途 |
| --- | --- | --- |
| 8000 | hostloc-archive | 应用（老项目，沿用） |
| 8100-8109 | bit | 8100 是 Vaultwarden 后端，其余预留 |
| 8110-8119 | loon-vps-cleaner | 8110 是 Registry，其余预留 |
| 8120-8129 | Keepraw-Credit-Card | 8120 后端，8121 可选 MCP，8122-8129 预留 |
| 8130-8139 | 空闲 | 供下一个新项目使用 |
| 18443 | keepraw-gateway | 管理界面、API 和 MCP（老项目，沿用） |
| 18789 | OpenClaw | Gateway 和 WebUI（现有部署，沿用） |
| 18881-18900 | keepraw-gateway | HTTPS 代理出口（老项目，沿用；可按 `.env` 对公网开放） |
| 18981-19000 | keepraw-gateway | HTTP 代理出口（可按 `.env` 对公网开放） |
| 19081-19100 | keepraw-gateway | SOCKS5 代理出口（可按 `.env` 对公网开放） |
