# 其他 AI Agent 配置

> 本文记录工具无关的配置原则与全局权威来源索引（SSOT），不复制具体配置正文。Antigravity 专项文档总览见 [antigravity/README.md](antigravity/README.md)；本机路径与仓库副本的映射见 [dotfiles/MAPPING.md](dotfiles/MAPPING.md)。

## 1 配置原则与权威来源

### 1.1 权威来源与边界

| 内容 | 权威来源（SSOT） |
| --- | --- |
| Antigravity 文档总览（迁移、模型网关、远程控制） | [antigravity/README.md](antigravity/README.md) |
| Antigravity 安装、迁移、扩展、自动更新、验证与回滚 | [antigravity/migration.md](antigravity/migration.md) |
| Antigravity 双模式模型网关（本地统一网关 / Google 账号） | [antigravity/model-gateway.md](antigravity/model-gateway.md) |
| Antigravity 远程控制（Remote Control）限制与本地网关替代方案 | [antigravity/remote-control.md](antigravity/remote-control.md) |
| 全局协作规则正文 | `~/.agents/AGENTS.md` |
| 共享脚本与 hooks 入口 | `~/.agents/scripts/` |
| Antigravity 插件（规则 include 与 hooks 绑定） | `~/.gemini/config/plugins/migrated-settings/` |
| IDE 设置与快捷键 | `~/.config/Antigravity IDE/User/{settings.json,keybindings.json}` |
| 扩展清单与复现安装 | `~/software/config-anti-gravity/extensions.json`、`~/software/config-anti-gravity/tools/install-extensions.py` |
| dotfiles 同步映射 | [dotfiles/MAPPING.md](dotfiles/MAPPING.md) |

### 1.2 安装与扩展原则

1. Antigravity IDE 与启动包装分离：本体位于 `~/.local/opt/antigravity-ide/`，日常入口为 `~/.local/bin/antigravity-ide` 与 `~/.local/bin/agy`；包装脚本只处理系统代理与本地网关 Token 注入，不复制业务配置。
2. 扩展以 `extensions.json` 为唯一清单，受管扩展全部来自 Antigravity 市场（Open VSX），通过 `antigravity-ide --install-extension` 安装并自动更新。不在 Open VSX 的微软专有扩展不得侧载到 Antigravity（会触发许可限制）：远程开发使用内置 Antigravity Remote 扩展，C/C++ 使用 `vscode-clangd` + `vscode-lldb`，Python 使用 `basedpyright`。
3. 扩展是否已安装以实际安装目录 `~/.antigravity-ide/extensions/` 为准；文档不维护扩展版本明细，清单需要变更时同步更新 `extensions.json`。
4. IDE 本体启用自动检查更新；更新相关设置以实际配置文件为准，不回写到本文档。
5. 会话目录统一为 `~/.gemini/antigravity/`：`~/.local/bin/agy` 包装脚本默认注入 `--app_data_dir=antigravity`，使 IDE、桌面 App、CLI 与 Hub 共用同一会话历史；迁移、风险与回滚细节见 [antigravity/migration.md](antigravity/migration.md) 第 3.7 节。

### 1.3 规则与共享脚本原则

1. 全局规则只保留一份正文 `~/.agents/AGENTS.md`。Claude Code 的 `~/.claude/CLAUDE.md` 与 Antigravity 的 `migrated-settings/rules/claude.md` 都只做薄入口（导入或 include），不复制正文。
2. 项目级规则同理：正文放项目仓库的 `AGENTS.md` 或 `.agents/`，其他工具的入口只做引用；Antigravity 发现路径与差异见 [antigravity/migration.md](antigravity/migration.md) 第 3.8.1 节。
3. 跨工具共享脚本统一放 `~/.agents/scripts/`；`~/.claude/scripts/` 下旧路径仅保留兼容软链，不维护第二份副本。
4. hooks 事件只在两侧配置文件中保留事件到参数的薄适配（客户端标识与 `--json`）；事件语义过滤、客户端 PID 隔离与共享逻辑由 `~/.agents/scripts/agent-stop-hook.sh`、`agent-prompt-hook.sh` 承担。

### 1.4 IDE 设置与模型模式原则

1. IDE 设置采用「双文件 + 差异校验」：VS Code 与 Antigravity 各自维护真实配置文件，共享键必须一致；`update.mode`、VS Code 专属 AI 扩展键（`claudeCode.*`、`continue.*`、`github.copilot.*`）、微软专有扩展键（`C_Cpp.*`、`python.analysis.*`、`remote.SSH.*`）以及 Antigravity 侧开源替代扩展键（`python.languageServer`、`basedpyright.*`）作为有意差异，通过 `~/software/config-anti-gravity/tools/check-ide-settings.py` 校验，不靠隐式同步。
2. 需要新增跨 IDE 设置时，先在实际配置文件落盘并通过差异校验脚本，再决定是否纳入 dotfiles；文档只记录原则，不复制设置正文。
3. 模型模式通过 `~/.local/bin/antigravity-mode` 在本地统一网关与 Google 账号之间切换；本地网关实现与配置见 [antigravity/model-gateway.md](antigravity/model-gateway.md) 及相关脚本。
4. `~/.gemini/config/config.json` 与本地网关 Token 属于动态或敏感状态，不纳入 dotfiles。

### 1.5 变更与恢复原则

1. 改动前先备份，改动后按 [antigravity/migration.md](antigravity/migration.md) 的验证章节核对；涉及用户级配置的改动遵循 `~/.agents/AGENTS.md` 第 2 节审批规则。
2. 可复现资产（清单、校验脚本、安装脚本）与配置路径变化时，同步更新 [antigravity/README.md](antigravity/README.md)、[antigravity/migration.md](antigravity/migration.md)、[dotfiles/MAPPING.md](dotfiles/MAPPING.md) 与本文档中的引用；不把配置正文复制到记录文档。
3. 换机恢复由 `automation/sync-dotfiles.py --apply` 与 `~/software/config-anti-gravity/tools/install-extensions.py` 完成；扩展、网关 Token、凭据与 IDE 动态状态按各自的已知缺口手工处理。
