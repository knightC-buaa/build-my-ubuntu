# build-my-ubuntu —— 这台 Ubuntu 的搭建记录与配置复原

2026-10-12 建立。这里不只是搭建过程的记录：它把从「刚装好、与 Windows 11 双系统」到「开发 + 轻度办公可用」的整套环境，固化成了可复现、可迁移的资产。

## 新电脑？三步开始

> 前提：已装 Ubuntu（脚本在 26.04 验证）。没有 `git` 先 `sudo apt install git`。

```bash
# 1. 克隆仓库（gitee / GitHub 二选一，均为公开仓库，HTTPS 免 SSH key）
git clone https://gitee.com/archer-buaa/build-my-ubuntu.git
# 备选：git clone https://github.com/knightC-buaa/build-my-ubuntu.git
cd build-my-ubuntu

# 2. 先预演：只打印会做什么，不改系统
./automation/setup.sh install --dry-run

# 3. 正式安装：依赖 → FlClash / VS Code / MarkText / Chrome / Claude Code → dotfiles → 扩展/字体/插件/MCP
#   !!!!!      警告 不是新电脑别手欠       !!!!!
#   !!!!!  因为没有经过验证, 不保证稳定性  !!!!!
#   !!!!!     可能破坏老电脑的原有环境     !!!!!
./automation/setup.sh install
```

装完用 `./automation/setup.sh status` 对账。脚本范围外的**人工步骤**（WPS、输入法、微信等）、sudo 细节与回滚见 [automation/README.md](automation/README.md)。

## 仓库包含什么

- **搭建记录**：`00`–`12` 号文档按主题记录安装、配置与踩坑，[99-TODO.md](99-TODO.md) 汇总待办与环境须知。
- **配置同步**：`dotfiles/` 保存本机实际配置，[automation/sync-dotfiles.py](automation/sync-dotfiles.py) 每周日自动同步到 gitee 与 GitHub 双端，也可 `--apply` 反向应用到本机或者其他linux机器(尚未实测)。
- **一键复原**：[automation/setup.sh](automation/setup.sh) 的 `install` 在新机器上完成依赖、软件、dotfiles 与后置配置。

## 文档索引(谁负责什么)

| 文档 | 是什么 | 权威范围(SSOT) |
|---|---|---|
| [automation/README.md](automation/README.md) | dotfiles 同步 + 新机器恢复 | `setup.sh`、同步方向、cron、日志与回滚 |
| **[99-TODO.md](99-TODO.md)** | **入口** —— 待办 + 环境须知 | 还没做的事、环境须知(pip 的 PEP 668、加组后需重启) |
| [00-claude-config.md](00-claude-config.md) | Claude Code 配置重建**记录** | `~/.claude` 的来源、结构与决策依据 |
| [01-chrome-settings.md](01-chrome-settings.md) | Chrome 安装、数据迁移与设置 | **Chrome 的设置:安装、数据迁移、扩展与 Stylus userstyle、网络现状** |
| [02-install-software.md](02-install-software.md) | 软件清单 | **装什么、装了什么、版本、来源与坑** |
| [03-bash-config.md](03-bash-config.md) | bash 配置从 Windows 迁移**记录** | **`~/.archer.bashrc`** 的位置与逐段取舍 |
| [04-ubuntu-settings.md](04-ubuntu-settings.md) | 日常使用设置 | **电源/休眠、终端按键、开机自启、键盘 F 行与 `Fn` 层、风扇(存档)** |
| [05-vscode-settings.md](05-vscode-settings.md) | VS Code:迁移 + 后续全部配置**记录** | **`~/.config/Code`、`~/.continue`、`use-*` 补全切换:来源、逐项适配、快捷键、AI 补全开关** |
| [09-remote-access.md](09-remote-access.md) | 双向远程接入配置记录 | **手机/笔记本→电脑(Tailscale + OpenSSH + tmux 只读围观)、电脑→手机(Termux SSH/公钥/保活/加固)、电脑文件只读共享给手机(rclone + SSH 隧道)与远程值守(定时唤醒):选型、安装、机制、回滚** |
| [11-voice-input.md](11-voice-input.md) | 当前输入法:rime ⇄ 微信拼音 | **`input-switch` 一键切换、万象语法模型、跟 main 记录、vtype-linux 安装注意、个性化配置** |
| [12-other-agent.md](12-other-agent.md) | 其他 AI Agent 配置原则 | **跨工具配置原则、SSOT 引用索引**（Antigravity 专项文档见 `antigravity/README.md`） |
| [antigravity/README.md](antigravity/README.md) | Antigravity 专项文档总览 | **迁移记录、双模式模型网关、远程控制文档地图与常用入口** |
| [dotfiles/MAPPING.md](dotfiles/MAPPING.md) | dotfiles 路径与本机真实映射 | 机器路径 ↔ 仓库路径的 SSOT |

> 原则:每个事实只在一处维护,其他文档**引用**而不复制(见 `~/.claude/CLAUDE.md` 的 SSOT 规则)。

> **本仓库的提交习惯(2026-10-17)**:commit 与 push **同步进行** —— 提交后立刻推到 gitee 与 GitHub(双端),不再逐次确认。
> 机械兜底是 `.git/hooks/post-commit`(自动 push;它**不在版本控制里,重新 clone 后要重建**);
> 单次跳过 `git commit --no-verify`,彻底停用就删掉该文件。偏好背景见 memory `commit-and-push-together`。
> 同一主题的后续内容并进已有文档,不新开文件** —— 只有**新主题**才占用下一个编号。

## 机器一句话

Ubuntu **26.04.1 LTS**(`resolute`)· i5-12490F 6C12T / **30 GB** · **RTX 3060 Ti 8G + 驱动 595.99.02** ·
GNOME + **Wayland** · `/` 201G + `/home` 94G(独立分区)· 与 Windows 11 双系统。
