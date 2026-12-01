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
| [07-input-method.md](07-input-method.md) | 输入法**历史记录** | **ibus-rime + 雾凇;2026-10-27 起已被 11 取代,仅留作回滚参考** |
| [09-remote-access.md](09-remote-access.md) | 远程接入配好**记录** | **Tailscale + tmux 只读围观:选型、安装、只读机制、回滚** |
| [11-voice-input.md](11-voice-input.md) | 语音输入配好**记录** | **fcitx5-rime + fcitx5-vinput:选型、安装、热键、云端 ASR、回滚** |
| [dotfiles/MAPPING.md](dotfiles/MAPPING.md) | dotfiles 路径与本机真实映射 | 机器路径 ↔ 仓库路径的 SSOT |

> 原则:每个事实只在一处维护,其他文档**引用**而不复制(见 `~/.claude/CLAUDE.md` 的 SSOT 规则)。

> **本仓库的提交习惯(2026-10-17)**:commit 与 push **同步进行** —— 提交后立刻推到 gitee,不再逐次确认。
> 机械兜底是 `.git/hooks/post-commit`(自动 push;它**不在版本控制里,重新 clone 后要重建**);
> 单次跳过 `git commit --no-verify`,彻底停用就删掉该文件。偏好背景见 memory `commit-and-push-together`。

> **文件名的数字前缀 = 该文档主题在对话中首次产生的时间顺序**(`00` 最早,统一两位),按各会话 transcript 的时间戳排定;
> `99-` 固定留给 TODO(入口),`README.md` 不编号。首次写入时间见 §「文档诞生顺序」。
>
> **2026-10-14 起加一条:同一主题的后续内容并进已有文档,不新开文件** —— 只有**新主题**才占用下一个编号。
> 据此 `6-terminal-keys.md`、`8-window-session-restore.md` 已并入 `04-ubuntu-settings.md`(见「文档诞生顺序」下那条注)。

## 机器一句话

Ubuntu **26.04.1 LTS**(`resolute`)· i5-12490F 6C12T / **30 GB** · **RTX 3060 Ti 8G + 驱动 595.99.02** ·
GNOME + **Wayland** · `/` 201G + `/home` 94G(独立分区)· 与 Windows 11 双系统。

## 贯穿全程的三条约束

1. **Windows 盘只读** —— `/run/media/archer/74EEAF42EEAEFC0C`(C 盘)与 `/run/media/archer/4E5CA2D95CA2BB5B`(D 盘)
   均为 `ro` 挂载。**只读不写,全程未改动**。需要旧资料时就从这里取。
2. **提权走 `pkexec`** —— 本机 `sudo` 是 `sudo-rs`,askpass 不可靠。详见 [02-install-software.md](02-install-software.md) §五。
3. **上外网先看 FlClash 的「播放」按钮** —— 不点它核心不会真正启动,只开「系统代理」「虚拟网卡」两个开关没用。

## 相关记忆

`~/.claude/projects/-home-archer-jobs/memory/` 下:`clash-proxy-setup`、`claude-config-linux`、`sudo-rs-pkexec`。

## 文档诞生顺序

前缀的**依据**:抓三份会话 transcript(`-home-archer-jobs-build-my-ubuntu/` 下 2 份、`-home-archer-jobs/` 下 1 份),
取每份文档**首次被写出的时刻**(本地时间 UTC+8,非文件 mtime)。

| 前缀 | 文档 | 首次写入 | 会话 |
|---|---|---|---|
| — | README.md | 10-12 11:32 | `ce98f1a2` |
| **00** | 00-claude-config.md | **10-12 08:05** | `ce98f1a2` |
| **01** | 01-chrome-settings.md（原 `1-chrome-migration.md`） | 10-12 08:31 | `ce98f1a2` |
| **02** | 02-install-software.md | 10-12 10:44 | `ce98f1a2` |
| **03** | 03-bash-config.md | 10-12 13:01 | `063a3214` |
| **04** | 04-ubuntu-settings.md（原 `4-power-and-fans.md`） | 10-12 13:29 | `063a3214` |
| **05** | 05-vscode-settings.md（原 `5-vscode-migration.md`） | **10-13 00:24** | `74736685` |
| **07** | 07-input-method.md | 10-13 04:02 | `78a9a751` |
| **09** | 09-remote-access.md（原草稿 `8-.md` / `Untitled.md`） | 10-14 23:48 | `285784fb` |
| **11** | 11-voice-input.md | 10-27 14:41 | `e0a8e262` |
| **99** | 99-TODO.md | 10-12 08:15 | `ce98f1a2` |

> **编号变更（2026-10-14）**：`6` 与 `8` 曾各自独立成文（`6-terminal-keys.md` 10-13 02:24 / `74736685`；
> `8-window-session-restore.md` 10-14 01:34 / `64b70dfd`），已按上面新加的那条规矩**并入 4 号**。
> **这两个编号作废、不再复用**；内容去向见 [04-ubuntu-settings.md](04-ubuntu-settings.md) §附。

> **2026-10-15 补记**：下一个新主题(远程接入)占用了 **`9`**。它起草时曾被随手命名为 `8-.md` ——
> 那与上面作废的 `8-window-session-restore.md` **没有任何关系**,只是编号撞车。
> 已按规矩定名为 [09-remote-access.md](09-remote-access.md);**`8` 仍然作废**。

> **2026-10-16 改名**：`5-vscode-migration.md` → [05-vscode-settings.md](05-vscode-settings.md)。
> 该文早已从「迁移记录」扩为**本机 VS Code 全部内容的归属文档**(迁移 + AI 补全开关 + 快捷键),
> 旧名里的 "migration" 会误导。**编号 `5` 不变**;引用它的地方已同步(shell 配置、`settings.json`、
> `keybindings.json`、99-TODO、4 号)。

> **2026-10-17 补记**：一份写在 **leetcode 工作区**里的取证文档(`.vscode/f5-debug-issue.md`,起因是 VS Code 里按 F5 起不了调试)
> 并入了 [04-ubuntu-settings.md](04-ubuntu-settings.md) **§六** —— 根因查清后落在**本机内核键盘驱动**(`hid_apple` 把 F 行改写成多媒体键),
> 属本机设置。它**不占编号**:编号是给「本目录内新主题」的,这份是外部来客;并入后**原文件已删除**。

> **2026-11-16 改名**：`1-chrome-migration.md` → [01-chrome-settings.md](01-chrome-settings.md)。
> 内容已从「安装与迁移」扩到 **Chrome 全部设置**,新增 §7 Stylus 代码块字体覆盖;旧名兜不住。
> **编号 `1` 不变**;引用它的地方已同步(2 号、本文件索引与诞生顺序表)。

> **2026-12-01 编号统一为两位**：`0-`…`9-` 改为 `00-`…`09-`，仓库内外的引用已同步。
> `10-newelle.md` 已删除（Newelle 已卸载，git 历史可查），**编号 `10` 作废、不再复用**。

> 本目录成立于 **10-12 08:05**。最早那份是 `claude-config.md` —— 它当时叫 `claude-config-plan.md`,
> **11:33 才改名**(原命令附言:「它早已不是'计划'了」)。按文档**内容**的诞生时刻排,它是最早的。
