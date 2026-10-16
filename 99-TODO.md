# TODO —— 待办与环境须知

> 本目录的**状态总览**。什么事实该去哪份文档查,见 [README.md](README.md)。
> **版本号、装了哪些包这类明细不在这里记** —— 那是 [2-install-software.md](2-install-software.md) §四 的职责(SSOT 原则)。

---

## 一、待办

| # | 事项 | 说明 |
|---|---|---|
| 1 | **密钥轮换** | 见下方 §三 |
| 2 | **搁置的软件** | DBeaver / Bruno / KVM+virt-manager —— 作用已标注,要用时再装 → [2-install-software.md](2-install-software.md) §批次 3 |
| 3 | **PS1 覆盖了 VTE 的 133 标记**(可选) | `~/.archer.bashrc` 末尾的 `PS1=` 把 VTE 集成加的 `OSC 133;A/B/D`、`133;D;$?` 全冲掉了(实测 0 次)。**既有问题,非本次引入**;状态显示仍走 `vte.shell.postexec`,影响有限 → [4-ubuntu-settings.md](4-ubuntu-settings.md) §2.8 |

> **2026-10-13 清理**:删掉 9 条已办完/不再挂账的待办 ——
> ① **docker 组生效**(03:37 重启后实测 `docker ps` 正常);② 下载目录清理(834 MB 已清);
> ③ 项目根目录(`~/code` 已确立);④⑤⑥ JDK/pwsh、Python 解释器、`.clang-format` 一致性;
> ⑦ **输入法**(ibus-rime + 雾凇拼音 → [7-input-method.md](7-input-method.md),你已实测);
> ⑧⑨ **PyTorch**、**迅雷扩展**。④⑤⑥⑧⑨ 都按你的话「用到时再说、也不麻烦」,不再挂在清单上
> —— 装法分别留在 [2-install-software.md](2-install-software.md) §七 和 [1-chrome-migration.md](1-chrome-migration.md) §3。

---

## 二、已完成(2026-10-12 一天内完成)

| 事项 | 结果 | 明细出处 |
|---|---|---|
| **装软件** | 批次 0 / 1 / 2 全部完成(地基 36 包 · 开发链 · 办公套件) | [2-install-software.md](2-install-software.md) §四 |
| **翻墙代理** | FlClash 可用,`*:7890` 监听,系统代理 `manual` | 记忆 `clash-proxy-setup` |
| **Chrome 迁移** | 155.0.8059.39;书签 326 条全量迁入;扩展 7/8 注册 | [1-chrome-migration.md](1-chrome-migration.md) |
| **Claude 配置重建** | 从 Windows 移植后重建为 Linux 原生(含 15 技能、hook 脚本、音频) | [0-claude-config.md](0-claude-config.md) |
| **Claude 插件** | `superpowers@claude-plugins-official` v6.4.1 启用;`ecc` 登记但禁用(与 Windows 一致) | — |
| **VS Code 迁移** | settings(46 键,8 处适配)/ keybindings / 2 个 snippet / **33 个扩展全装**(+Pylance 依赖)| [5-vscode-settings.md](5-vscode-settings.md) |
| **格式化链** | `clang-format` **21.1.8** 装好(走 pkexec);`~/code/.clang-format` 落位(按你指定取 Windows **2024-04-28 旧版**,md5 `3420cc2f…`);`C_Cpp.clang_format_fallbackStyle` 改由该文件**自动生成**,实测两者输出**字节一致** | [5-vscode-settings.md](5-vscode-settings.md) §九 |
| **终端按键** | Ptyxis 与 **VS Code 集成终端**同语义:`Ctrl+C`=复制(**仅在有选中时**,无选中照旧中断)、`Ctrl+V`=粘贴;bash 里 `Ctrl+Z`=提示符处撤销、**程序运行时照旧挂起**(VS Code 终端自动继承)。`Ctrl+Shift+Z` 接挂起**不可行**(终端对两者送同一字节)。做法与 Windows Terminal 默认行为一致 | [4-ubuntu-settings.md](4-ubuntu-settings.md) |
| **免密 sudo** | `/etc/sudoers.d/claude-code-update`(0440 root:root),精确匹配 npm 那一条命令 | 下方 §四 |
| **bash 配置迁移** | 个人配置抽成 `~/.archer.bashrc`,由 `~/.bashrc` 末尾 source;Windows 专属段落已剔除 | [3-bash-config.md](3-bash-config.md) |
| **夜间静音** | 25 min 息屏 + 80 min 挂起(S3 切断风扇供电,实测确认);另有 `never-sleep`/`normal-sleep` 长任务开关;休眠与 Linux 侧风扇调速均未做 | [4-ubuntu-settings.md](4-ubuntu-settings.md) |
| **性能监控** | **p-monitor 1.0.0** —— 上游无 release,自己编的 deb;托盘 HDD/RAM/CPU/GPU 四行,5 秒刷新,开机自启。选它而非 CoreX(后者仅 Flatpak,约 2 GB)。上游 6 处缺陷已绕开,并修掉「幻影 `iGPU 1: n/a` 行」的 bug;编译期 30 个包已卸净 | [2-install-software.md](2-install-software.md) §四 |
| **键盘 F 行**(2026-10-17) | A87 的 F1–F12 被内核 `hid_apple` 改写成多媒体键(F5 = 键盘背光),VS Code 里按 F5 起不了调试。改 `fnmode=2`(`/etc/modprobe.d/hid_apple.conf` + 重启)后 F1–F12 变回标准功能键,实测 VS Code F5 正常;代价是亮度/播放/音量退到 `Fn+`。F 行与 `Fn` 层的完整键码表在本节 | [4-ubuntu-settings.md](4-ubuntu-settings.md) §六 |

---

## 三、安全提醒:明文密钥

- `~/.claude/settings.json` 内联的 **`ANTHROPIC_AUTH_TOKEN`**(DeepSeek)是**明文**,已进入本机与历史会话记录。建议在 DeepSeek 侧**轮换该密钥**并重新填入。
- FlClash 的订阅 token 存在 `~/.local/share/com.follow.clash/database.sqlite`(**明文**),留意别外传。

---

## 四、环境须知

### Windows 盘开机后不一定自动挂载(2026-10-13 发现)

只有 **C 盘**会自动挂到 `/run/media/archer/74EEAF42EEAEFC0C`。**D 盘**(`nvme0n1p4`,**VS Code / Claude 配置的真身**)、
另一块 NTFS「新加卷」(`nvme1n1p1`)与 `sda1` 都**不自动挂**。要临时挂(**只读**,无需 root):

```bash
udisksctl mount -b /dev/nvme0n1p4 -o ro
```

> 后果:C 盘上 `Users/Administrator/.vscode`、`AppData/Roaming/Code` 都只是**指向 D 盘 `CDiskMigration` 的符号链接**,
> 而 `C:\CDiskMigration` 本身已不在 C 盘 → 链接悬空。**回 Windows 开 VS Code 会看起来「配置全丢了」**,需先修好那个 junction/目录。

### 本机 sudo 是 `sudo-rs`(2026-10-12 发现)

`sudo -V` → **`sudo-rs 0.2.13-0ubuntu1.2`**(Rust 重写版,不是经典 sudo)。它对 `-A` / `SUDO_ASKPASS` 支持不完整,GUI 密码框**时灵时不灵**(报 `Authentication required but not attempted`)。

| 提权通道 | 可用性 |
|---|---|
| **`pkexec bash -c '...'`** | ✅ **推荐** —— polkit 图形密码框,实测稳定 |
| `SUDO_ASKPASS=… sudo -A …` | ❌ 不可靠(zenity 方案已弃用,脚本已删) |
| 会话里 `! sudo …` | ❌ 无 TTY,报 "A terminal is required to authenticate" |
| 免密 sudo | 仅 `npm install -g @anthropic-ai/claude-code` 一条 |

### 网络取向(2026-10-12 实测)

- **直连可用**:国内 apt 源、`packages.microsoft.com`、`dl.google.com`、`sh.rustup.rs`、`static.rust-lang.org`、`astral.sh`、`github.com`
- **必须走代理**:`web.archive.org`、腾讯系 `dldir1v6.qq.com`(微信/QQ 下载域)、Google 系(`chromewebstore` / `accounts.google.com` / `raw.githubusercontent.com`)

### pip 装不了包是正常的(2026-10-12 实测)

系统自带的 `python3`(3.14.4)带 `/usr/lib/python3.14/EXTERNALLY-MANAGED` 标记,pip 拒绝往系统环境装包,直接报 **`error: externally-managed-environment`**(PEP 668)。**这是特性不是故障。**

| 需求 | 正确做法 |
|---|---|
| 装系统工具 | `sudo apt install python3-xxx` |
| 装项目依赖 | `python3 -m venv .venv && .venv/bin/pip install xxx` |
| 装命令行 App | `pipx install xxx` |

> 想直接 `pip3 install` 的话只有 `--break-system-packages` 一条路,它会把包写进 apt 的地盘,升级时互相覆盖,**不建议**。
> Windows 上没这道墙,是因为那边 `winpty python.exe` 调的是独立安装的 Python,不归系统包管理器管。

### 注销 ≠ 重登:改完「组」必须重启(2026-10-13 亲历)

`usermod -aG docker archer` 之后**注销再登录不够** —— 组没生效,`docker ps` 仍 `permission denied`。

原因:`user@1000.service`(systemd **用户管理器**)**每用户单例**,开机启动后注销**不会**让它重启,新登录直接复用旧的。
而终端(Ptyxis)是走用户 D-Bus 激活的**后台服务**,由这个老管理器 fork 出来 —— **凭据是 fork 那一刻继承的**,所以新开的终端照样是旧组。
实测:`loginctl show-user archer` 里 `user@1000.service` 的 `Active since` 仍是**开机时刻**;当时 94 个进程里只有 2 个(新会话的 `gdm-session-worker` 后代)拿到了新组。

| 做法 | 结果 |
|---|---|
| GNOME「注销」→ 重新登录 | ❌ **不够**,用户管理器没换 |
| **重启** | ✅ 一次到位,已实测 |
| `loginctl terminate-user archer` | ✅ 不重启的等价物(比注销狠,连用户管理器一起终结;当前所有会话会被关掉) |

> **验证**:`systemctl status user@1000.service \| head -3` —— `Active since` 应是**本次登录**时刻,不是开机时刻。
> **以后凡是 `usermod -aG` 加组,都按这个来。**

---

## 五、清理记录(2026-10-12)

按你的要求删净:`downloads/`(Chrome deb,137 MB)、`chrome-bookmarks.html`、`claude-code-update.sudoers`、`backup/`、`audit/`、`askpass-zenity.sh`、5 个陈旧的 `/tmp/FlClashSocket_*.sock`(保留在用的那个)、临时日志。**本目录从 137 MB 降到约 30 KB。**

> 删掉的东西大多可从只读挂载的 Windows 盘重新取回(C 盘:`.claude` / `.claude.json`;D 盘:音频与脚本)。
> 免密 sudo 的规则本体在 `/etc/sudoers.d/claude-code-update`,删片段文件不影响它。
