# Antigravity 配置迁移与审计记录

> 本文档是 Antigravity IDE、`agy` CLI 与相关共享配置的迁移记录、审计索引与变更日志。各项配置正文以实际文件路径为准（SSOT 原则）。
>
> 文档总览与阅读入口见 [README.md](README.md)；双模式模型网关见 [model-gateway.md](model-gateway.md)；远程控制见 [remote-control.md](remote-control.md)；跨工具配置原则见 [../12-other-agent.md](../12-other-agent.md)。
>
> 较早记录中的原 `README.md` 即本文件；原 `config-anti-gravity-api.md` 即 `model-gateway.md`。相关记录文档已统一迁入 `~/build-my-ubuntu/antigravity/`，工作区 `~/software/config-anti-gravity/` 只保留文档软链接及可复现资产（`extensions.json`、`tools/`）。

## 1 迁移概览

- **执行日期**：2026-12-25 初始迁移；2026-12-26 补充 hooks 与 IDE 现状确认；2026-12-27 hooks 去包装重构、扩展安装与倒计时状态隔离；2026-12-27 优雅迁移兼容（全局规则 SSOT、共享脚本薄入口、设置差异校验、扩展清单与复现脚本、dotfiles 映射收口）；2026-12-28 统一会话目录并将记录文档收口至 `~/build-my-ubuntu/antigravity/`。
- **工作区目录**：`/home/archer/software/config-anti-gravity`（由 `build-anti-gravity` 重命名而来）。
- **文档位置**：`/home/archer/build-my-ubuntu/antigravity/`（`README.md`、`migration.md`、`model-gateway.md`、`remote-control.md`）；工作区同名文档均为软链接。
- **原会话参考**：`5068ecbe-b16c-4229-93ab-d26d17f6594c`。
- **迁移原则**：
  1. 不修改、不删除任何原有 Claude Code 或 VS Code 源文件。
  2. Claude Code 协作规则与 hooks 统一收口进单个 Antigravity 插件目录，支持一键停用或删除回滚。
  3. 跳过 Antigravity 已内置或格式不兼容的能力，避免重复配置和冲突。
  4. 可复用内容收敛到工具无关的单一事实源（`~/.agents/AGENTS.md` 与 `~/.agents/scripts/`），各工具仅保留薄导入或参数适配，不另造重复副本。

## 2 目标架构与共享 SSOT

### 2.1 架构原则

1. **单一事实源（SSOT）**：规则、共享脚本等每个事实只保留一份正文，放在工具无关的位置；各工具仅保留薄入口或映射。
2. **薄兼容层**：Claude Code、Antigravity（以及未来 Codex/Cursor）各自只维护发现路径、导入引用或事件参数映射，不复制正文。
3. **可复现**：IDE 配置差异、扩展清单与安装方式沉淀在工作区内，换机可重放。
4. **最小改动与可回滚**：每个阶段独立可验证、可回滚；涉及 `~/.gemini/config/` 与 `~/.config/Antigravity IDE/User/settings.json` 的写入须先列明并获批准。
5. **不改动原工具源文件**：除经批准的共享脚本参数化与迁移确认外，不修改 `~/.claude/` 与 `~/.config/Code/` 现有文件。

### 2.2 共享 SSOT 布局

- 规则：`~/.agents/AGENTS.md`（唯一正文）；Claude `~/.claude/CLAUDE.md` 与 Antigravity `migrated-settings/rules/claude.md` 仅薄入口。
- 脚本：`~/.agents/scripts/{play-random-sound.sh,cache-ttl-reminder.py,agent-stop-hook.sh,agent-prompt-hook.sh}`；`~/.claude/scripts/{play-random-sound.sh,cache-ttl-reminder.py}` 为兼容软链。

### 2.3 dotfiles 映射与模板约定

- **`~/build-my-ubuntu` dotfiles 映射**（2026-12-27 完成）：
  - `dotfiles/MAPPING.md` 新增/调整：共享规则与脚本（`agents/AGENTS.md`、`agents/scripts/*`）、`claude/scripts/gemini-key`、Antigravity IDE 设置与快捷键（`antigravity-ide/`）、迁移插件目录（`antigravity-plugin/migrated-settings/`）、启动包装与网关（`user-local/bin/antigravity-*` 与 `agy`、`antigravity-router/config.json`、`antigravity-router/router.py`）；移除旧的 `claude/scripts/play-random-sound.sh` 映射并删除仓库旧副本。
  - 故意不入库：`~/.local/share/antigravity-router/token`（Token）、`~/.gemini/config/config.json`（IDE 与 `antigravity-mode` 动态维护）、`~/.agents/backups/`（本地回滚备份）。
  - `automation/sync-dotfiles.py` 的 `TEMPLATE_PATHS` 增补 `antigravity-plugin/migrated-settings/rules/claude.md`、`hooks.json`、`antigravity-router/config.json`、`user-local/bin/antigravity-ide`、`agy`、`antigravity-router`，含绝对 home 路径入库前转为 `__HOME__`。
  - 已推送提交：`0ae17f5`（`自动同步 dotfiles: 2026-12-27 05:42`，43 项映射快照；同期捕获机器侧既有未推送变动：vscode 设置、自启脚本顺序、提示音缓存音效）与 `361cfec`（`自动化：dotfiles 模板路径补充 Antigravity 配置`）。

## 3 已迁移配置

### 3.1 Antigravity 插件与全局规则 SSOT

- **全局规则唯一正文**：`~/.agents/AGENTS.md`（2026-12-27 合并原 `~/.claude/CLAUDE.md` 与 Antigravity 侧差异而成，仍为 7 节结构；审批范围已扩展保护 `~/.gemini/config/`、`~/.config/Antigravity IDE/User/settings.json` 与 `~/.agents/` 共享规则/脚本）。
- **Claude Code 薄入口**：`~/.claude/CLAUDE.md` 仅保留一行 `@../.agents/AGENTS.md`（相对 `~/.claude/` 解析）。
- **Antigravity 薄入口**：`~/.gemini/config/plugins/migrated-settings/rules/claude.md` 仅保留 frontmatter `trigger: always_on` 与一行 include `@[全局协作规则](/home/archer/.agents/AGENTS.md)`；Antigravity 加载规则时展开 include，不复制正文。
- **插件根目录**：`~/.gemini/config/plugins/migrated-settings/`（当前仅含 `plugin.json`、`rules/claude.md`、`hooks.json`）。
- **迁移前备份**：`~/.agents/backups/20261227-0536/`（包含旧 `~/.claude/CLAUDE.md`、旧 `rules/claude.md`、旧 `~/.claude/settings.json`、旧 `hooks.json`、`play-random-sound.sh` 与 `cache-ttl-reminder.py`）。

| 源文件 / 成果 | 目标文件 | 说明 |
| --- | --- | --- |
| — | `~/.gemini/config/plugins/migrated-settings/plugin.json` | 插件清单，名称为 `migrated-settings`，版本 `1.0.0`。 |
| `~/.agents/AGENTS.md` | `~/.gemini/config/plugins/migrated-settings/rules/claude.md` | 仅含 `trigger: always_on` 与 `@[全局协作规则](/home/archer/.agents/AGENTS.md)`；正文唯一来源为 `~/.agents/AGENTS.md`，不再维护副本。 |
| `~/.claude/CLAUDE.md` | 同文件（薄入口） | 仅含 `@../.agents/AGENTS.md`，指向同一份全局规则正文。 |
| `~/.claude/settings.json`（`Stop`）与 Antigravity `Stop` | `~/.gemini/config/plugins/migrated-settings/hooks.json`（`stop-sound-and-cache-reminder`） | 两侧统一指向共享入口 `~/.agents/scripts/agent-stop-hook.sh`：Claude 传 `claude`，Antigravity 传 `antigravity --json`；入口内部过滤 `terminationReason == USER_CANCELED`，调用共享 `play-random-sound.sh stop` 与 `cache-ttl-reminder.py start`，按客户端设置独立 PID 文件，Antigravity 侧输出 `{}`。 |
| `~/.claude/settings.json`（`UserPromptSubmit`）与 Antigravity `PreInvocation` | `~/.gemini/config/plugins/migrated-settings/hooks.json`（`cache-ttl-reminder-cancel`） | 两侧统一指向共享入口 `~/.agents/scripts/agent-prompt-hook.sh`：Claude 传 `claude`，Antigravity 传 `antigravity --json`；入口仅在无 `invocationNum`（Claude）或 `invocationNum == 0`（Antigravity 新一轮提问）时调用共享 `cache-ttl-reminder.py cancel`，按客户端设置独立 PID 文件，Antigravity 侧输出 `{}`。 |
| `~/.claude/scripts/play-random-sound.sh`、`cache-ttl-reminder.py` | `~/.agents/scripts/play-random-sound.sh`、`~/.agents/scripts/cache-ttl-reminder.py` | 脚本正文迁至共享目录；`~/.claude/scripts/` 下保留相对兼容软链指向 `../../.agents/scripts/...`。`cache-ttl-reminder.py` 保留可选环境变量 `CACHE_TTL_REMINDER_PID_FILE`（默认仍兼容旧路径）。 |

### 3.2 hooks 事件映射与共享脚本设计审计

共享入口脚本以 `~/.agents/scripts/agent-stop-hook.sh` 与 `~/.agents/scripts/agent-prompt-hook.sh` 为准（SSOT），事件绑定以 `~/.gemini/config/plugins/migrated-settings/hooks.json` 与 `~/.claude/settings.json` 为准；此处仅记录设计决策与约束条件：

| 维度 | Claude Code 当前配置（`~/.claude/settings.json`） | Antigravity 当前配置（`hooks.json`） | 差异与适配原因 |
| --- | --- | --- | --- |
| 结束提醒音 | `Stop` -> `agent-stop-hook.sh claude`（`async: true`），入口内部调用共享 `play-random-sound.sh stop`；`Notification(permission_prompt)` -> `play-random-sound.sh notification` | `Stop` -> `agent-stop-hook.sh antigravity --json` | 同一份入口与提示音脚本；Antigravity hooks 仅支持 `type: "command"` 且同步执行，无 `async: true`；脚本用 `&` 后台播放并立即返回，不会阻塞。 |
| 缓存倒计时启动 | `Stop` -> `agent-stop-hook.sh claude` 内部调用 `cache-ttl-reminder.py start`（`async: true`） | `Stop` -> `agent-stop-hook.sh antigravity --json` | 同一入口；脚本用 `start_new_session=True` 拉起后台进程后立即返回，入口用 `/usr/bin/python3` 直接调用，省去 `uv run` 冷启动。 |
| 缓存倒计时取消 | `UserPromptSubmit` -> `agent-prompt-hook.sh claude`（`async: true`） | `PreInvocation` -> `agent-prompt-hook.sh antigravity --json` | Antigravity 无 `UserPromptSubmit` 事件；`PreInvocation` 每次模型调用前都会触发，因此入口仅在 `invocationNum == 0` 时取消；Claude 载荷无该字段，直接取消。 |
| 取消场景过滤 | 入口统一读取 `terminationReason`（Claude 载荷无该字段时视为正常结束） | 入口读取 `terminationReason`，等于 `USER_CANCELED` 时跳过提示音与倒计时 | 避免用户主动中断时误播提示音；逻辑由共享入口统一承担。 |
| 输出契约 | Claude hooks 无 stdout JSON 要求，入口不传 `--json` | 两个事件均传 `--json`，向 stdout 输出 `{}` | Antigravity 对 hook stdout 按 protojson 解析，合法空对象可避免记录解析失败日志。 |
| 命令路径 | 共享入口 `~/.agents/scripts/...` 直接调用 `/usr/bin/bash`、`/usr/bin/jq`、`/usr/bin/python3` | 同左 | 降低对 `PATH` 与 `uv` 的依赖，缩短执行时间。 |
| 倒计时互不干扰 | 入口按客户端写入 `${XDG_RUNTIME_DIR:-/tmp}/claude-cache-ttl-reminder.pid` | 入口按客户端写入 `${XDG_RUNTIME_DIR:-/tmp}/antigravity-cache-ttl-reminder.pid` | 共用同一份 `cache-ttl-reminder.py` 源码，Claude 与 Antigravity 的 `start`/`cancel` 各管各的 PID 文件，互不取消。 |

已知限制与审计提示：

1. **状态隔离（已解决）**：原 `cache-ttl-reminder.py` 写死单一 PID 文件，会导致 Claude Code 与 Antigravity 互相覆盖或取消倒计时。2026-12-27 经用户批准已增加 `CACHE_TTL_REMINDER_PID_FILE` 环境变量覆盖；共享入口按传入的客户端标识（`claude` / `antigravity`）自动设置独立 PID 文件，两侧 `start`/`cancel` 均通过入口调用。
2. **通知音缺失**：Claude 的 `Notification`（`permission_prompt`）提示音在 Antigravity 无对应可匹配事件，未迁移；Antigravity 目前仅 `Stop` 事件播放随机提示音。
3. **共享脚本依赖**：hooks 与共享入口依赖 `~/.agents/scripts/` 下的 4 个脚本与 `~/.claude/sounds/stop/*.wav`；`~/.claude/scripts/` 的兼容软链保留用于旧调用方。若未来移动共享目录，需同步更新两侧 hook 入口与兼容软链。
4. **规则 include 路径**：`rules/claude.md` 使用绝对路径 `/home/archer/.agents/AGENTS.md`；dotfiles 中以 `__HOME__` 占位存储，换用户名时由 `sync-dotfiles.py --apply` 还原。Antigravity 展开 include 的行为以内置规则文档为准，需在重载窗口后的新会话确认加载。
5. **提醒声音总开关与音量档位**：`~/.local/bin/ai-notify`（`on|off|status|toggle`、`volume [mute|low|mid|high]`，也可直接 `mute|low|mid|high`）在 `${XDG_STATE_HOME:-$HOME/.local/state}/ai-notify/state` 记录总开关状态，在 `${XDG_STATE_HOME:-$HOME/.local/state}/ai-notify/volume` 记录音量档位（`mute` 0% / `low` 20% / `mid` 50% / `high` 100%，默认 `high`）；`play-random-sound.sh` 与 `cache-ttl-reminder.py` 各自在入口读取状态与档位，`off` 或 `mute` 时静默退出且不启动倒计时；音量仅通过 `pw-play --volume` 作用于播放流，不修改系统音量；`ai-notify off` / `ai-notify mute` 还会取消 `${XDG_RUNTIME_DIR:-/tmp}` 下所有 `*-cache-ttl-reminder.pid` 对应的待触发倒计时。

### 3.3 IDE 设置与快捷键

配置根目录：`~/.config/Antigravity IDE/User/`

| 源文件 | 目标文件 | 说明 |
| --- | --- | --- |
| `~/.config/Code/User/settings.json` | `~/.config/Antigravity IDE/User/settings.json` | 保留字体（`Sarasa Mono SC`、字号 18）、终端（`bash`、字号 16）、自动保存、按语言格式化（`eeyore.yapf`、`xaver.clang-format`、`C_Cpp.clang_format_fallbackStyle`）、`better-comments.tags`、`doxdocgen.*`、Git blame、Python/SSH/Telemetry、Linux Alt+Tab 菜单栏防抢焦点修复（`window.customMenuBarAltFocus`、`window.enableMenuBarMnemonics`）、`workbench.editorAssociations` 等习惯。 |
| `~/.config/Code/User/keybindings.json` | `~/.config/Antigravity IDE/User/keybindings.json` | 迁移 VS Code 4 条快捷键：终端 `Shift+Enter` 换行、有选中时 `Ctrl+C` 复制、`Ctrl+V` 粘贴、C/C++ 下 `Ctrl+F12` 跳转声明；新增 2 条 Antigravity 侧补齐：补全列表打开时 `Tab` 接受当前选中项（`acceptSelectedSuggestion`），与 VS Code 习惯一致并优先于 Antigravity Supercomplete 的 Tab 绑定；选中代码后 `Ctrl+Esc` 送入聊天框（`antigravity.insertSnippet`，与 VS Code Claude Code 一致，原 `Ctrl+L` 仍保留）。 |

会话框字号审计结论（2026-12-26 核查 Antigravity IDE `1.107.0`）：

- `settings.json` 中的 `chat.fontSize` 与 `chat.editor.fontSize` 属于 VS Code 内置 Copilot Chat 配置，对 Antigravity Agent 会话面板（`jetskiAgent` / `agy --hub` iframe）不生效。
- 当前版本未注册 `antigravity.chat.fontSize`，官方设置页 `Appearance -> Chat Settings` 仅包含 `Theme Mode`、`Verbose Agent Chat`、`Conversation Width`、`Artifact Width`，没有会话字号项。
- 当前生效的原生缩放方式为 `window.zoomLevel`（通过 Electron `webFrame.setZoomLevel` 缩放整个 IDE 窗口，每加 `1` 放大 20%）；`window.zoomPerWindow` 默认为 `true`，直接按 `Ctrl+=` / `Ctrl+-` 可只缩放当前窗口。

### 3.4 扩展迁移与可复现工具

#### 3.4.1 扩展来源与安装结果

Antigravity IDE 扩展目录为 `~/.antigravity-ide/extensions/`。2026-12-27 曾对照 `~/.vscode/extensions/` 迁移 `37` 个扩展；2026-12-28 复核发现其中 `8` 个不在 Antigravity 市场（Open VSX）的微软专有扩展会触发许可限制或与内置远程功能冲突，已全部卸载并替换为 Open VSX 开源扩展；2026-12-31 按用户要求卸载 7 个 Java 相关扩展（`redhat.java` 与 `vscjava.vscode-{gradle,java-debug,java-dependency,java-pack,java-test,maven}`）。当前共 `25` 个扩展，全部来自 Open VSX：

- **当前 Open VSX 清单**：以 `~/software/config-anti-gravity/extensions.json` 为准（`25` 项，含 2026-12-27 安装的 29 项及 2026-12-28 新增的 `detachhead.basedpyright`、`llvm-vs-code-extensions.vscode-clangd`、`vadimcn.vscode-lldb`，已移除上述 7 个 Java 相关扩展）。`ms-vscode.cmake-tools` 与 `ms-vscode.cpptools-themes` 是 Open VSX 上的 MIT 扩展，保留；卸载 `ms-vscode.cpptools-extension-pack` 时 CLI 曾连带移除这两项，已重新安装。
- **C/C++ 与 Python 开源替代**：
  - `llvm-vs-code-extensions.vscode-clangd@0.6.0`：补全、跳转与诊断；本机 `/usr/bin/clangd` 已安装。`xaver.clang-format` 继续负责格式化，`~/code/.clang-format` 作为项目样式来源，已移除 `C_Cpp.clang_format_fallbackStyle`。
  - `vadimcn.vscode-lldb@1.12.3`（CodeLLDB）：C/C++ 调试。
  - `detachhead.basedpyright@1.40.3`：Python 语言服务；保留 `ms-python.python` 做解释器发现与调试，通过 `"python.languageServer": "None"` 避免与 Python 扩展内置语言服务冲突。
- **远程开发改用内置扩展**：Antigravity IDE 自带 `google.antigravity-remote-openssh`（Antigravity Remote - SSH）、`google.antigravity-dev-containers`（Antigravity Remote - Dev Containers）、`google.antigravity-remote-wsl`（Antigravity Remote - WSL），提供 `SSH (Antigravity)`、`Dev Containers (Antigravity)` 等视图与命令，不再需要微软 Remote 扩展。
- **已移除的非 Open VSX 扩展（8 项）**：
  - `ms-vscode.cpptools@1.35.6`：激活时输出许可报错（`C/C++ 扩展只能用于 Microsoft Visual Studio...`），语言服务退出；由 `vscode-clangd` + `vscode-lldb` 替代。
  - `ms-vscode.cpp-devtools@0.9.3`：预发布许可，仅限 Microsoft 产品；启动即报许可错误，且只是给 GitHub Copilot agent 提供 C++/CMake 工具，不需要。
  - `ms-vscode.cpptools-extension-pack@1.5.1`：MIT 元包本身无功能，捆绑上述微软专有扩展；单独保留 `cmake-tools` 与 `cpptools-themes`。
  - `ms-python.vscode-pylance@2026.4.1`：微软专有许可并校验宿主，已由 `basedpyright` 替代。
  - `ms-vscode-remote.remote-containers@0.491.0`：要求有效 Visual Studio Code 许可；由内置 `antigravity-dev-containers` 替代。
  - `ms-vscode-remote.remote-ssh@0.125.2026081318`：要求有效 Visual Studio Code 许可；由内置 `antigravity-remote-openssh` 替代。
  - `ms-vscode-remote.remote-ssh-edit@0.87.0`：微软 Remote Development 许可；随 `remote-ssh` 卸载，内置 SSH 直接读取标准 `~/.ssh/config`。
  - `ms-vscode.remote-explorer@0.5.0`：微软 Remote Development 许可；随 `remote-ssh` 卸载，内置远程扩展自带视图。
- **版本差异**：Open VSX 对部分扩展返回了与 Antigravity `1.107.0` 兼容的较旧版本（如 `ms-python.vscode-python-envs@1.20.1`、`ms-azuretools.vscode-containers@2.4.5`、`yzane.markdown-pdf@1.5.0` 等）；中文语言包保留预装的 `1.106.0`（VS Code 的 `1.148` 面向更高引擎版本）。`vadimcn.vscode-lldb` 由 Open VSX 下载 VSIX 安装，扩展注册表中 `source` 记为 `vsix`，仍属于市场扩展。
- **明确跳过**：`Anthropic.claude-code`（2 版本）与 `Continue.continue` 属其他 AI 助手扩展，未迁移。
- **生效方式**：已安装到扩展目录并写入 `~/.antigravity-ide/extensions/extensions.json`；卸载/安装后需重载窗口或重启 Antigravity IDE 生效。被移除的 8 个扩展目录已清理，卸载前注册表与设置备份位于 `~/.agents/backups/20261228-extension-audit/`。

#### 3.4.2 设置差异治理与复现工具

工作区 `~/software/config-anti-gravity/` 保留以下可复现资产（仅本地工作区，未纳入 dotfiles）：

| 文件 | 用途 | 当前实测 / 口径 |
| --- | --- | --- |
| `tools/check-ide-settings.py` | 比较 `~/.config/Code/User/settings.json` 与 `~/.config/Antigravity IDE/User/settings.json` 的共享键，检测未记录的分叉。`--show` 打印差异明细；发现未预期差异时退出码 `1`。 | `OK: shared=47 code_only=14 agy_only=2 value_diff=1`；允许值差异为 `update.mode`（VS Code `manual`，Antigravity `default`）；VS Code 专属扩展键（`claudeCode.*`、`continue.*`、`github.copilot.*` 与微软扩展的 `C_Cpp.*`、`python.analysis.*`、`remote.SSH.*`）及 Antigravity 侧替代键（`python.languageServer`、`basedpyright.analysis.autoImportCompletions`）视为有意差异。 |
| `extensions.json` | Antigravity 扩展清单：目标版本 `Antigravity IDE 1.107.0`；`open_vsx` 25 项、`excluded_non_marketplace` 8 项、`skipped` 2 项（`Anthropic.claude-code`、`Continue.continue`）。 | 记录各扩展已安装版本与排除的微软专有扩展及原因；全部受管扩展来自 Open VSX。 |
| `tools/install-extensions.py` | 按 `extensions.json` 安装 Open VSX 扩展：跳过已装；若检测到已安装的 `excluded_non_marketplace` 扩展则告警并返回非零；支持 `--dry-run`、`--manifest`、`--ide-bin`。 | `--dry-run` 实测：识别 Antigravity IDE 版本 `(1, 107, 0)`、已安装 25 个扩展并全部跳过，无排除扩展告警；`py_compile` 通过。 |

### 3.5 自动更新机制与配置

- **Antigravity IDE 本体（`1.107.0`）已配置为自动检查更新**：
  - `~/.config/Antigravity IDE/User/settings.json` 已由 `"update.mode": "manual"` 改为 `"update.mode": "default"`（经用户批准，2026-12-27）。
  - `~/.gemini/config/config.json` 的 `userSettings.autoCheckForUpdates` 已设为 `true`（经用户批准，2026-12-27）。
  - 机制核查：`main.js` 中 `update.mode="default"` 会在启动约 `30s` 后调用 `checkForUpdates`，随后每 `60min` 后台检查；Linux 更新源由 `Zqe()` 生成 `https://antigravity-ide-auto-updater-974169037036.us-central1.run.app/api/update/linux-x64/stable/<commit>/<hosthash>`，实测当前返回 HTTP `204`（已是最新版本）；`product.json` 中的 `updateUrl: "https://example.com"` 仅用于非空校验，不实际决定更新源。
  - 生效方式：完全重启 Antigravity IDE；Linux 上发现新版本会进入 `available for download` 并弹提示框，不会静默覆盖文件。
- **内置 `agy` CLI 与 `agy` 扩展自动更新**：`~/.gemini/logs/install.log` 显示每次启动按 `https://antigravity-cli-auto-updater-974169037036.us-central1.run.app` 检查更新（12 小时内已检查则跳过）；`~/.gemini/antigravity-cli/updater/update_status.json` 当前为 `{"success":true,"message":"Already on the latest version."}`；`agy update` 子命令也可手动触发。
- **编辑器扩展自动更新**：Workbench 默认 `extensions.autoUpdate` 为 `true`，扩展将从 Open VSX 自动更新（但不会改变 Antigravity IDE 本体版本）。

### 3.6 会话上下文用量查看与自动压缩阈值

- **Antigravity IDE 内置 Context Usage Indicator**：实际会话界面（由 `agy --hub` 提供的 Web UI）支持 `contextUsageIndicatorEnabled` 设置。在 Antigravity 设置 → `Appearance` → 展开 `Advanced` → 打开 `Context Usage Indicator`（或在 `~/.gemini/config/config.json` 的 `userSettings` 中写入 `"contextUsageIndicatorEnabled": true`）。当前 `~/.gemini/config/config.json` 的 `userSettings.contextUsageIndicatorEnabled` 已为 `true`（2026-12-27 01:07 由 IDE 同步写入）；若界面未显示圆环，重载窗口即可。开启后输入框工具栏会出现圆环图标（`data-testid="context-usage-indicator"`），点击展开面板（`data-testid="context-usage-popover"`）显示已用百分比、`used/max tokens`、指令与对话 token 等；使用率达到 `>= 80%` 时圆环变为警告色，压缩后会提示 `compactedSinceLastCall`。
- **`agy` CLI TUI**：内置 `/context`（`Visualize current context usage`，包含容量与自动压缩阈值）与 `/usage`（会话上下文用量、累计 token 数、账号配额）。
- **模型选择器**：可在模型菜单的 `Context window` 子菜单查看/选择当前模型支持的上下文窗口档位。
- **自动压缩阈值（对应 Claude Code 的 `autoCompactWindow`）**：Antigravity IDE 的 `settings.json` / `~/.gemini/config/config.json` 未提供同名持久化配置项。2026-12-28 已在 `~/.local/bin/antigravity-ide` 与 `~/.local/bin/agy` 包装中导出 `AGY_CLI_AUTO_COMPACT_OVERRIDE=588000`，但实测**该环境变量仅对 `agy` CLI/ACP 生效**（`agy` TUI 的 `/context` 显示 `Auto-compact at 588.0k tokens (overridden by AGY_CLI_AUTO_COMPACT_OVERRIDE=588000)`；二进制中仅 `cli/store`、`cli/acp/server`、`cli/backend` 引用它）。**IDE 与 `agy --hub` 的 Web UI 使用 cortex 服务端逻辑，不读取该变量**：其自动压缩阈值由模型的 `maxTokenLimit = maxTokens - max(maxOutputTokens, 40000)` 决定；当前 `deepseek-flash` 为 `1048576 - 393216 = 655360`，Hub 弹窗中的 `655.4K` 即该值。轨迹核实：2026-12-28 07:58 的自动压缩（checkpoint 4）发生在 API 报告输入约 `654.7K`（`inputTokens 583 + cacheReadTokens 654080`）时，而 `588000` 早已配置且进程环境变量中包含该值；此前跨越 588K 后仍继续调用模型，证明 IDE/Hub 未采用 588K。**已决定保持 IDE/Hub 默认压缩阈值（`655360`），不调整模型目录的 `maxTokens` / `maxOutputTokens`**；如需提前压缩可在会话中手动 `/compact`。

### 3.7 会话目录统一（IDE / 桌面 App / CLI / Hub）

- **统一目录**：全部入口共用 `~/.gemini/antigravity/`（即 Antigravity IDE / 桌面 App 默认目录）。CLI 与 `agy --hub` 通过 `~/.local/bin/agy` 包装脚本默认注入内部参数 `--app_data_dir=antigravity` 实现；调用方已显式传入 `--app_data_dir` 时保持原值。
- **数据迁移（2026-12-28）**：将原 CLI 目录 `~/.gemini/antigravity-cli/` 下 `conversations/`（8 个 `.db`）、`brain/`、`annotations/`、`implicit/`、`plugin_data/`、`media_cas/`、`settings.json`、`history.jsonl` 合并到 `~/.gemini/antigravity/`；合并前备份至 `~/.gemini/backups/20261228-0027/antigravity-migration-backup.tar.gz`（`sha256`：`261b950f1d75db3e28958e013cad0610813d61134b2d8c77f7d79be45811b3ca`）。原 `~/.gemini/antigravity-cli/` 暂保留作回滚备份。
- **结果**：合并后 `agy conversations list` 与 Hub 均可列出 `12` 个会话（IDE 原有 4 个 + CLI 原有 8 个，ID 无重叠），手机浏览器通过 Tailscale SSH 访问 Hub 时可续接 IDE 与 CLI 的全部原有对话。IDE 无需修改（其内置 Hub 启动时本来就传 `--app_data_dir=antigravity`）。
- **CLI 会话续接到 IDE**：在命令行通过 `agy` 创建或使用的会话（元数据为 `default-cli-project` 或旧 `app_data_dir`），初始不一定出现在 IDE 左侧 Conversations 列表。需要续接时，在 IDE 中按 `Ctrl+Shift+A`（或命令面板搜 `Antigravity: Search / Pick Conversation`）打开搜索，输入会话标题/内容关键字，选中该会话即可续聊；**续接之后该会话会出现在左侧会话列表中**，后续可直接从列表打开（`source`/`app_data_dir` 也会转为 IDE 侧统一状态）。命令行侧也可用 `agy --conversation <id>` 直接续接。
- **调试会话清理（2026-12-28）**：用 `agy conversations clean` 删除 8 个调试/测试残留会话（7 个 `/tmp` 下 CLI 冒烟测试 + 1 个验证 Hub 时产生的打开失败 browser 子代理会话），保留 5 个有效会话（`config-anti-gravity`、`ai-store-ceph-tutor`、`agy切换模式[原生 第三方]`、`初始化大模型安全工作区并调研开源项目`、`leetcode`）；删除前备份位于 `~/.agents/backups/20261228-0731-conversation-clean/`。
- **风险与约定**：`--app_data_dir` 为未文档化内部参数；共享后避免在 IDE 与 CLI/Hub 同时写入同一对话，并保持 IDE 与 CLI 版本同步更新。若日后使用 `agy remote-control start` 注册 systemd 服务，该服务可能直接调用二进制而不经过包装脚本，需要单独确认参数。dotfiles 包装脚本模板已同步推送（`~/build-my-ubuntu` 提交 `a1f1000`）。

### 3.8 跨工具配置差异与 Antigravity 适配

> 以下为 Claude Code 与 Antigravity 配置体系差异的调研记录；`ai-store/exercise` 的项目级适配已于 2026-12-27 完成（见第 3.8.3 节）。涉及 `~/.gemini/config/` 等用户级配置的变更，须按 `~/.agents/AGENTS.md` 第 2 节先获得用户批准。

#### 3.8.1 通用标准与 Antigravity 发现路径

- **跨工具事实标准**：
  - 项目级指令：`AGENTS.md`（Codex 原生，Cursor、GitHub Copilot、Gemini CLI、Antigravity 等兼容；Claude Code 仍以 `CLAUDE.md` 为主，通常通过 `@AGENTS.md` 导入或软链兼容）。
  - 技能：`skills/<name>/SKILL.md`（frontmatter 含 `name` 与 `description`；Claude Code、Codex、Antigravity、Gemini CLI 基本同构，可整份复制）。
  - MCP：服务端协议统一；客户端以 `mcpServers` 配置为主，Antigravity 仅支持 Stdio 与 Streamable HTTP，不支持旧版 HTTP+SSE。
  - 子代理：`agents/<name>.md` 结构接近，但工具名与 frontmatter 字段需要映射。
- **Antigravity 自动发现路径**：
  - 项目/目录级规则：`GEMINI.md`、`AGENTS.md`、`.agents/rules/*.md`、`.agents/rules.json`；从当前工作目录向上走到仓库根（`.git` 所在目录）逐层加载。
  - 工作区自有定制根：`.agents/`（也识别 `.agent/`、`_agents/`、`_agent/`）。
  - 技能：`.agents/skills/<name>/SKILL.md`、`.agents/skills.json`（按需渐进披露，仅 `name`/`description` 常驻上下文）。
  - 全局配置：`~/.gemini/config/`。
  - **不会自动发现**：`.claude/CLAUDE.md`、`.claude/output-styles/`、`.claude/settings.json`。

#### 3.8.2 差异与注意点

| 维度 | Claude Code | Antigravity | 通用做法与注意点 |
| --- | --- | --- | --- |
| 项目级指令 | `CLAUDE.md`（支持 `@import`） | `GEMINI.md`、`AGENTS.md`、`.agents/rules/*.md` | 内容优先放 `AGENTS.md` 作 SSOT；`CLAUDE.md` 用 `@AGENTS.md` 导入或软链 |
| 输出风格（Output Styles） | `.claude/output-styles/*.md` + `settings.json` 的 `outputStyle` | 无原生对应机制 | 改写为技能 `.agents/skills/<name>/SKILL.md` 按需触发，或改写为规则 `.agents/rules/*.md` 常驻 |
| 规则触发与优先级 | `CLAUDE.md` 层级加载 | 支持 `always_on`、`model_decision`、`glob`、`manual`；按解析后路径去重 | 优先级：工作区项目 > 声明配置 > 全局 `~/.gemini/config/` > 内置 > 全局声明配置；单规则文件上限 `24 KB`，常驻与全局规则共享 `20,000` tokens 预算，超预算降级为文件路径指针 |
| 技能（Skills） | `SKILL.md` 可缺 frontmatter 或 `name` | 必须有 frontmatter，`name` 与目录名一致且 `description` 非空 | 编写跨工具技能时补齐 frontmatter |
| 斜杠命令 / 提示词 | `~/.claude/commands/*.md` | 无独立斜杠命令目录，统一视作技能 | 迁移时转为 `skills/<name>/SKILL.md`，替换 `$ARGUMENTS`、`$1`、`{{args}}` |
| 子代理 | `agents/*.md`（`Read`、`Bash`、`Edit` 等工具名） | `agents/*.md`（`read_file`、`run_command`、`edit_file` 等） | 工具授权需映射；省略 `tools` 仅得少量只读默认工具；丢弃 `model`、`color`；重名需加前缀 |
| MCP 配置 | `mcpServers`，支持 SSE | `command`、`args`、`env`、`cwd`、`url`、`headers`、`disabled`、`variables`；不支持旧版 HTTP+SSE | 旧 SSE 用 `npx -y mcp-remote <url>` 走 stdio 桥接；插件内 `mcp_config.json` 不展开 OS 环境变量，敏感值用 `variables` 声明 `${X}` 占位符 |
| Hooks / 权限 | `Stop`、`UserPromptSubmit` 等；`permissions` 基于 `Bash`、`Edit` 等工具名 | `Stop`、`PreInvocation` 等；权限体系不同 | hooks 同步执行且 stdout 需输出 `{}`；权限配置无法直接套用，需按工具重写或跳过；Auto 模式权限与运行风格观察见第 3.8.4 节 |
| Cursor 规则 | 不适用 | `.agents/rules/*.md` 支持 `trigger` | `.cursor/rules/*.mdc` 映射：`alwaysApply: true` -> `always_on`；非空 `globs` -> `glob`（逗号分隔，相对路径加 `**/` 前缀）；`description` -> `model_decision`；否则 `manual` |
| 全局迁移工具 | — | 内置 `migrate-agent-settings` 技能 | 可将 Claude Code、Codex、Cursor、Gemini CLI 的 MCP、技能、命令、子代理、指令迁入 `~/.gemini/config/plugins/<name>/`；不迁移 Claude hooks、permissions 与旧插件目录；不改动原工具文件 |

#### 3.8.3 当前仓库（ai-store/exercise）处理状态

- [x] 2026-12-27：已创建 `ai-store/exercise/AGENTS.md`（复制原 `.claude/CLAUDE.md` 正文作为项目级规则 SSOT），并将 `exercise/.claude/CLAUDE.md` 改为 `@../AGENTS.md` 导入（相对 `.claude/` 解析），同时兼容 Claude Code、Antigravity 与 Codex。
- [x] 2026-12-27：已在工作区根 `/home/archer/code/idea/ai-store/` 创建相对软链 `AGENTS.md -> exercise/AGENTS.md` 与 `.agents -> exercise/.agents`（与已有 `.claude -> exercise/.claude` 一致），确保从 `ai-store` 根打开时 Antigravity 可自动发现。
- [x] 2026-12-27：已将 Ceph Tutor 输出风格迁移为项目级技能 `ai-store/exercise/.agents/skills/ceph-tutor/SKILL.md`（frontmatter 调整为 `name: ceph-tutor` 与触发用 `description`，移除 `keep-coding-instructions`，保留未提交的两处内容修订并修正相对链接为 `../../../ceph-learner-model/README.md`）；删除 `exercise/.claude/output-styles/`，移除 `exercise/.claude/settings.json` 的 `outputStyle` 字段，并加软链 `exercise/.claude/skills -> ../.agents/skills` 供 Claude Code 复用同一技能。
- [x] 2026-12-27：已同步更新 `exercise/notes/03-自适应学习理论.md`（第 5、157 行）与 `exercise/ceph-learner-model/README.md`（第 4 行）中对旧 `ceph-tutor.md` 的引用，全部指向新技能路径。
- [x] 2026-12-27：已将跨工具全局规则、共享脚本与 Antigravity 配置纳入 `~/build-my-ubuntu/dotfiles/MAPPING.md`（见第 2.3 节与第 8.5 节）；`ai-store/exercise` 的项目级规则保持项目仓库内 SSOT，不进入个人 dotfiles。

#### 3.8.4 Auto 模式权限与运行风格观察（2026-12-28）

- **现象**：Antigravity 在 Auto 模式下修改工作区外文件（例如 `/home/archer/.local/bin/` 下的脚本）会弹出 `Allow write access to this path?` 请求授权；同类小任务在 Claude Code Auto 模式下常直接修改。两边使用同一模型（DeepSeek V4.1 Flash）时，Antigravity 通常更慢、更谨慎，执行结果质量大致相当甚至略稳。
- **Antigravity 配置依据**：`~/.gemini/config/config.json` 中 `permissionPreset` 为 `AGENT_PERMISSION_PRESET_AUTO`、`autoExecutionPolicy` 为 `CASCADE_COMMANDS_AUTO_EXECUTION_AUTO`、`enableTerminalSandbox` 为 `true`，但 `nonWorkspaceFileAccessPolicy` 为 `AGENT_SETTING_POLICY_ASK`（工作区外路径一律询问）。当前 `agy` 仅通过 `--add-dir` 纳入打开的工作区，因此工作区外路径在 Auto 下仍会触发授权，属于确定性的路径策略，而非模型行为差异。
- **Claude Code 侧对照**：Claude Code 的 Auto 模式偏向权限分类器结合上下文与信任边界判断（`~/.claude.json` 中可见 `autoModeClassifierBillingNoticeAcknowledgedAt` 等确认状态，以及备份配置中的 `autoMode.environment` / `autoMode.allow`），更倾向按用户指令直接放行，偶尔显得激进；Antigravity 更依赖预设策略、终端沙箱与逐步校验，因此打断和耗时更多，但更稳。
- **取向与未改动项**：用户认可谨慎取向，保留 Antigravity 现有严格的工作区外策略，不做全局放宽。若个别目录需要减少打断，优先使用弹窗的单目录“always allow”或启动时 `--add-dir` 纳入工作区；本次仅记录观察，未修改任何配置。

## 4 已跳过项目及原因

| 来源 | 项目 | 跳过原因 |
| --- | --- | --- |
| `~/.claude.json` | `chrome-devtools` MCP Server（`chrome-devtools-mcp@1.12.0`） | Antigravity 已内置 `browser` 子代理直接驱动 Chrome DevTools；若未来仍需要原始 MCP，可在插件市场按需安装官方插件。 |
| `~/.claude/skills/find-skills/` | `find-skills` Skill（封装 `npx skills` / `skills.sh`） | Antigravity 已内置 Agent Marketplace 检索工具，无需重复迁移第三方技能市场包装器。 |
| `~/.claude/settings.json` | `Notification`（`permission_prompt`）提示音 | Antigravity 无 `permission_prompt` 通知事件；提示音已迁移到 `Stop` 事件，其他告警暂不迁移。 |
| `~/.claude/settings.json` | `SessionStart`（`update-claude-code.sh`、`vscode-claude-ext-user-msg-style.sh`）与 `permissions` | 两个脚本仅针对 Claude Code 自身更新与 VS Code 扩展样式；`permissions.ask` 为 Claude 工具路径语法，与 Antigravity 不兼容。 |
| `~/.claude/settings.json` 与 `~/.claude/providers/` | 多 Provider 切换、`apiKeyHelper`、`~/.local/bin/claude-*` | Antigravity 使用自带账号与模型选择体系，无需迁移 Anthropic 兼容端点。 |
| `~/.claude/plugins/installed_plugins.json` | `superpowers@claude-plugins-official`（7.0.2）、`clangd-lsp@claude-plugins-official`（1.0.0）、禁用的 `ecc@ecc` | 属于 Claude Code 插件目录格式，不可直接拷贝为 Antigravity 插件。 |
| `~/.config/Code/User/settings.json` | `claudeCode.*`、`continue.*`、`github.copilot.*` | 仅对原 VS Code 的 Claude Code / Continue / GitHub Copilot 扩展生效，已剔除。 |
| `~/.config/Code/User/snippets/` | `cpp.json`、`go.json` 代码片段 | 2026-12-27 用户明确表示 snippets 不需要迁移。 |
| `~/.vscode/extensions/` | `Anthropic.claude-code`（2 版本）、`Continue.continue` | 其他 AI 助手扩展，与 Antigravity 自带 Agent 功能重叠，跳过。 |

**关于旧项目失效引用**：`~/.gemini/config/projects/5bc72287-f554-4b77-a0e4-97e38c51f768.json`（旧名 `build-anti-gravity`，指向已不存在的 `/home/archer/software/build-anti-gravity`）以及 `~/.config/Antigravity IDE/User/globalStorage/storage.json` 中的旧工作区 profile 引用均未改动。经评估无修复必要：它只是目录重命名前的历史项目记录，无害且保留它与旧会话的关联；若删改，IDE 运行时还可能覆写 `globalStorage/storage.json`。

## 5 验证与回滚

### 5.1 校验方式与实测结果

1. 校验 `~/.gemini/config/plugins/migrated-settings/plugin.json`、`hooks.json` 与 `extensions.json` 均为合法 JSON（已通过 `python3 -m json.tool` 与 `json.load` 检查）；校验 `~/.config/Antigravity IDE/User/settings.json`（50 项，`update.mode == "default"`）与 `keybindings.json`（5 条）JSONC 解析有效；校验 `~/.gemini/config/config.json`（权限 `0600`）的 `userSettings.autoCheckForUpdates == true` 且 `plugins`、`gateway` 保留完整。
2. 共享 rules 入口核对：`~/.agents/AGENTS.md` 为唯一正文（`5341` 字节，低于 Antigravity 单规则 `24 KB` 限制）；`~/.claude/CLAUDE.md` 仅一行 `@../.agents/AGENTS.md`；`rules/claude.md` 仅含 frontmatter 与 include 行；`bash -n` 校验 4 个共享脚本全部通过。2026-12-27 整机重启后已确认生效（见第 5.1 节第 8 项）。
3. hooks 共享入口契约与隔离测试（2026-12-27）：使用空音频目录模拟 stdin JSON，通过 `hooks.json` 内 commands 调用的入口脚本验证：Claude `Stop` 创建 `claude-...pid` 且不影响 Antigravity；Antigravity `Stop` + `USER_CANCELED` 输出 `{}` 且不创建 PID；Antigravity `Stop` + `NO_TOOL_CALL` 输出 `{}` 并创建 `antigravity-...pid`；Antigravity `PreInvocation` + `invocationNum=1` 保留倒计时、`invocationNum=0` 仅取消 Antigravity PID；Claude `UserPromptSubmit` 仅取消 Claude PID；全部测试通过（`SHARED_HOOK_TESTS_PASSED`）。
4. 设置分叉校验：`python3 tools/check-ide-settings.py --show` 输出 `OK: shared=47 code_only=14 agy_only=2 value_diff=1`，唯一值差异为允许的 `update.mode`（Code `manual` / Antigravity `default`）。
5. 扩展安装与复现：`antigravity-ide --list-extensions --show-versions` 显示 `25` 个扩展，全部来自 Open VSX；`python3 tools/install-extensions.py --dry-run` 识别 IDE 版本 `(1,107,0)` 与 25 个已装扩展并全部跳过；`~/.antigravity-ide/extensions/extensions.json` 可正常解析。
6. dotfiles 同步校验：`python3 ~/build-my-ubuntu/automation/sync-dotfiles.py --dry-run` 覆盖 `43/43` 项；实际 push 生成提交 `0ae17f5` 与 `361cfec`；`--apply --dry-run` 输出 `应用 0 / 已一致 43 / 冲突 0 / 缺失 0`，验证 `__HOME__` 模板化与双向一致性。
7. 在 Antigravity IDE 中人工确认 `Sarasa Mono SC` 字体、终端 `Ctrl+C`/`Ctrl+V`、自动保存、窗口菜单栏 Alt+Tab 行为与回复结束提示音生效。
8. **整机重启后实测（2026-12-27）**：
   - **自动更新**：`~/.config/Antigravity IDE/logs/20261227T055252/main.log` 显示 `05:52:52` 启动、`05:53:22` 执行 `update#setState checking for updates` 随后回到 `idle`（无新版本）；`config.json` 的 `userSettings.autoCheckForUpdates` 仍为 `true` 且权限 `0600`。
   - **本地网关**：`router.py` 进程运行中，`http://127.0.0.1:18765/health` 返回 `{"status": "ok"}`；当次会话日志记录 `Making Gateway streaming request to: http://127.0.0.1:18765/v1/chat/completions`。
   - **扩展加载**：`antigravity-ide --list-extensions --show-versions` 统计 `37` 个扩展，IDE 日志可见第三方扩展（如 Comment Translate）加载记录。
   - **Antigravity hook**：当次会话日志出现 `user_prompt_submit_hooks_latency_ms:7`，表明 `PreInvocation` 已调用共享 `agent-prompt-hook.sh`。
   - **配置一致性与用户确认**：`tools/check-ide-settings.py` 仍返回 `OK: shared=52 code_only=9 value_diff=1`；`sync-dotfiles.py --apply --dry-run` 输出 `43` 项一致、`0` 冲突；用户现场确认提示音、全局规则与界面效果正常。（当时结果；2026-12-28 扩展调整后的当前校验见第 10 项。）
9. **统一会话目录实测（2026-12-28）**：
   - 隔离副本与正式合并后，`~/.local/bin/agy conversations list` 均列出 `12` 个会话（4 个 IDE 会话 + 8 个 CLI 会话，原 ID 无重叠）；显式传入 `--app_data_dir=antigravity-cli` 时仍可列出旧目录 8 个会话。
   - `~/.local/bin/agy --hub --hub-port 4499` 正常启动，输出 `Server version: 2.43.0`、`CLI version: 1.6.4`，使用 `~/.gemini/antigravity/` 目录。
10. **扩展来源审计与替换实测（2026-12-28）**：
   - 卸载 8 个非 Open VSX 扩展（含触发许可报错的 `ms-vscode.cpptools` 与 `ms-vscode.cpp-devtools`），清理残留目录；安装 `detachhead.basedpyright@1.40.3`、`llvm-vs-code-extensions.vscode-clangd@0.6.0`、`vadimcn.vscode-lldb@1.12.3`，并补回被扩展包卸载连带移除的 `ms-vscode.cmake-tools@1.25.10` 与 `ms-vscode.cpptools-themes@2.0.0`。
   - `antigravity-ide --list-extensions --show-versions` 显示 `32` 个扩展，全部来自 Open VSX；`extensions.json` 的 `excluded_non_marketplace` 8 项均未安装。
   - `python3 tools/install-extensions.py --dry-run` 识别 IDE `(1, 107, 0)`、32 个已装扩展全部跳过，无排除扩展告警；`py_compile` 通过。
   - `python3 tools/check-ide-settings.py --show` 输出 `OK: shared=47 code_only=14 agy_only=2 value_diff=1`；Antigravity `settings.json` 为 50 项。

### 5.2 回滚与管理

- **停用或卸载协作规则与 hooks 插件**：在 Antigravity 中关闭 `[migrated-settings](customization://migrated-settings)` 开关，或将 `~/.gemini/config/config.json` 的 `plugins.migrated-settings.enabled` 设为 `false`，或直接删除 `~/.gemini/config/plugins/migrated-settings/`（`rules/claude.md` 与 `hooks.json` 随插件一起启停）。
- **仅停用 hooks 而保留协作规则**：将 `~/.gemini/config/plugins/migrated-settings/hooks.json` 中对应 hook 条目的 `enabled` 改为 `false`（或临时移走 `hooks.json`）。
- **回滚 IDE 设置与快捷键**：删除 `~/.config/Antigravity IDE/User/settings.json` 或 `keybindings.json` 即可恢复默认值（迁移前该目录下不存在这两个文件）；如需恢复手动更新，将 `update.mode` 改回 `"manual"` 并在 `~/.gemini/config/config.json` 移除 `userSettings.autoCheckForUpdates`。
- **回滚共享规则与脚本（SSOT 收口）**：从 `~/.agents/backups/20261227-0536/` 恢复 `claude-CLAUDE.md` -> `~/.claude/CLAUDE.md`、`migrated-rules-claude.md` -> `~/.gemini/config/plugins/migrated-settings/rules/claude.md`、`claude-settings.json` -> `~/.claude/settings.json`、`migrated-hooks.json` -> `~/.gemini/config/plugins/migrated-settings/hooks.json`；先移除 `~/.claude/scripts/{play-random-sound.sh,cache-ttl-reminder.py}` 兼容软链，将备份的 `play-random-sound.sh`、`cache-ttl-reminder.py` 复制回 `~/.claude/scripts/`，再移除 `~/.agents/` 下的共享目录即可完全还原迁移前状态。回滚 dotfiles 可 revert `~/build-my-ubuntu` 的 `0ae17f5` 与 `361cfec` 两个提交。
- **Claude Code 侧现状与回滚**：`~/.claude/CLAUDE.md` 已改为 `@../.agents/AGENTS.md`；`~/.claude/settings.json` 的 hooks 已改为调用共享入口；`~/.claude/scripts/play-random-sound.sh` 与 `cache-ttl-reminder.py` 已迁至 `~/.agents/scripts/`，原路径保留兼容软链；`cache-ttl-reminder.py` 仅新增向后兼容的 `CACHE_TTL_REMINDER_PID_FILE`。回滚见上一条备份说明。
- **扩展回滚**：可按需用 `antigravity-ide --uninstall-extension <ext-id>` 卸载，或直接管理 `~/.antigravity-ide/extensions/`；`tools/install-extensions.py` 仅跳过已装扩展，不执行卸载。卸载/安装前注册表与设置备份位于 `~/.agents/backups/20261228-extension-audit/`；被移除的微软专有扩展只能在 VS Code 中使用，不建议重新侧载到 Antigravity（会再次触发许可限制）。
- **回滚统一会话目录**：移除 `~/.local/bin/agy` 中 `--app_data_dir=antigravity` 默认注入逻辑（恢复为修改前版本或 revert dotfiles 对应提交），再删除从 CLI 合并进 `~/.gemini/antigravity/` 的 8 个会话文件与对应 `brain/` 目录即可回到双目录状态；完整备份位于 `~/.gemini/backups/20261228-0027/antigravity-migration-backup.tar.gz`，可解压恢复 `antigravity` 与 `antigravity-cli` 两个目录（恢复前先关闭 IDE 与 CLI）。
- **回滚文档收口**：如需恢复文档到工作区，可将 `~/build-my-ubuntu/antigravity/` 中的对应文档复制回 `~/software/config-anti-gravity/` 并移除软链接；`chore-docs/config-anti-gravity-api.md` 历史副本可由版本控制或备份恢复。

## 6 后续事项与遗留提醒

### 6.1 其他后续可选事项

1. [已完成 2026-12-27] dotfiles 映射已覆盖 Antigravity 设置、迁移插件、共享规则/脚本、网关脚本与配置（详见第 2.3 节）；`~/.gemini/config/config.json` 因动态维护未入库，`~/.local/share/antigravity-router/token` 因敏感不入库。
2. 模型模式切换脚本 `~/.local/bin/antigravity-mode` 仅管理 `~/.gemini/config/config.json` 的 `gateway` 与 `models` 两个顶层键，会保留 `plugins`（含 `migrated-settings`）与 `userSettings`。
3. [已完成 2026-12-27] Claude Code 与 Antigravity 并发使用缓存倒计时已通过共享入口按客户端自动设置 `CACHE_TTL_REMINDER_PID_FILE` 隔离，并随 `agents/scripts/` 纳入 dotfiles。
4. 若需单独调整 Antigravity 会话框字号，当前版本仅支持 `window.zoomLevel`（或单窗口 `Ctrl+=`）整体缩放，可关注后续 Antigravity 版本是否新增会话面板专用字号设置。
5. Antigravity IDE 本体已启用自动检查更新（`update.mode: default` + `userSettings.autoCheckForUpdates: true`），重载窗口或重启后生效；内置 `agy` 与扩展亦自动更新。自动压缩阈值：`AGY_CLI_AUTO_COMPACT_OVERRIDE=588000` 仅在 `agy` CLI/ACP 生效；IDE/Hub 当前按模型 `maxTokenLimit=655360` 自动压缩（详见第 3.6 节）。

### 6.2 遗留提醒

- 已在 2026-12-27 整机重启后验证 `rules/claude.md` include、`hooks.json` 共享入口、自动更新与新扩展加载；后续若修改规则/脚本路径，请同步重载验证。
- `tools/` 与 `extensions.json` 仅存于工作区 `~/software/config-anti-gravity/`（非 Git 仓库）；如需跨机复现扩展，请自行备份该目录或后续并入版本管理。同目录下的记录文档已通过软链接指向 `~/build-my-ubuntu/antigravity/`。
- `~/.gemini/config/config.json` 保持不入 dotfiles；如需跨机同步 IDE 偏好，可通过 `antigravity-mode` 与手动设置恢复。

## 7 变更审计日志

| 日期 | 变更内容 | 关联文件 | 验证状态 |
| --- | --- | --- | --- |
| 2026-12-25 | 工作区目录由 `build-anti-gravity` 重命名为 `config-anti-gravity`；创建 `migrated-settings` 插件并迁移 `~/.claude/CLAUDE.md` 为 `rules/claude.md`；迁移 VS Code 设置与快捷键到 `~/.config/Antigravity IDE/User/` | `~/.gemini/config/plugins/migrated-settings/plugin.json`、`rules/claude.md`、`~/.config/Antigravity IDE/User/settings.json`、`keybindings.json`、迁移记录文档 | JSON/JSONC 解析通过 |
| 2026-12-26 | 用户新增 Antigravity 双模式模型网关方案（当时文档为 `config-anti-gravity-api.md`，现为 `model-gateway.md`）；迁移提示音与缓存提醒 hooks（初版为 `hooks/stop-handler.sh` 与 `hooks/pre-invocation-cancel.sh` 包装脚本） | `model-gateway.md`、`migrated-settings/hooks.json`（初版） | 包装脚本语法与契约测试通过（后续已重构） |
| 2026-12-26 | 核查 Antigravity IDE `1.107.0` 会话框字号实现并记录限制说明 | 本文件第 3.3 节 | 源码检查确认，未修改任何系统文件 |
| 2026-12-27 | hooks 去包装重构：删除 `hooks/` 包装脚本，直接在 `hooks.json` 用内联 sh + `jq` 复用 `~/.claude/scripts/` 原件；同步更新模型方案文档说明 | `migrated-settings/hooks.json`、本文件 | 4 项契约实测通过（见第 5.1 节） |
| 2026-12-27 | 扩展迁移：通过 Open VSX 安装 28 个扩展，打包本机 VS Code 专有扩展为 VSIX 侧载 8 个（含兼容版 `remote-ssh@0.125.2026081318`），共 37 个扩展；跳过 `claude-code` 与 `continue` | `~/.antigravity-ide/extensions/`、`extensions.json`、本文件第 3.4.1 节 | 列表与 `extensions.json` 校验通过 |
| 2026-12-27 | 缓存倒计时状态隔离：为共用 `~/.claude/scripts/cache-ttl-reminder.py` 增加 `CACHE_TTL_REMINDER_PID_FILE` 环境变量；Antigravity `hooks.json` 改用独立 PID 文件 | `~/.claude/scripts/cache-ttl-reminder.py`、`migrated-settings/hooks.json`、本文件第 3.2/5.1 节 | `py_compile` 通过，隔离与 hook 契约测试通过 |
| 2026-12-27 | 审计并记录 IDE 自动更新机制及上下文用量查看方式 | 本文件第 3.5/3.6 节 | 源码/日志核查确认 |
| 2026-12-27 | 经用户批准启用 IDE 本体自动更新：`settings.json` 的 `update.mode` 由 `manual` 改为 `default`；`config.json` 的 `userSettings.autoCheckForUpdates` 设为 `true`（原子写入并保持 `0600`） | `~/.config/Antigravity IDE/User/settings.json`、`~/.gemini/config/config.json`、本文件第 3.5/3.6 节 | JSON/JSONC 解析通过，`config.json` 权限与 `plugins`/`gateway` 保留验证通过 |
| 2026-12-27 | 在后续待办中新增跨工具配置差异与 Antigravity 适配记录（TODO）：汇总 `AGENTS.md`/`SKILL.md`/MCP 通用标准、Antigravity 发现路径与各工具差异，登记 `ai-store/exercise` 项目级规则和 Ceph Tutor 输出风格的待处理项 | 本文件第 3.8 节 | 文档新增，未修改任何系统或工作区配置 |
| 2026-12-27 | 完成 `ai-store/exercise` 项目级跨工具适配：新增 `exercise/AGENTS.md` 与工作区根软链（`AGENTS.md`、`.agents`）；`.claude/CLAUDE.md` 改为 `@../AGENTS.md`；`ceph-tutor` 由 output style 迁移为 `.agents/skills/ceph-tutor/SKILL.md`（加 `.claude/skills` 软链并删除 `output-styles`、清理 `outputStyle` 字段）；更新相关笔记引用 | `ai-store/exercise/AGENTS.md`、`exercise/.agents/skills/ceph-tutor/SKILL.md`、`exercise/.claude/CLAUDE.md`、`exercise/.claude/settings.json`、`ai-store/AGENTS.md`、`ai-store/.agents`、`notes/03-自适应学习理论.md`、`ceph-learner-model/README.md`、本文件第 3.8 节 | JSON、软链与相对链接校验通过 |
| 2026-12-27 | 优雅迁移 P1/P2：全局规则 SSOT 化（创建 `~/.agents/AGENTS.md`，Claude 改为 `@../.agents/AGENTS.md`，Antigravity `rules/claude.md` 改为 include）；共享脚本迁至 `~/.agents/scripts/` 并抽薄 `agent-stop-hook.sh`/`agent-prompt-hook.sh`，两侧 hooks 与 Claude `settings.json` 改调共享入口，`~/.claude/scripts/` 保留兼容软链；改动前备份至 `~/.agents/backups/20261227-0536/` | `~/.agents/AGENTS.md`、`~/.agents/scripts/*`、`~/.claude/CLAUDE.md`、`~/.claude/settings.json`、`migrated-settings/rules/claude.md`、`hooks.json`、本文件第 3.1/3.2/2.2/2.3 节 | `bash -n` 与 hooks 契约/隔离测试通过；`diff` 无规则副本；待重载 Antigravity 确认 include |
| 2026-12-27 | 优雅迁移 P3/P4：新增 IDE 设置差异校验脚本、扩展清单与可复现安装脚本 | `tools/check-ide-settings.py`、`extensions.json`、`tools/install-extensions.py`、本文件第 3.4.2/5.1 节 | 差异校验 `OK`；安装脚本 `--dry-run` 与 `py_compile` 通过 |
| 2026-12-27 | 优雅迁移 P5：`~/build-my-ubuntu` dotfiles 映射收口（共享规则/脚本、Antigravity 设置/插件/网关脚本与配置纳入 `MAPPING.md`；`TEMPLATE_PATHS` 增补 `__HOME__` 占位；移除旧提示音脚本映射与副本）；推送两个提交 | `~/build-my-ubuntu` 提交 `0ae17f5`、`361cfec`、本文件第 2.3/3.8.3/8.5 节 | `--dry-run` 43/43、`--apply --dry-run` 43 项一致 0 冲突 |
| 2026-12-27 | 整机重启后验证并收口文档：确认自动更新检查、本地网关、37 个扩展、`PreInvocation` 共享 hook 与设置一致性生效；在 `~/build-my-ubuntu` 新增 `12-other-agent.md` 记录 Antigravity 安装与配置原则及 SSOT 引用索引（不复制正文），提交 `332194d` | 本文件第 5.1/8.5 节、`~/build-my-ubuntu/12-other-agent.md`、`~/build-my-ubuntu/README.md` | 日志、进程、健康检查、扩展列表、差异校验与用户现场确认通过 |
| 2026-12-28 | 新增远程控制文档，记录本地网关模式下 Remote Control 限制与 `agy --hub` + Tailscale SSH 方案，并在迁移文档与 `12-other-agent.md` 建立引用 | [remote-control.md](remote-control.md)、本文件、`~/build-my-ubuntu/12-other-agent.md` | 文档校验通过；`/tmp` 调研补丁未改动系统配置 |
| 2026-12-28 | 统一会话目录：将 CLI 数据合并进 `~/.gemini/antigravity/`，`~/.local/bin/agy` 包装脚本默认注入 `--app_data_dir=antigravity`，使 IDE/桌面 App/CLI/Hub 共用同一会话历史；更新 dotfiles 模板与 `remote-control.md` | `~/.gemini/antigravity/`、`~/.local/bin/agy`、`~/build-my-ubuntu/dotfiles/user-local/bin/agy`、[remote-control.md](remote-control.md)、本文件第 3.7 节 | `agy conversations list` 列出 12 个会话；`agy --hub` 启动验证通过；备份与回滚路径已记录 |
| 2026-12-28 | 文档收口与重构：将 Antigravity 记录文档统一迁入 `~/build-my-ubuntu/antigravity/`（`README.md` 作为总览、原迁移记录重命名为 `migration.md`、模型方案重命名为 `model-gateway.md`）；工作区仅保留软链接并删除 `~/code/chore-docs/config-anti-gravity-api.md` | `~/build-my-ubuntu/antigravity/*`、`~/build-my-ubuntu/12-other-agent.md`、`~/build-my-ubuntu/README.md`、`~/software/config-anti-gravity/` 软链接 | 软链接与 Markdown 章节编号校验通过 |
| 2026-12-28 | 扩展市场合规审计：确认 `ms-vscode.cpptools` 等 8 个 Open VSX 不存在的微软专有扩展在 Antigravity 中触发许可限制；卸载全部 8 项并清理残留目录，安装 `vscode-clangd`、`vscode-lldb`、`basedpyright` 替代；同步映射并清理 `settings.json` 旧键，简化 `install-extensions.py` 为纯 Open VSX 安装器 | `~/.antigravity-ide/extensions/`、`~/software/config-anti-gravity/extensions.json`、`tools/install-extensions.py`、`tools/check-ide-settings.py`、`~/.config/Antigravity IDE/User/settings.json`、[12-other-agent.md](../12-other-agent.md) | 32 个 Open VSX 扩展与清单一致；`check-ide-settings.py` 通过；`install-extensions.py --dry-run` 通过 |
| 2026-12-28 | 补齐 Antigravity 补全接受键位：在 `keybindings.json` 新增 `Tab` → `acceptSelectedSuggestion`（`editorTextFocus && suggestWidgetVisible && suggestWidgetHasFocusedSuggestion && !inDebugRepl`），保证补全弹窗打开时与 VS Code 一致，并优先于 Antigravity Supercomplete 的 Tab 绑定 | `~/.config/Antigravity IDE/User/keybindings.json`、dotfiles 提交 `d00e53e` | JSONC 解析通过，`sync-dotfiles.py` 同步推送完成 |
| 2026-12-28 | 修复 AI 幽灵文本 `MODEL_TYPE_UNSPECIFIED`：为路由器配置、`antigravity-mode` 生成的 `models.list` 及当前 `~/.gemini/config/config.json` 模型补充 `"modelType": "MODEL_TYPE_CHAT"`；新增 `antigravity-ai-mode`（参数 `agy` / `basic` / `status`，控制 Antigravity `editor.inlineSuggest.enabled`），`use-agy` 只切换 Antigravity、`use-copilot` / `use-continue` 只切换 VS Code，`use-basic` 同时关闭两边 AI 补全 | `~/.config/antigravity-router/config.json`、`~/.local/bin/antigravity-mode`、`~/.local/bin/antigravity-ai-mode`、`~/.archer.bashrc`、`~/.gemini/config/config.json`、`dotfiles/MAPPING.md`、[05-vscode-settings.md](../05-vscode-settings.md) | `agy models` 配置读取通过；`antigravity-ai-mode agy/basic` 临时副本测试与 JSONC 解析通过 |
| 2026-12-28 | 记录 Auto 模式权限与运行风格观察：Antigravity 因 `nonWorkspaceFileAccessPolicy` 为 `AGENT_SETTING_POLICY_ASK` 对工作区外文件询问授权，Claude Code auto 更激进；同模型下 Antigravity 较慢较谨慎、结果质量相当甚至略稳，保留现有严格策略 | 本文件第 3.8.2/3.8.4 节 | 仅文档记录，未修改任何配置 |
| 2026-12-28 | 补齐选中代码送入聊天框快捷键：`keybindings.json` 新增 `Ctrl+Esc` → `antigravity.insertSnippet`（`editorTextFocus && editorHasSelection`），与 VS Code 中 Claude Code 一致，保留原 `Ctrl+L` | `~/.config/Antigravity IDE/User/keybindings.json`、dotfiles `antigravity-ide/keybindings.json`、本文件第 3.3 节 | JSONC 解析通过；已备份至 `~/.agents/backups/20261228-0522-keybindings/` |
| 2026-12-28 | 关闭终端环境贡献重启提醒并实时落盘 bash 历史：Antigravity 与 VS Code `settings.json` 均新增共享键 `terminal.integrated.environmentChangesRelaunch: false`（仅禁止终端未输入数据时被自动重启，**不隐藏** ⚠ 徽标）；`~/.archer.bashrc` 在 `PROMPT_COMMAND` 加入保留 `$?` 的 `_archer_hist_append`（`history -a`），`_archer_susp_off` 仍居末 | `~/.config/Antigravity IDE/User/settings.json`、`~/.config/Code/User/settings.json`、`~/.archer.bashrc`、`dotfiles/{antigravity-ide,vscode}/settings.json`、`dotfiles/user-home/.archer.bashrc`、[04-ubuntu-settings.md](../04-ubuntu-settings.md) | JSONC 解析与 `bash -n` 通过；pty 实测 `false` 后 `$?` 仍为 1、`kill -9` 后历史仍在；dotfiles 44 项一致 |
| 2026-12-28 | 排查并修复手机端 Hub 网页会话状态卡旧/新会话不显示：重启 4400 端口 Hub（PID 124301 → 224688），启动时重新 reconcile 13 个会话；更新 `remote-control.md` 记录原因与重启步骤 | [remote-control.md](remote-control.md) 第 5.4/5.6 节 | 渲染检查页面已显示 `config-anti-gravity`（最新）与 LeetCode 对话；`agy conversations list` 列出 13 个会话 |
| 2026-12-28 | 设置 Antigravity 自动压缩窗口为 58.8 万 tokens：在 `~/.local/bin/antigravity-ide` 与 `~/.local/bin/agy` 包装脚本中导出 `AGY_CLI_AUTO_COMPACT_OVERRIDE=588000`（保留调用方覆盖值） | `~/.local/bin/antigravity-ide`、`~/.local/bin/agy`、dotfiles 副本、本文件第 3.6/6.1 节 | `sh -n` 与包装环境导出测试通过；重启 IDE/Hub 后生效 |
| 2026-12-28 | 核实 58.8 万自动压缩在 IDE/Hub 未生效：确认 `AGY_CLI_AUTO_COMPACT_OVERRIDE=588000` 仅 `agy` CLI/ACP 读取；IDE/Hub 由 cortex `CheckpointConfig.maxTokenLimit = maxTokens - max(maxOutputTokens, 40000)`（当前 `1048576 - 393216 = 655360`）决定，轨迹显示自动压缩在 API 输入约 654.7K 时触发 | 本文件第 3.6/6.1 节、[remote-control.md](remote-control.md) 第 5.1 节 | `agy` TUI `/context` 显示 588.0k override；轨迹 checkpoint 4 在 `654.7K` 输入触发；已确认保持 IDE/Hub 默认阈值，不调整模型目录 |
| 2026-12-28 | 进一步定位手机端 Hub 切回 `config-anti-gravity` 仍看旧内容：独立 Hub 进程在内存中缓存已加载对话 trajectory，不随外部 IDE 写入失效；关闭/切换对话与刷新网页无效，重启 Hub 后确认页面已显示最新对话内容 | [remote-control.md](remote-control.md) 第 5.6 节 | 重启 Hub（PID 243439）后渲染校验包含最新对话与 3cd2a07 等内容 |
| 2026-12-28 | 远程控制收口：新增 `~/.local/bin/agy-hub`（默认重启 4400 Hub 并打印访问链接），`~/.archer.bashrc` 别名改用该脚本，`autostart-dev-apps.sh` 登录自启时调用；重构 `remote-control.md`（置顶日常命令与串行机制，删除 Termux CLI 对话方案） | `~/.local/bin/agy-hub`、`~/.local/bin/autostart-dev-apps.sh`、`~/.archer.bashrc`、`dotfiles/MAPPING.md`、`dotfiles/{user-local/bin/agy-hub,user-local/bin/autostart-dev-apps.sh,user-home/.archer.bashrc}`、[remote-control.md](remote-control.md)、[README.md](README.md) | `sh -n`/`bash -n` 通过；执行 `agy-hub` 重启成功并输出新链接；同步 dotfiles 45 项一致 |
| 2026-12-28 | 清理 8 个调试残留会话（7 个 `/tmp` CLI 冒烟测试 + 1 个失败 browser 子代理），保留 5 个有效会话；在迁移文档第 3.7 节补充「CLI 会话在 IDE 中通过 `Ctrl+Shift+A` 搜索关键字续接并进入列表」的使用说明 | [migration.md](migration.md) 第 3.7 节、`~/.agents/backups/20261228-0731-conversation-clean/` | `agy conversations list` 显示 5 个会话；`2a88f812` 已在 IDE 续接并出现在列表 |
| 2026-12-28 | 解决 Markdown 工作树 diff 无左右联动、无法跳转 diff：在 Antigravity IDE 与 VS Code 的 `workbench.editorAssociations` 均新增 `"git:/**/*.md": "default"`，使 Git `git:` URI 侧解析为默认文本编辑器、回退标准文本 diff 编辑器（保留普通 `*.md` 默认 Markdown Preview） | `~/.config/Antigravity IDE/User/settings.json`、`~/.config/Code/User/settings.json`、dotfiles 两份 settings、`99-TODO.md` | 两份设置 JSONC 解析通过；`check-ide-settings.py` 无新增共享键漂移 |
| 2026-12-29 | 彻底消除 `ms-python.debugpy` 终端 ⚠“重新启动终端”提示（保留 IDE UI 调试、仅不用 CLI `debugpy` 调试）：在 Antigravity IDE 与 VS Code 的 debugpy 2026.6.0 `dist/extension.js` 中移除 `registerNoConfigDebug` 调用（不再注入 `PYDEVD_DISABLE_FILE_VALIDATION`/`VSCODE_DEBUGPY_ADAPTER_ENDPOINTS`/`BUNDLED_DEBUGPY_PATH`/`PATH` 供终端 CLI 调试）；原文件备份为 `extension.js.bak-20261229-115547`；注意扩展自动更新后需重新应用 | `~/.antigravity-ide/extensions/ms-python.debugpy-2026.6.0-linux-x64/dist/extension.js`、`~/.vscode/extensions/ms-python.debugpy-2026.6.0-linux-x64/dist/extension.js`、[04-ubuntu-settings.md](../04-ubuntu-settings.md) 第 2.5 节 | `node --check` 语法通过；目标调用已移除，环境变量无其他引用 |
| 2026-12-30 | 精简本地路由器为纯 DeepSeek 配置并拆分两个 Flash 槽位：移除 `providers.gemini` 与全部 Gemini 模型；保留 `deepseek-flash` 为日常主力，新增 `deepseek-flagship` 作为旗舰占位（二者 `upstreamModel` 均为 `deepseek-flash`）；启动包装在本地网关模式下导出 `AGY_LLM_GATEWAY_TIER_FLASH_LITE` / `AGY_LLM_GATEWAY_TIER_FLASH` / `AGY_LLM_GATEWAY_TIER_PRO` 映射，更新 `model-gateway.md` 与 `README.md` | `~/.config/antigravity-router/config.json`、`dotfiles/antigravity-router/config.json`、`~/.gemini/config/config.json`、`~/.local/bin/agy`、`~/.local/bin/antigravity-ide`、dotfiles 两份启动包装、[model-gateway.md](model-gateway.md)、[README.md](README.md) | `antigravity-mode status` 与 `/v1/models` 均显示 2 个模型；`deepseek-flagship` 冒烟请求 200；隔离 Hub 返回 `tieredModelIds` 映射正确；`sh -n` 通过 |
| 2026-12-30 | 用户将旗舰占位槽位命名为 `deepseek-pro`（显示名 `DeepSeek V4.1 pro`，`upstreamModel` 暂仍为 `deepseek-flash`，后续只需改该行）；启动包装与文档同步把 `AGY_LLM_GATEWAY_TIER_PRO` 映射从 `deepseek-flagship` 改为 `deepseek-pro`，并重新执行 `antigravity-mode gateway` 同步模型列表 | `~/.config/antigravity-router/config.json`、`dotfiles/antigravity-router/config.json`、`~/.gemini/config/config.json`、`~/.local/bin/agy`、`~/.local/bin/antigravity-ide`、dotfiles 两份启动包装、[model-gateway.md](model-gateway.md) | `antigravity-mode status` 与 `/v1/models` 显示 `deepseek-flash, deepseek-pro`；隔离 Hub 返回 `tieredModelIds.pro=["deepseek-pro"]`；`sh -n` 通过 |

| 2026-12-30 | 新增 AI 提醒声音总开关：`~/.local/bin/ai-notify`（`on/off/status/toggle`，状态文件 `${XDG_STATE_HOME:-$HOME/.local/state}/ai-notify/state`），`~/.agents/scripts/play-random-sound.sh` 与 `cache-ttl-reminder.py` 在入口检查开关；`off` 时静默退出/不启动倒计时，并取消所有客户端待触发的缓存倒计时 | `~/.local/bin/ai-notify`、`~/.agents/scripts/play-random-sound.sh`、`~/.agents/scripts/cache-ttl-reminder.py`、`dotfiles/MAPPING.md`、[../00-claude-config.md](../00-claude-config.md)、本文件第 3.2 节 | `bash -n`/`python3 -m py_compile` 通过；隔离状态目录验证 on/off/status/toggle、脚本静音与倒计时取消 |
| 2026-12-30 | `ai-notify` 增加提醒音量档位：`volume [mute|low|mid|high]`（或直接 `mute|low|mid|high`）对应 0%/20%/50%/100%，档位写入 `${XDG_STATE_HOME:-$HOME/.local/state}/ai-notify/volume`（默认 `high`）；两个共享发声脚本通过 `pw-play --volume` 仅调播放流音量，`mute` 等同静音并跳过/取消倒计时，不修改系统音量 | `~/.local/bin/ai-notify`、`~/.agents/scripts/play-random-sound.sh`、`~/.agents/scripts/cache-ttl-reminder.py`、`dotfiles/MAPPING.md`、[../00-claude-config.md](../00-claude-config.md)、本文件第 3.2 节 | `bash -n`/`py_compile` 通过；隔离状态目录验证默认 high、各档位传给 `pw-play --volume` 0.20/0.50/1.00、mute 静音与倒计时跳过/取消、off 优先级及非法档位拒绝 |
| 2026-12-31 | 按用户要求卸载 Antigravity 与 VS Code 中全部 Java 相关扩展（`redhat.java` 与 `vscjava.vscode-{gradle,java-debug,java-dependency,java-pack,java-test,maven}`）；同步更新 `extensions.json`、VS Code 扩展清单与文档记录 | `~/.antigravity-ide/extensions/`、`~/.vscode/extensions/`、`~/software/config-anti-gravity/extensions.json`、`~/build-my-ubuntu/automation/packages/vscode-extensions.txt`、本文件第 3.4/5.1 节、[05-vscode-settings.md](../05-vscode-settings.md) 第 14 节 | `antigravity-ide --list-extensions` 25 个、`code --list-extensions` 32 个（含 `continue.continue`），均无 Java 相关扩展；`install-extensions.py --dry-run` 通过 |

## 8 迁移方案与决策记录（历史）

> 本节记录 2026-12-27 的原始方案与决策；其中微软专有侧载扩展部分已于 2026-12-28 废止（见第 3.4.1 节与第 7 节审计日志）。

### 8.1 背景与参考实践

- **参考提交**：`/home/archer/code/idea/ai-store/exercise` 最新提交 `96a4251`（`配置：项目级规则与 Ceph Tutor 技能通用化改造（AGENTS.md + .agents/skills）`）。
- **该提交的核心思路**：规则正文收敛到工具无关的 `AGENTS.md`，Claude 侧仅保留一行 `@../AGENTS.md` 导入；原 output style 改写为标准技能 `.agents/skills/ceph-tutor/SKILL.md`，并通过 `.claude/skills -> ../.agents/skills` 软链供两个工具共享；工作区根补 `AGENTS.md` 与 `.agents` 软链以便上层目录发现；全程只有一份正文，不做多工具复制和机械同步。
- **原有全局迁移的粗放点**：
  1. 全局规则在 `~/.claude/CLAUDE.md` 与 `migrated-settings/rules/claude.md` 存在两份副本，且已经出现内容漂移（标题、Antigravity 审批与措辞调整不同步）。
  2. hooks 的入口逻辑在 `hooks.json` 中内联，共享脚本仍寄居 `~/.claude/scripts/`，且为隔离状态原地改动了共用脚本。
  3. IDE 设置整份复制到 `~/.config/Antigravity IDE/User/settings.json`，已与 VS Code 分叉（如 `update.mode`）。
  4. 扩展安装缺少可复现清单与脚本；专有扩展采用临时 VSIX 侧载，版本锁定与自动更新口径不明确。
  5. 跨工具复用结构弱，且 `~/build-my-ubuntu/dotfiles/MAPPING.md` 尚未覆盖 Antigravity 相关配置。

### 8.2 分项改造方案

#### 8.2.1 全局规则 SSOT 化

- **候选路径**：`~/.agents/AGENTS.md`（或 `~/.config/agents/AGENTS.md`，待确认），存放全局协作规则唯一正文。
- **Claude Code 兼容**：将 `~/.claude/CLAUDE.md` 改为 `@~/.agents/AGENTS.md` 或相对路径导入（先确认 Claude Code 对 `~`/绝对/相对路径的解析支持与基线备份）。
- **Antigravity 兼容**：`~/.gemini/config/plugins/migrated-settings/rules/claude.md` 改为仅含 frontmatter（`trigger: always_on`）与 `@[AGENTS](...)` include，或采用软链方案（需先验证 Antigravity 规则文件对 `@[label](path)` include 与软链的加载行为；单规则仍受 24 KB 与全局 20000 tokens 预算约束）。
- **冲突消解**：合并当前两份文本差异（Antigravity 审批范围扩展、措辞差异等），确定唯一正文；历史两份不再各自演化。
- **验证**：两工具分别新建会话确认规则已加载，且 `diff` 无第二份正文。

#### 8.2.2 hooks 与共享脚本归位

- **共享目录候选**：`~/.local/share/agent-hooks/` 或 `~/.agents/scripts/`（待确认）。
- **脚本迁移**：
  - `play-random-sound.sh`、`cache-ttl-reminder.py` 从 `~/.claude/scripts/` 移至共享目录；保留原路径兼容软链或经批准后更新双方调用方。
  - 将 `USER_CANCELED` 过滤、`invocationNum == 0` 判定、PID 文件路径隔离等入口逻辑抽为轻量共享脚本或参数，`~/.claude/settings.json` 与 `migrated-settings/hooks.json` 只保留事件到参数的薄适配（Antigravity 侧仍需输出 `{}`）。
- **状态隔离**：保留 `CACHE_TTL_REMINDER_PID_FILE` 机制；统一由薄入口为 Claude（`claude-cache-ttl-reminder.pid`）与 Antigravity（`antigravity-cache-ttl-reminder.pid`）分别传值。
- **验证**：沿用现有 `Stop` / `PreInvocation` 契约与隔离测试，确保两工具互不取消倒计时、Claude 原行为不变。

#### 8.2.3 IDE 设置分层与差异治理

- **共享基础 + 差异覆盖**：明确 `~/.config/Code/User/settings.json` 与 `~/.config/Antigravity IDE/User/settings.json` 的共享键与有意差异键（如 `update.mode`：VS Code `manual`、Antigravity `default`）。
- **方案候选**：
  - 方案 A：`build-my-ubuntu/dotfiles` 维护一份基础配置 + 各 IDE 小补丁/生成脚本，构建时合成到两处；
  - 方案 B：保留两文件，但在工作区维护差异清单与同步校验脚本，避免再次隐式分叉。
- **清理**：评估 Antigravity 无效键（`chat.fontSize`、`chat.editor.fontSize` 等属于 VS Code Copilot Chat）是否保留并加注说明。

#### 8.2.4 扩展清单与可复现安装

- **清单文件**：在工作区新增扩展清单（如 `extensions.md` 或 `extensions.json`），字段包含 ID、来源（Open VSX / VS Code Marketplace / 本地 VSIX）、版本约束/锁定版本、自动更新策略、是否跳过。
- **复现脚本**：将当前一次性安装逻辑固化为脚本（如 `install-extensions.sh`），覆盖 Open VSX 安装、专有扩展 VSIX 打包/侧载与兼容版本选择规则（如 `remote-ssh@0.125.2026081318` 适配 IDE `1.107.0`）。
- **版本治理**：标注 8 个微软专有侧载扩展的升级方式（随 IDE/Marketplace 兼容版本更新）与其余扩展的 Open VSX 自动更新策略。

#### 8.2.5 文档与 dotfiles 映射收口

- **工作区文档**：将本次全局迁移现状更新为 SSOT + 兼容层架构说明，保留审计日志与回滚指引（最终记录文档统一迁入 `~/build-my-ubuntu/antigravity/`）。
- **`~/build-my-ubuntu/dotfiles/MAPPING.md`**：将 Antigravity 设置、插件（或共享规则/脚本）、网关脚本（`~/build-my-ubuntu` 已有或新增）等纳入映射；跨工具规则同步项按待办推进。
- **TODO 收口**：完成第 3.8.3 节中“是否将跨工具规则同步记录到 MAPPING.md”的确认。

### 8.3 实施顺序与验收

| 阶段 | 内容 | 主要产物 | 验收标准 |
| --- | --- | --- | --- |
| P1 | 确认全局规则 SSOT 路径与合并正文，验证 Antigravity include/软链支持 | 共享规则正文、两工具薄入口/软链 | 两工具均加载唯一正文，无副本漂移 |
| P2 | 共享脚本归位与 hooks 入口抽薄 | 共享脚本目录、两侧薄配置 | 现有 hook 契约与 PID 隔离测试全部通过 |
| P3 | IDE 设置分层/差异治理 | 基础配置/生成脚本或差异清单 | 共享项一致、有意差异显式记录，启动无告警 |
| P4 | 扩展清单与复现脚本 | 扩展清单、安装脚本 | 按清单可在 Antigravity 复现 37 个扩展与兼容版本 |
| P5 | 文档与 dotfiles 映射收口 | 迁移记录文档、`MAPPING.md` 更新 | 审计日志完整，跨工具/换机恢复路径清晰 |

### 8.4 已确认决策

1. **全局规则 SSOT**：选 `~/.agents/AGENTS.md`；采用「独立正文 + 两侧薄入口/导入」：Claude 用相对导入 `@../.agents/AGENTS.md`，Antigravity 用规则 include `@[全局协作规则](/home/archer/.agents/AGENTS.md)`，不保留第二份正文。
2. **共享脚本目录**：选 `~/.agents/scripts/`；原 `~/.claude/scripts/` 路径保留兼容软链；入口逻辑抽为 `agent-stop-hook.sh` 与 `agent-prompt-hook.sh`，两侧只传客户端标识与 `--json`。
3. **IDE 设置治理**：选方案 B「双文件 + 差异校验清单脚本」，新增 `tools/check-ide-settings.py`；共享键一致，`update.mode` 作为唯一允许值差异显式登记，VS Code 专属 `claudeCode.*`/`continue.*`/`github.copilot.*` 排除。
4. **微软专有侧载扩展**：接受「锁定引擎兼容版本、按清单复现与手动/随 IDE 升级」策略；Open VSX 扩展继续自动更新；由 `extensions.json` 与 `tools/install-extensions.py` 固化。
5. **Claude 侧同步调整**：已同步将 `~/.claude/settings.json` 的 hooks 切到共享入口、`~/.claude/CLAUDE.md` 改为薄导入，改动前备份在 `~/.agents/backups/20261227-0536/`。

### 8.5 实施完成状态

| 阶段 | 状态 | 实际产物与验证 |
| --- | --- | --- |
| P1 全局规则 SSOT | 已完成（2026-12-27 重启后验证） | `~/.agents/AGENTS.md`、`~/.claude/CLAUDE.md`、`migrated-settings/rules/claude.md`；正文唯一、入口无副本；重启后用户确认规则与 hooks 生效。 |
| P2 共享脚本与 hooks 薄入口 | 已完成 | `~/.agents/scripts/` 4 个脚本、两侧兼容/事件配置；`bash -n` 与契约隔离测试全部通过。 |
| P3 IDE 设置差异治理 | 已完成 | `tools/check-ide-settings.py`；`OK: shared=52 code_only=9 value_diff=1`（允许差异 `update.mode`）。 |
| P4 扩展清单与复现脚本 | 已完成 | `extensions.json`（29 Open VSX + 8 side-loaded + 2 skipped）、`tools/install-extensions.py`；`--dry-run` 识别 37 个已装扩展全部跳过。 |
| P5 文档与 dotfiles 映射收口 | 已完成 | `migration.md` 及同目录文档更新；`~/build-my-ubuntu` 提交 `0ae17f5`、`361cfec`；`sync-dotfiles.py --apply --dry-run` 43 项一致 0 冲突。 |
