# Antigravity 双模式模型配置方案

> 本文档记录 Antigravity IDE 与 `agy` CLI 的双模式模型接入方案（本地统一网关 / Google 账号模式）。文档总览见 [README.md](README.md)，安装迁移、共享组件与公共验证见 [migration.md](migration.md)，远程控制见 [remote-control.md](remote-control.md)。

## 1 目标

让 Antigravity IDE 与 `agy` CLI 支持两种使用方式：

1. **模式 A（按量付费）**：通过本地统一网关接入 DeepSeek API，在模型选择器中保留两个 DeepSeek 槽位：日常主力 `deepseek-flash` 与旗舰槽位 `deepseek-pro`。当前两者 `upstreamModel` 均为 `deepseek-flash`；后续 DeepSeek 新 Pro 模型发布后，只需修改 `/home/archer/.config/antigravity-router/config.json` 中 `deepseek-pro` 项的 `upstreamModel` 即可形成「日常主力 + 旗舰」双档。
2. **模式 B（套餐）**：通过脚本移除网关配置，回到 Google 账号登录并使用内置 Google 套餐模型（如 Google AI Pro 订阅）；此模式不依赖 Gemini Developer API Key。

两种模式共用 `~/.gemini/config/config.json`，由切换脚本管理其中的 `gateway` 与 `models` 两个顶层键；其他顶层键原样保留。

## 2 当前状态

- Antigravity IDE：`/home/archer/.local/opt/antigravity-ide`，语言服务器 `2.43.0`。
- CLI：`/home/archer/.gemini/bin/agy`，版本 `1.6.4`。
- 共享配置：`/home/archer/.gemini/config/config.json`，当前为模式 A，指向本地统一网关 `http://127.0.0.1:18765`。
- 当前 `models.list`：`deepseek-flash`（默认，显示名 `DeepSeek V4.1 Flash`）、`deepseek-pro`（显示名 `DeepSeek V4.1 pro`），共 2 个模型；两者 `upstreamModel` 均为 `deepseek-flash`。
- 路由器配置 `/home/archer/.config/antigravity-router/config.json` 为模型目录 SSOT：`providers` 仅保留 `deepseek`，`models` 为上述 2 个槽位；原 Gemini API 模型与 `providers.gemini` 已移除。
- 启动包装：`/home/archer/.local/bin/antigravity-ide` 与 `/home/archer/.local/bin/agy` 在本地网关模式下注入本地网关 Token，并导出模型档位映射环境变量 `AGY_LLM_GATEWAY_TIER_FLASH_LITE`、`AGY_LLM_GATEWAY_TIER_FLASH`、`AGY_LLM_GATEWAY_TIER_PRO`：`flash_lite` 与 `flash` 映射 `deepseek-flash`，`pro` 映射 `deepseek-pro`。
- Key helper：`/home/archer/.claude/scripts/deepseek-key` 为当前唯一使用的上游 Key helper；`/home/archer/.claude/scripts/gemini-key` 保留在脚本目录中，但当前路由器未配置 Gemini provider，未使用。

## 3 双模式设计与组件

### 3.1 模式 A：本地统一网关

- 本地网关监听 `http://127.0.0.1:18765`，只接受带本地 Bearer Token 的请求。
- Antigravity 的 `gateway.wireProtocol` 固定为 `openai`；当前唯一上游为 DeepSeek：`https://api.deepseek.com/v1/chat/completions`。
- 路由器配置与 `antigravity-mode` 生成 `models.list` 时会为每个模型写入 `"modelType": "MODEL_TYPE_CHAT"`。缺失该字段时，Antigravity 的 AI 幽灵文本 / Supercomplete 请求会报 `unexpected model type: MODEL_TYPE_UNSPECIFIED`。
- 网关对非流式请求移除 `stream_options`，修复 Antigravity 辅助请求调用 DeepSeek 时的 HTTP 400 问题。
- 上游 Key 缺失时返回明确的 HTTP 503；Key 补齐后无需重启网关即可生效。
- 模型目录设计上以 `/home/archer/.config/antigravity-router/config.json` 为唯一来源（SSOT）；`antigravity-mode gateway` 根据它生成 Antigravity 的 `models.list`。
- **模型档位映射**：本地网关模式下，启动包装把 `AGY_LLM_GATEWAY_TIER_FLASH_LITE`、`AGY_LLM_GATEWAY_TIER_FLASH` 设为 `deepseek-flash`，把 `AGY_LLM_GATEWAY_TIER_PRO` 设为 `deepseek-pro`；Antigravity 的 `GetAvailableModels` 会据此返回 `tieredModelIds`。`/swarm` 默认让 worker 继承协调者模型，但子代理、`run_workflow` 或显式指定档位时会按该映射解析到对应槽位。
- `agy models` 还会显示二进制内置的 `gemini-pro-orchestrator`（Orchestrator），该项不属于本地路由器配置。

### 3.2 模式 B：Google 账号模式

- `antigravity-mode google` 删除 `config.json` 顶层的 `gateway` 与 `models` 键，停止本地网关服务。
- Antigravity 随后使用 Google 账号登录与内置 Google 套餐模型；OAuth 凭据由 Antigravity 自行保存在系统密钥环中。
- **订阅与 API Key 边界**：Google AI Pro（`19.9` 美元档）是消费级订阅，只覆盖 Gemini App / Google One / 账号登录后的第一方产品额度，**不包含 Gemini Developer API Key 或 API 按量额度**；Gemini API Key 需在 Google AI Studio 单独创建并按 Developer API 计费，二者不能混用。
- **会话可见性**：切换模式只改 `~/.gemini/config/config.json` 的两个顶层键，不会删除统一会话目录 `~/.gemini/antigravity/` 下的数据；网关模式创建的会话在切换后仍可见。需要完全重启 IDE（以及重启 `agy-hub` 清缓存）刷新模型目录；旧会话继续聊天时需改用 Google 模式可用的内置模型。若 CLI 会话未出现在 IDE 会话列表，仍可用 `Ctrl+Shift+A` 搜索关键字续接。

### 3.3 切换操作与生效范围

| 命令 | 作用 | 生效方式 |
| --- | --- | --- |
| `antigravity-mode gateway` | 写入本地网关的 `gateway` 与 `models`，启动本地网关并等待健康检查通过 | 重启 Antigravity IDE；`agy` 下次启动生效；Hub 运行 `agy-hub` 重启 |
| `antigravity-mode google` | 删除 `gateway` 与 `models`，停止本地网关 | 重启 Antigravity IDE；`agy` 下次启动生效；Hub 运行 `agy-hub` 重启 |
| `antigravity-mode status` | 显示当前模式、模型清单与本地网关健康状态 | 无副作用 |

- 每次写入前自动备份当前配置到 `/home/archer/.local/share/antigravity-mode/backups/`，最多保留 30 份。
- 配置写入采用临时文件加原子替换，并保持 `0600` 权限。

### 3.4 组件与文件清单

| 路径 | 作用 |
| --- | --- |
| `/home/archer/.local/share/antigravity-router/router.py` | 本地 OpenAI 兼容路由与流式转发实现 |
| `/home/archer/.config/antigravity-router/config.json` | 上游供应商、模型目录、监听地址与默认模型 |
| `/home/archer/.local/share/antigravity-router/token` | 本地网关 Token（`0600`），由启动包装注入环境变量 |
| `/home/archer/.local/bin/antigravity-router` | 网关启动包装：读取 GNOME 代理后启动 `router.py` |
| `/home/archer/.local/bin/antigravity-mode` | 模式切换与状态查看脚本 |
| `/home/archer/.config/systemd/user/antigravity-router.service` | 本地网关用户级服务，已启用并设为开机自启 |
| `/home/archer/.claude/scripts/deepseek-key` | DeepSeek Key helper |
| `/home/archer/.claude/scripts/gemini-key` | Gemini API Key helper（保留，当前未使用） |

### 3.5 密钥管理

上游 Key 均不写入 Antigravity 的 `config.json` 或路由器配置：

| 上游 | helper 入口 | Key 来源（按优先级） | GNOME keyring schema |
| --- | --- | --- | --- |
| DeepSeek | `/home/archer/.claude/scripts/deepseek-key` | `~/.claude/deepseek.key`（`0600`），否则 GNOME keyring | `com.archer.ClaudeCode.DeepSeek`，属性 `service=deepseek-claude`、`account=archer` |
| Gemini API | `/home/archer/.claude/scripts/gemini-key` | 仅 GNOME keyring（当前未启用） | `com.archer.ClaudeCode.Gemini`，属性 `service=gemini-claude`、`account=archer` |

- 本地网关在环境变量 `DEEPSEEK_API_KEY` / `GEMINI_API_KEY` 未设置时，会按需调用对应 helper。
- 当前只有 DeepSeek 模型配置；缺少 DeepSeek Key 时请求返回 503，补齐 Key 后无需重启网关。

## 4 实施与验证

### 4.1 实施状态

- 已创建并启用本地网关服务：`antigravity-router.service`（`enabled`，当前运行中）。
- 已创建本地路由实现、路由器配置、本地 Token、模式切换脚本与网关启动包装。
- `/home/archer/.local/bin/antigravity-ide` 与 `/home/archer/.local/bin/agy` 仅在配置指向本地网关时注入本地 Token 与 `AGY_LLM_GATEWAY_TIER_*` 档位映射；Google 账号模式或外部网关不设置这些变量，避免干扰 OAuth。
- 已运行 `antigravity-mode gateway`，`~/.gemini/config/config.json` 当前指向 `http://127.0.0.1:18765`，原有 `plugins` 与 `userSettings` 已保留；`models.list` 为 `deepseek-flash` 与 `deepseek-pro` 共 2 个模型（备份位于 `/home/archer/.local/share/antigravity-mode/backups/`）。
- 正在运行的 Antigravity IDE 需要完全重启后才会加载新模式；CLI `agy` 新开进程即可生效；独立 Hub 需执行 `agy-hub` 重启。

### 4.2 验证结果

1. `antigravity-mode status` 显示 `mode: gateway (local router)`、`default model: deepseek-flash`、`models: deepseek-flash, deepseek-pro`、`local router: reachable`。
2. `POST /v1/models` 返回 `deepseek-flash` 与 `deepseek-pro` 两项；网关日志显示 `deepseek-pro` 请求返回 200，上游实际模型为 `deepseek-flash`。
3. 隔离 Hub 读取 `GetAvailableModels` 返回 `tieredModelIds: {"flashLite":["deepseek-flash"],"flash":["deepseek-flash"],"pro":["deepseek-pro"]}`，证实启动包装的档位映射生效。
4. `agy models` 列出 `deepseek-flash`（`DeepSeek V4.1 Flash`）、`deepseek-pro`（`DeepSeek V4.1 pro`），另含二进制的 Orchestrator。
5. `sh -n` 校验两份启动包装语法通过；路由器配置与 dotfiles 副本内容一致。

## 5 操作手册

### 5.1 模式 A：DeepSeek 本地网关（按量付费）

1. 打开终端，执行：
   ```
   antigravity-mode gateway
   ```
   看到 `local router: reachable` 和 `Switched to gateway mode` 即成功。
2. **完全退出并重新打开 Antigravity IDE**；`agy` CLI 新开一个终端即可；若使用网页 Hub，执行 `agy-hub` 重启。
3. 在 Antigravity 的模型选择器中选择 `DeepSeek V4.1 Flash` 或 `DeepSeek V4.1 pro`；同一会话内可直接切换。
4. DeepSeek 使用现有的 `~/.claude/scripts/deepseek-key` 提供 Key。

### 5.2 模式 B：Google 账号套餐模型

1. 打开终端，执行：
   ```
   antigravity-mode google
   ```
   看到 `Switched to Google account mode` 即成功。
2. **完全退出并重新打开 Antigravity IDE**；`agy` CLI 新开一个终端即可；若使用网页 Hub，执行 `agy-hub` 重启。
3. 如果尚未登录 Google 账号，在 Antigravity IDE 中按提示完成登录；首次登录后凭据保存在系统密钥环，之后切换回来无需重复登录。
4. 模型选择器会显示 Google 账号的内置模型（如 Gemini Neon / Carbon / Helium 等）；原有网关模式会话仍可见，继续旧会话时选用当前可用的内置模型即可。

### 5.3 日常检查与排障

- 查看当前模式：`antigravity-mode status`。
- 查看本地网关服务：`systemctl --user status antigravity-router`。
- 实时查看网关日志：`journalctl --user -u antigravity-router -f`。
- 列出 CLI 可用模型：`agy models`（模式 A 下应显示两个 DeepSeek 槽位与内置 Orchestrator）。
- 切换后模型列表没变化：通常是 IDE 没有完全退出或 Hub 未重启，确认结束所有相关进程后重新打开。
- 选择 DeepSeek 模型报错：检查 `~/.claude/scripts/deepseek-key` 是否可取到 Key（`test -n "$(~/.claude/scripts/deepseek-key)" && echo OK`，不会打印 Key），并查看网关日志中的上游错误。
- 自动委派模型档位不生效：确认使用 `~/.local/bin/agy` 或 `~/.local/bin/antigravity-ide` 启动，使 `AGY_LLM_GATEWAY_TIER_*` 生效。
- Google 模式没有内置模型：用 `antigravity-mode status` 确认已无 `gateway` 配置，完全重启 IDE，并完成 Google 账号登录。

### 5.4 增删模型与 Pro 替换

1. 编辑 `/home/archer/.config/antigravity-router/config.json` 的 `models` 数组，并保证 `defaultModelId` 存在于其中。
2. 每条模型需要填写：`modelId`（Antigravity 中使用的唯一模型 ID）、`displayName`、`modelType`（`MODEL_TYPE_CHAT`）、`upstream`（当前为 `deepseek`）、`upstreamModel`（上游实际模型 ID）、`provider`（固定 `openai`）、`maxTokens`、`maxOutputTokens`，按需填写 `supportsImages`、`supportsThinking`。两个槽位可使用不同 `modelId`，但共享同一 `upstreamModel`。
3. **后续替换为 DeepSeek Pro**：编辑 `/home/archer/.config/antigravity-router/config.json` 中 `deepseek-pro` 项的 `upstreamModel` 为新 Pro 模型 ID（当前为占位的 `deepseek-flash`）；保持 `modelId` 为 `deepseek-pro`，则启动包装中的 `AGY_LLM_GATEWAY_TIER_PRO` 无需修改。如同时修改 `modelId`，需同步更新 `/home/archer/.local/bin/agy` 与 `/home/archer/.local/bin/antigravity-ide`（以及对应 dotfiles 副本）中的 `AGY_LLM_GATEWAY_TIER_*`。
4. 执行 `antigravity-mode gateway` 把新目录同步到 Antigravity 配置，然后完全重启 IDE / `agy-hub`；网关会在配置文件 mtime 变化后自动重新读取该文件。

## 6 回滚

- 恢复原 Antigravity 配置：把 `/home/archer/.local/share/antigravity-mode/backups/` 下对应备份复制回 `~/.gemini/config/config.json`（权限保持 `0600`）。
- 恢复原启动包装：从 `/home/archer/.local/bin/` 下的备份或用 `git` 历史恢复 `agy`、`antigravity-ide` 包装脚本。
- 停用并移除本地网关：`systemctl --user disable --now antigravity-router`，再删除 `~/.config/systemd/user/antigravity-router.service`、`~/.local/bin/antigravity-router`、`~/.local/bin/antigravity-mode`、`~/.local/share/antigravity-router/` 与 `~/.config/antigravity-router/`；如确认不再需要 Gemini API 支持，可一并删除 `~/.claude/scripts/gemini-key`。
