# dotfiles 映射表（SSOT）

本表是 `automation/sync-dotfiles.py` 的**唯一映射来源**：机器路径 → 仓库路径（相对 `dotfiles/`）。
`类型` 为 `file` 时复制单个文件；为 `tree` 时递归镜像整个目录（源端删除的文件也会从仓库副本删除）。
机器路径支持 `~` 展开。**不要增删列**；说明列可自由填写，但不要包含 `|`。

`sync-dotfiles.py --apply` 按本表反向应用（仓库 → 机器）。列在
`TEMPLATE_PATHS` 里的文本文件用 `__HOME__` 占位，应用时替换为当前 `$HOME`。

| 类型 | 机器路径 | 仓库路径（相对 dotfiles/） | 说明 |
|---|---|---|---|
| file | ~/.archer.bashrc | user-home/.archer.bashrc | bash 主配置；保留前导点 |
| file | ~/.gitconfig | user-home/.gitconfig | git 身份与 GitHub 代理 |
| file | ~/.config/Code/User/settings.json | vscode/settings.json | VSCode 用户设置 |
| file | ~/.config/Code/User/keybindings.json | vscode/keybindings.json | VSCode 快捷键 |
| tree | ~/.config/Code/User/snippets | vscode/snippets | cpp.json / go.json |
| file | ~/.config/Antigravity IDE/User/settings.json | antigravity-ide/settings.json | Antigravity IDE 用户设置 |
| file | ~/.config/Antigravity IDE/User/keybindings.json | antigravity-ide/keybindings.json | Antigravity IDE 快捷键 |
| tree | ~/.gemini/config/plugins/migrated-settings | antigravity-plugin/migrated-settings | Antigravity 迁移插件：规则 include 与 hooks |
| file | ~/code/.clang-format | code/.clang-format | C/C++ 格式化样式 |
| file | ~/.config/autostart/autostart-dev-apps.desktop | autostart/autostart-dev-apps.desktop | 开机自启条目 |
| file | ~/.claude/settings.json | claude/settings.json | Claude Code 设置 |
| file | ~/.claude/CLAUDE.md | claude/CLAUDE.md | 全局指令薄入口，引用 ~/.agents/AGENTS.md |
| file | ~/.agents/AGENTS.md | agents/AGENTS.md | 全局协作规则 SSOT；Claude 与 Antigravity 共用正文 |
| file | ~/.agents/scripts/play-random-sound.sh | agents/scripts/play-random-sound.sh | 提示音脚本（受 ai-notify 总开关与音量档位控制） |
| file | ~/.agents/scripts/cache-ttl-reminder.py | agents/scripts/cache-ttl-reminder.py | 缓存 TTL 倒计时提醒脚本（受 ai-notify 总开关与音量档位控制） |
| file | ~/.agents/scripts/agent-stop-hook.sh | agents/scripts/agent-stop-hook.sh | Stop hook 共享入口（提示音与倒计时 start） |
| file | ~/.agents/scripts/agent-prompt-hook.sh | agents/scripts/agent-prompt-hook.sh | 提示词提交/PreInvocation 共享入口（倒计时 cancel） |
| file | ~/.claude/scripts/deepseek-key | claude/scripts/deepseek-key | DeepSeek 密钥 helper；明文文件优先 |
| file | ~/.claude/scripts/set-deepseek-key | claude/scripts/set-deepseek-key | 写入 DeepSeek 明文密钥 |
| file | ~/.claude/scripts/gemini-key | claude/scripts/gemini-key | Gemini 密钥 helper(读 GNOME 钥匙环) |
| file | ~/.claude/scripts/update-claude-code.sh | claude/scripts/update-claude-code.sh | 自动更新脚本 |
| file | ~/.claude/scripts/glm-key | claude/scripts/glm-key | GLM 密钥 helper(读 GNOME 钥匙环) |
| file | ~/.claude/scripts/mimo-key | claude/scripts/mimo-key | MiMo 密钥 helper(读 GNOME 钥匙环) |
| file | ~/.claude/scripts/provider-key | claude/scripts/provider-key | provider 密钥读取公共实现 |
| file | ~/.claude/scripts/set-provider-key | claude/scripts/set-provider-key | 写入 GLM/MiMo 密钥到钥匙环 |
| file | ~/.claude/scripts/claude-vscode-route | claude/scripts/claude-vscode-route | VSCode 会话按原 provider 路由的核心 |
| tree | ~/.claude/providers | claude/providers | provider profile(glm/mimo/deepseek，不含密钥) |
| tree | ~/.claude/sounds | claude/sounds | 16 个 wav + README |
| file | ~/.local/bin/vscode-ai-mode | user-local/bin/vscode-ai-mode | AI 补全开关 |
| file | ~/.local/bin/antigravity-ai-mode | user-local/bin/antigravity-ai-mode | Antigravity 幽灵补全开关 |
| file | ~/.local/bin/ai-notify | user-local/bin/ai-notify | AI 提醒声音总开关与音量档位（on/off/status/toggle/volume） |
| file | ~/.local/bin/autostart-dev-apps.sh | user-local/bin/autostart-dev-apps.sh | 开机自启脚本 |
| tree | ~/.local/share/gnome-shell/extensions/always-show-window-titles@archer.local | gnome-shell-extensions/always-show-window-titles@archer.local | GNOME Shell 概览窗口标题常显与醒目样式扩展 |
| file | ~/.local/bin/input-switch | user-local/bin/input-switch | 输入法切换(org / wechat),含语音键互换 |
| file | ~/.local/bin/claude-glm | user-local/bin/claude-glm | 终端 GLM 启动器 |
| file | ~/.local/bin/claude-mimo | user-local/bin/claude-mimo | 终端 MiMo 启动器 |
| file | ~/.local/bin/claude-ds | user-local/bin/claude-ds | 终端 DeepSeek 启动器 |
| file | ~/.local/bin/claude-glm-vscode | user-local/bin/claude-glm-vscode | VSCode wrapper，新会话默认 GLM |
| file | ~/.local/bin/claude-mimo-vscode | user-local/bin/claude-mimo-vscode | VSCode wrapper，新会话默认 MiMo |
| file | ~/.local/bin/claude-ds-vscode | user-local/bin/claude-ds-vscode | VSCode wrapper，新会话默认 DeepSeek |
| file | ~/.local/bin/antigravity-ide | user-local/bin/antigravity-ide | Antigravity IDE 启动包装（代理与本地网关 Token） |
| file | ~/.local/bin/agy | user-local/bin/agy | agy CLI 启动包装 |
| file | ~/.local/bin/agy-hub | user-local/bin/agy-hub | agy --hub 重启启动器（默认重启并输出访问链接） |
| file | ~/.local/bin/pc-share | user-local/bin/pc-share | 只读文件共享启动器（rclone serve http，监听 127.0.0.1:8080，根目录 ~/code） |
| file | ~/.local/bin/antigravity-mode | user-local/bin/antigravity-mode | Antigravity 模型模式切换 |
| file | ~/.local/bin/antigravity-router | user-local/bin/antigravity-router | 本地统一网关启动包装 |
| file | ~/.config/antigravity-router/config.json | antigravity-router/config.json | 本地统一网关配置 |
| file | ~/.local/share/antigravity-router/router.py | antigravity-router/router.py | 本地统一网关实现 |

> **已知缺口**：`~/.claude/deepseek.key`（明文密钥）与 `~/.local/share/antigravity-router/token`（本地网关 Token）故意不入库，也不在本表；
> `~/.gemini/config/config.json` 由 Antigravity IDE 与 `antigravity-mode` 动态维护，不纳入本表。
> `antigravity-router/config.json`、`user-local/bin/antigravity-*`、`antigravity-plugin/migrated-settings/` 等含绝对 home 路径的文件已列入 `TEMPLATE_PATHS`，入库为 `__HOME__` 占位。
> 新机器由 `setup.sh install` 交互写入。`update-claude-code.sh` 依赖的
> `/etc/sudoers.d/claude-code-update` 是 root 文件，由 `setup.sh install` 创建。
