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
| file | ~/code/.clang-format | code/.clang-format | C/C++ 格式化样式 |
| file | ~/.config/autostart/autostart-dev-apps.desktop | autostart/autostart-dev-apps.desktop | 开机自启条目 |
| file | ~/.claude/settings.json | claude/settings.json | Claude Code 设置 |
| file | ~/.claude/CLAUDE.md | claude/CLAUDE.md | 全局指令 |
| file | ~/.claude/scripts/deepseek-key | claude/scripts/deepseek-key | DeepSeek 密钥 helper；明文文件优先 |
| file | ~/.claude/scripts/set-deepseek-key | claude/scripts/set-deepseek-key | 写入 DeepSeek 明文密钥 |
| file | ~/.claude/scripts/play-random-sound.sh | claude/scripts/play-random-sound.sh | 提示音脚本 |
| file | ~/.claude/scripts/update-claude-code.sh | claude/scripts/update-claude-code.sh | 自动更新脚本 |
| tree | ~/.claude/sounds | claude/sounds | 16 个 wav + README |
| file | ~/.local/bin/vscode-ai-mode | user-local/bin/vscode-ai-mode | AI 补全开关 |
| file | ~/.local/bin/autostart-dev-apps.sh | user-local/bin/autostart-dev-apps.sh | 开机自启脚本 |
| file | ~/.local/bin/input-switch | user-local/bin/input-switch | 输入法切换(org / wechat),含语音键互换 |

> **已知缺口**：`~/.claude/deepseek.key`（明文密钥）故意不入库，也不在本表；
> 新机器由 `setup.sh install` 交互写入。`update-claude-code.sh` 依赖的
> `/etc/sudoers.d/claude-code-update` 是 root 文件，由 `setup.sh install` 创建。
