# 本机端口登记表

本表公开，只登记本机端口。域名、IP、数据目录和备份位置另记在各项目的 `DEPLOY.md` 中。

## 端口登记

按[部署规范第 3 节](DEPLOY-STANDARD.md#3-端口)，每个新项目分配 10 个连续端口，只绑定 `127.0.0.1`。端口号在所有项目间保持唯一，便于日后把项目迁到同一台服务器。

| 端口 | 项目 | 用途 |
| --- | --- | --- |
| 8000 | hostloc-archive | 应用（老项目，沿用） |
| 8100-8109 | bit | 8100 是 Vaultwarden 后端，其余预留 |
| 8110-8119 | sublinkpro | 8110 是 SublinkPro 管理面板、API 和订阅服务，8111-8119 预留 |
| 8120-8129 | Keepraw-Credit-Card | 8120 后端，8121 可选 MCP，8122-8129 预留 |
| 8130-8139 | magpie | 8130 Web/API，8131 Gateway，8132-8139 预留 |
| 8140-8149 | keepraw-download | 8140 是 AriaNg，8141 是 Aria2 RPC，其余预留 |
| 8150-8159 | bililive-deploy | 8150 是 biliLive-tools 后端，其余预留 |
| 8160-8169 | nezha-deploy | 8160 是哪吒 Dashboard、Web/API、WebSocket、gRPC 和 MCP，其余预留 |
| 8170-8179 | oci-pilot | 8170 面板，其余预留 |
| 14326 | magpie | magpie-bun 曾使用的回环端口，用途及是否固定待确认，不作为新分配 |
| 18443 | keepraw-gateway | 管理界面、API 和 MCP（老项目，沿用） |
| 18789 | OpenClaw | Gateway 和 WebUI（现有部署，沿用） |
| 18790 | OpenClaw | 小组件和 MCP 应用的沙箱（按需启用） |
| 18791 | OpenClaw | 浏览器控制服务（按需启用） |
| 18799 | OpenClaw | 浏览器扩展中继候选端口，见 OpenClaw 2026.12.10 的 `dist/extensions/browser/relay-daemon-entry.js`（DEFAULT_RELAY_PORT） |
| 18800-18880 | OpenClaw | 浏览器调试（CDP）候选端口，实际分配待确认 |
| 18881-18900 | keepraw-gateway | HTTPS 代理出口（老项目，沿用，可按 `.env` 对公网开放） |
| 18981-19000 | keepraw-gateway | HTTP 代理出口（可按 `.env` 对公网开放） |
| 19081-19100 | keepraw-gateway | SOCKS5 代理出口（可按 `.env` 对公网开放） |

## OpenClaw 浏览器端口

OpenClaw 默认从 `18800-18899` 分配浏览器调试端口，其中 `18881-18899` 与 keepraw-gateway 的 HTTPS 代理出口重叠。

同机部署时，在各浏览器配置中将 `cdpPort` 指定为 `18800-18880` 范围内未占用的端口。

参见 [OpenClaw 浏览器端口说明](https://docs.openclaw.ai/tools/browser/configuration#ports-and-reachability)。
