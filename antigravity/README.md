# Antigravity 配置与迁移文档

> 本目录统一存放 Antigravity IDE、`agy` CLI、本地模型网关与远程控制的记录文档。各工具通用原则与全局 SSOT 索引见 [../12-other-agent.md](../12-other-agent.md)；本机可复现资产（扩展清单、校验脚本、安装脚本）保留在工作区 `~/software/config-anti-gravity/`。

## 1 文档地图

| 文档 | 定位 | 权威范围 |
| --- | --- | --- |
| [migration.md](migration.md) | 配置迁移与审计记录 | 迁移总览与原则、插件/规则/hooks/IDE 设置/扩展/会话目录等迁移详情、已跳过项、跨工具差异、验证与回滚、变更审计日志、历史方案与决策 |
| [model-gateway.md](model-gateway.md) | 双模式模型配置方案 | 本地统一网关（DeepSeek / Gemini API）与 Google 账号模式的设计、切换脚本、组件与密钥、操作手册与回滚 |
| [remote-control.md](remote-control.md) | 远程控制方案与日常使用 | 日常常用命令与串行机制、本地网关模式下原生 Remote Control 的限制、`agy --hub` + Tailscale SSH + 手机浏览器方案、本机实施状态与整机重启重连步骤、跨进程缓存说明 |

## 2 分层结构

| 层次 | 内容 | 说明 |
| --- | --- | --- |
| 共享 SSOT 层 | `~/.agents/AGENTS.md`、`~/.agents/scripts/` | 跨工具共用的全局规则正文与 hooks 共享脚本 |
| 工具适配层 | `~/.claude/CLAUDE.md`、`~/.claude/settings.json`、`~/.gemini/config/plugins/migrated-settings/`、`~/.config/Antigravity IDE/User/` | 各工具只保留薄入口、事件参数映射与自身 IDE 设置 |
| 运行与网关层 | `~/.local/bin/{antigravity-ide,agy,agy-hub,antigravity-mode,antigravity-router}`、`antigravity-router.service`、`~/.gemini/antigravity/` | IDE/CLI 启动包装、Hub 重启启动器、双模式切换、本地网关服务与统一会话目录 |
| 可复现资产层 | `~/software/config-anti-gravity/{extensions.json,tools/}`、`~/build-my-ubuntu/dotfiles/`、`automation/sync-dotfiles.py` | 扩展清单、校验/安装脚本与 dotfiles 双向同步 |
| 记录文档层 | 本目录、[../12-other-agent.md](../12-other-agent.md) | 原则、迁移审计、设计方案与操作记录；不复制配置正文 |

## 3 常用核对入口

1. 查看模型模式与本地网关状态：`antigravity-mode status`。
2. 校验 VS Code 与 Antigravity 共享设置差异：`python3 ~/software/config-anti-gravity/tools/check-ide-settings.py --show`。
3. 检查扩展清单与已安装状态：`python3 ~/software/config-anti-gravity/tools/install-extensions.py --dry-run`。
4. 校验 dotfiles 双向一致性：`python3 ~/build-my-ubuntu/automation/sync-dotfiles.py --apply --dry-run`。
5. 查看统一会话列表：`~/.local/bin/agy conversations list`。

## 4 维护约定

1. 配置正文、脚本与清单以实际文件为准；本目录只记录迁移过程、设计说明、验证与回滚依据。
2. 新增或调整 Antigravity 文档时，同步更新本文件第 1 节文档地图与 [../12-other-agent.md](../12-other-agent.md)、[../README.md](../README.md) 的索引。
3. 路径、组件或同步方式变更时，同步检查 [migration.md](migration.md)、[model-gateway.md](model-gateway.md)、[remote-control.md](remote-control.md) 以及 [../dotfiles/MAPPING.md](../dotfiles/MAPPING.md) 中的引用。
4. 本仓库为公开仓库：禁止写入 API Key、本地网关 Token、Hub `#t=` token、Tailscale IP 等敏感或个人网络信息；示例统一使用占位符。
