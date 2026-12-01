# dotfiles 映射表（SSOT）

本表是 `automation/sync-dotfiles.py` 的**唯一映射来源**：机器路径 → 仓库路径（相对 `dotfiles/`）。
`类型` 为 `file` 时复制单个文件；为 `tree` 时递归镜像整个目录（源端删除的文件也会从仓库副本删除）。
机器路径支持 `~` 展开。**不要增删列**；说明列可自由填写，但不要包含 `|`。

| 类型 | 机器路径 | 仓库路径（相对 dotfiles/） | 说明 |
|---|---|---|---|
| file | ~/.archer.bashrc | user-home/.archer.bashrc | bash 主配置；保留前导点 |
| file | ~/.config/Code/User/settings.json | vscode/settings.json | VSCode 用户设置 |
| file | ~/.config/Code/User/keybindings.json | vscode/keybindings.json | VSCode 快捷键 |
| tree | ~/.config/Code/User/snippets | vscode/snippets | cpp.json / go.json |
| file | ~/.claude/settings.json | claude/settings.json | Claude Code 设置 |
| file | ~/.claude/CLAUDE.md | claude/CLAUDE.md | 全局指令 |
| file | ~/.claude/scripts/play-random-sound.sh | claude/scripts/play-random-sound.sh | 提示音脚本 |
| file | ~/.claude/scripts/update-claude-code.sh | claude/scripts/update-claude-code.sh | 自动更新脚本 |
| tree | ~/.claude/sounds | claude/sounds | 16 个 wav + README |

> 已知缺口：`claude/settings.json` 里的 `apiKeyHelper` 指向 `~/.claude/scripts/deepseek-key`，
> 该 helper 不在本表；恢复时需自行补。`update-claude-code.sh` 依赖的
> `/etc/sudoers.d/claude-code-update` 也不在本表（root 文件）。
