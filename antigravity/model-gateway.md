# Antigravity 双模式模型配置方案

> 本文档记录 Antigravity IDE 与 `agy` CLI 的双模式模型接入方案（本地统一网关 / Google 账号模式）。文档总览见 [README.md](README.md)，安装迁移、共享组件与公共验证见 [migration.md](migration.md)，远程控制见 [remote-control.md](remote-control.md)。

## 1 目标

让 Antigravity IDE 与 `agy` CLI 同时支持两种使用方式：

1. **模式 A（按量付费）**：通过本地统一网关接入 DeepSeek 与 Gemini API 模型，在 Antigravity 的模型选择器中按会话自由切换。
2. **模式 B（套餐）**：通过脚本移除网关配置，回到 Google 账号登录并使用内置 Google 套餐模型。

两种模式共用 `~/.gemini/config/config.json`，由切换脚本管理其中的 `gateway` 与 `models` 两个顶层键；其他顶层键原样保留。

## 2 当前状态

- Antigravity IDE：`/home/archer/.local/opt/antigravity-ide`，语言服务器 `2.43.0`。
- CLI：`/home/archer/.gemini/bin/agy`，版本 `1.6.4`。
- 共享配置：`/home/archer/.gemini/config/config.json`，当前为模式 A，指向本地统一网关 `http://127.0.0.1:18765`。
- 当前 `models.list`：`deepseek-flash`（默认）、`gemini-4-carbon`、`gemini-4-neon`、`gemini-helium`，共 4 个模型。该列表由用户在初次切换后手动精简；路由器配置 `/home/archer/.config/antigravity-router/config.json` 仍保留 6 个模型（另含 `gemini-3.8-flash`、`gemini-4-hydrogen`）。
- 启动包装：`/home/archer/.local/bin/antigravity-ide` 与 `/home/archer/.local/bin/agy`，已改为在本地网关模式下注入本地网关 Token，并统一传递 GNOME 代理环境变量。
- Key helper：`/home/archer/.claude/scripts/deepseek-key` 与 `/home/archer/.claude/scripts/gemini-key`。

## 3 双模式设计与组件

### 3.1 模式 A：本地统一网关

- 本地网关监听 `http://127.0.0.1:18765`，只接受带本地 Bearer Token 的请求。
- Antigravity 的 `gateway.wireProtocol` 固定为 `openai`，因为 DeepSeek 与 Gemini API 都提供 OpenAI Chat Completions 兼容接口：
  - `deepseek-*` 请求转发到 `https://api.deepseek.com/v1/chat/completions`。
  - `gemini-*` 请求转发到 `https://generativelanguage.googleapis.com/v1beta/openai/chat/completions`。
- 路由器配置与 `antigravity-mode` 生成 `models.list` 时会为每个模型写入 `"modelType": "MODEL_TYPE_CHAT"`。缺失该字段时，Antigravity 的 AI 幽灵文本 / Supercomplete 请求会报 `unexpected model type: MODEL_TYPE_UNSPECIFIED`；补齐后内联补全请求才能正常识别模型类型。
- 网关对非流式请求移除 `stream_options`，修复 Antigravity 辅助请求调用 DeepSeek 时的 HTTP 400 问题。
- 远端模型缺少 Key 时返回明确的 HTTP 503，不影响其他模型；Key 补齐后无需重启网关即可生效。
- 模型目录设计上以 `/home/archer/.config/antigravity-router/config.json` 为唯一来源（SSOT）；`antigravity-mode gateway` 根据它生成 Antigravity 的 `models.list`。当前 Antigravity 配置的 `models.list` 已被手动精简为 4 个模型，与路由器配置中的 6 个模型不一致（见第 2 节）；再次执行 `antigravity-mode gateway` 会按路由器配置重新生成列表。

### 3.2 模式 B：Google 账号模式

- `antigravity-mode google` 删除 `config.json` 顶层的 `gateway` 与 `models` 键，停止本地网关服务。
- Antigravity 随后使用 Google 账号登录与内置 Google 套餐模型；OAuth 凭据由 Antigravity 自行保存在系统密钥环中。
- 首次使用前需在 Antigravity IDE 中完成一次 Google 账号登录；之后在两种模式间切换不需要重复登录。

### 3.3 切换操作与生效范围

| 命令 | 作用 | 生效方式 |
| --- | --- | --- |
| `antigravity-mode gateway` | 写入本地网关的 `gateway` 与 `models`，启动本地网关并等待健康检查通过 | 重启 Antigravity IDE；`agy` 下次启动生效 |
| `antigravity-mode google` | 删除 `gateway` 与 `models`，停止本地网关 | 重启 Antigravity IDE；`agy` 下次启动生效 |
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
| `/home/archer/.claude/scripts/gemini-key` | Gemini API Key helper |

### 3.5 密钥管理

两种上游 Key 采用对称的 helper 管理方式，均不写入 Antigravity 的 `config.json` 或路由器配置：

| 上游 | helper 入口 | Key 来源（按优先级） | GNOME keyring schema |
| --- | --- | --- | --- |
| DeepSeek | `/home/archer/.claude/scripts/deepseek-key` | `~/.claude/deepseek.key`（`0600`），否则 GNOME keyring | `com.archer.ClaudeCode.DeepSeek`，属性 `service=deepseek-claude`、`account=archer` |
| Gemini API | `/home/archer/.claude/scripts/gemini-key` | 仅 GNOME keyring | `com.archer.ClaudeCode.Gemini`，属性 `service=gemini-claude`、`account=archer` |

- 本地网关在环境变量 `DEEPSEEK_API_KEY` / `GEMINI_API_KEY` 未设置时，会按需调用对应 helper。
- 未配置 Gemini API Key 时只有 Gemini 模型返回 503，DeepSeek 模型不受影响；补齐 Key 后无需重启网关。

## 4 实施与验证

### 4.1 实施状态

- 已创建并启用本地网关服务：`antigravity-router.service`（`enabled`，当前运行中）。
- 已创建本地路由实现、路由器配置、本地 Token、模式切换脚本、网关启动包装与 `gemini-key` helper。
- 已更新 `/home/archer/.local/bin/antigravity-ide` 与 `/home/archer/.local/bin/agy`：本地网关模式下注入本地 Token，Google 模式下不注入任何网关 Key；`agy` 包装同时补齐 GNOME 代理传递。
- 已运行 `antigravity-mode gateway`，`~/.gemini/config/config.json` 当前指向 `http://127.0.0.1:18765`，原有 `plugins` 与 `userSettings` 已保留；当前 `models.list` 为手动精简后的 4 个模型（DeepSeek 与 3 个 Gemini API 模型）。
- 原始配置备份：`/home/archer/.local/share/antigravity-mode/backups/config.json.20261226-230457.bak`；原始启动包装备份：`/home/archer/.local/bin/antigravity-ide.bak-20261226-230457`、`/home/archer/.local/bin/agy.bak-20261226-230457`。
- 正在运行的 Antigravity IDE 需要完全重启后才会加载新模式；CLI `agy` 新开进程即可生效。

### 4.2 验证结果

1. 本地模拟上游集成测试通过：非流式请求移除 `stream_options`、流式 SSE 透传、未知模型返回 404、缺少 Token 返回 401、缺少上游 Key 返回 503。
2. 通过本地网关调用 DeepSeek 非流式与流式请求均返回正常结果，确认 DeepSeek 路由可用。
3. 未配置 Gemini API Key 时请求 Gemini 模型返回明确的 503 错误，符合预期。
4. `antigravity-mode gateway` / `google` 往返切换通过：`config.json` 的 `plugins`、`userSettings` 保留，服务状态随模式启停，最终回到模式 A。
5. `agy models` 当前列出 `deepseek-flash`、`gemini-4-carbon`、`gemini-4-neon`、`gemini-helium`（另含 Orchestrator）；初装时曾列出 5 个 Gemini 模型，后由用户手动精简。
6. Gemini API 真实模型调用与 Google 账号登录后的内置模型调用未在本次实施中验证，分别依赖用户后续提供 Gemini Key 与完成 Google 登录。

## 5 操作手册

### 5.1 模式 A：DeepSeek + Gemini API（按量付费）

1. 打开终端，执行：
   ```
   antigravity-mode gateway
   ```
   看到 `local router: reachable` 和 `Switched to gateway mode` 即成功。
2. **完全退出并重新打开 Antigravity IDE**，让 IDE 重新启动后台 `agy --hub` 进程；`agy` CLI 新开一个终端即可。
3. 在 Antigravity 的模型选择器中选择模型：`DeepSeek V4.1 Flash`，或 `Gemini 4 Carbon (API)`、`Gemini 4 Neon (API)`、`Gemini Helium (API)`。同一会话内可直接切换。
4. DeepSeek 继续使用现有的 `~/.claude/scripts/deepseek-key` 提供 Key。

- TODO：将 Gemini API Key 存入 GNOME keyring（本地网关通过 `/home/archer/.claude/scripts/gemini-key` 从 keyring 读取；写入后无需重启网关）。

### 5.2 模式 B：Google 账号套餐模型

1. 打开终端，执行：
   ```
   antigravity-mode google
   ```
   看到 `Switched to Google account mode` 即成功。
2. **完全退出并重新打开 Antigravity IDE**；`agy` CLI 新开一个终端即可。
3. 如果尚未登录 Google 账号，在 Antigravity IDE 中按提示完成登录；首次登录后凭据保存在系统密钥环，之后切换回来无需重复登录。
4. 模型选择器会恢复显示 Google 账号的内置模型（如 Gemini Neon / Carbon / Helium 等），正常选择即可。

### 5.3 日常检查与排障

- 查看当前模式：`antigravity-mode status`。
- 查看本地网关服务：`systemctl --user status antigravity-router`。
- 实时查看网关日志：`journalctl --user -u antigravity-router -f`。
- 列出 CLI 可用模型：`agy models`（模式 A 下应显示 DeepSeek、Gemini API 模型与 Orchestrator）。
- 切换后模型列表没变化：通常是 IDE 没有完全退出，确认结束所有 Antigravity IDE 进程后重新打开。
- 选择 Gemini 模型报 503：检查 GNOME keyring 中是否已有有效 Gemini API Key；可用 `test -n "$(~/.claude/scripts/gemini-key)" && echo OK` 验证 helper 是否能取到 Key（不会打印 Key）。
- 选择 DeepSeek 模型报错：用同样方式检查 `~/.claude/scripts/deepseek-key`，并查看网关日志中的上游错误。
- Google 模式没有内置模型：用 `antigravity-mode status` 确认已无 `gateway` 配置，完全重启 IDE，并完成 Google 账号登录。

### 5.4 增删模型

1. 编辑 `/home/archer/.config/antigravity-router/config.json` 的 `models` 数组，并保证 `defaultModelId` 存在于其中。
2. 每条模型需要填写：`modelId`（Antigravity 中显示的模型 ID）、`displayName`、`upstream`（`deepseek` 或 `gemini`）、`upstreamModel`（上游实际模型 ID）、`provider`（固定 `openai`）、`maxTokens`、`maxOutputTokens`，按需填写 `supportsImages`、`supportsThinking`。
3. 执行 `antigravity-mode gateway` 把新目录同步到 Antigravity 配置，然后完全重启 IDE；网关会在配置变化后自动重新读取该文件。

## 6 回滚

- 恢复原 Antigravity 配置：把 `/home/archer/.local/share/antigravity-mode/backups/config.json.20261226-230457.bak` 复制回 `~/.gemini/config/config.json`（权限保持 `600`）。
- 恢复原启动包装：用 `/home/archer/.local/bin/antigravity-ide.bak-20261226-230457` 与 `/home/archer/.local/bin/agy.bak-20261226-230457` 覆盖同名文件。
- 停用并移除本地网关：`systemctl --user disable --now antigravity-router`，再删除 `~/.config/systemd/user/antigravity-router.service`、`~/.local/bin/antigravity-router`、`~/.local/bin/antigravity-mode`、`~/.local/share/antigravity-router/`、`~/.config/antigravity-router/` 与 `~/.claude/scripts/gemini-key`。
