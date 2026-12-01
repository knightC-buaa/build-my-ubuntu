# TODO —— 待办与环境须知

> 本目录的**状态总览**。什么事实该去哪份文档查,见 [README.md](README.md)。
> **版本号、装了哪些包这类明细不在这里记** —— 那是 [02-install-software.md](02-install-software.md) §四 的职责(SSOT 原则)。

---

## 一、待办

| # | 事项 | 说明 |
|---|---|---|
| 1 | **密钥轮换** | 见下方 §三 |
| 2 | **搁置的软件** | DBeaver / Bruno / KVM+virt-manager —— 作用已标注,要用时再装 → [02-install-software.md](02-install-software.md) §批次 3 |
| 3 | **PS1 覆盖了 VTE 的 133 标记**(可选) | `~/.archer.bashrc` 末尾的 `PS1=` 把 VTE 集成加的 `OSC 133;A/B/D`、`133;D;$?` 全冲掉了(实测 0 次)。**既有问题,非本次引入**;状态显示仍走 `vte.shell.postexec`,影响有限 → [04-ubuntu-settings.md](04-ubuntu-settings.md) §2.8 |
| 4 | **GitHub/Gitee 双远端自动镜像**（暂缓） | 目标：任一远端 push 后自动同步另一方。当前只在这台机器 push，本地多 pushurl / `pre-push` 即可；暂不接远端 CI/官方镜像。细节见 §六 |



---

## 二、已完成(2026-10-12 一天内完成)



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

---

## 六、待办设计:GitHub/Gitee 双远端镜像(暂缓,2026-12-01 记)

**状态:先不做。** 背景:本机仓库通常 GitHub / Gitee 各一份,希望任一方 push 后另一边自动跟上。

**当前决定(2026-12-01)**:只在**这台机器**上 push,所以不需要远端侧镜像,本地即可:

- 给仓库加多个 push URL:`git remote set-url --add --push origin <另一远端>`。
  注意:一旦显式设置 `pushurl`,原 fetch URL 不再参与 push,需把原 URL 也加回。
- 多 URL push 顺序执行,一个失败不影响另一个,但会报错;适合"镜像",不是强一致。
- 也可用 `git config remotes.all "origin gitee github"` + `git push all`,或在 `pre-push` 钩子里推另一远端。

**以后若要覆盖网页/其他机器上的 push**,才需要远端侧机制:Gitee 官方「仓库镜像管理」支持
Push+Pull(最短 5 分钟;会覆盖目标分支/标签,官方警告两端勿同时提交),或用 GitHub Actions
(如 `Yikun/hub-mirror-action`)/第三方同步服务。

**验收**:本地 `git push` 后两个远端是同一 commit;任一远端失败可重试且不丢提交。

参考:[git-push 多 pushurl](https://git-scm.com/docs/git-push)、
[Gitee 仓库镜像管理](https://help.gitee.com/repository/settings/sync-between-gitee-github)、
[Yikun/hub-mirror-action](https://github.com/Yikun/hub-mirror-action)。
