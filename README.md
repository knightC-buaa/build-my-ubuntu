# build-my-ubuntu —— 这台 Ubuntu 的搭建记录

2026-10-12 建立。记录从「刚装好、与 Windows 11 双系统」到「开发 + 轻度办公可用」的全过程。

## 文档索引(谁负责什么)

| 文档 | 是什么 | 权威范围(SSOT) |
|---|---|---|
| [automation/README.md](automation/README.md) | bash vscode claude 配置每小时同步 | cron 行、同步脚本、日志与回滚 |
| **[99-TODO.md](99-TODO.md)** | **入口** —— 待办 + 环境须知 | 还没做的事、环境须知(pip 的 PEP 668、加组后需重启) |
| [00-claude-config.md](00-claude-config.md) | Claude Code 配置重建**记录** | `~/.claude` 的来源、结构与决策依据 |
| [01-chrome-settings.md](01-chrome-settings.md) | Chrome 安装、数据迁移与设置 | **Chrome 的设置:安装、数据迁移、扩展与 Stylus userstyle、网络现状** |
| [02-install-software.md](02-install-software.md) | 软件清单 | **装什么、装了什么、版本、来源与坑** |
| [03-bash-config.md](03-bash-config.md) | bash 配置从 Windows 迁移**记录** | **`~/.archer.bashrc`** 的位置与逐段取舍 |
| [04-ubuntu-settings.md](04-ubuntu-settings.md) | 日常使用设置 | **电源/休眠、终端按键、开机自启、键盘 F 行与 `Fn` 层、风扇(存档)** |
| [05-vscode-settings.md](05-vscode-settings.md) | VS Code:迁移 + 后续全部配置**记录** | **`~/.config/Code`、`~/.continue`、`use-*` 补全切换:来源、逐项适配、快捷键、AI 补全开关** |
| [09-remote-access.md](09-remote-access.md) | 远程接入配置记录 | **Tailscale + tmux 只读围观:选型、安装、只读机制、回滚** |
| [11-voice-input.md](11-voice-input.md) | 输入法与语音输入记录 | **微信拼音(vtype-linux)+ fcitx5-rime/vinput:选型、安装、热键、云端 ASR、回滚** |
| [dotfiles/MAPPING.md](dotfiles/MAPPING.md) | dotfiles 路径与本机真实映射 | 机器路径 ↔ 仓库路径的 SSOT |

> 原则:每个事实只在一处维护,其他文档**引用**而不复制(见 `~/.claude/CLAUDE.md` 的 SSOT 规则)。

> **本仓库的提交习惯(2026-10-17)**:commit 与 push **同步进行** —— 提交后立刻推到 gitee,不再逐次确认。
> 机械兜底是 `.git/hooks/post-commit`(自动 push;它**不在版本控制里,重新 clone 后要重建**);
> 单次跳过 `git commit --no-verify`,彻底停用就删掉该文件。偏好背景见 memory `commit-and-push-together`。
> 同一主题的后续内容并进已有文档,不新开文件** —— 只有**新主题**才占用下一个编号。

## 机器一句话

Ubuntu **26.04.1 LTS**(`resolute`)· i5-12490F 6C12T / **30 GB** · **RTX 3060 Ti 8G + 驱动 595.99.02** ·
GNOME + **Wayland** · `/` 201G + `/home` 94G(独立分区)· 与 Windows 11 双系统。
