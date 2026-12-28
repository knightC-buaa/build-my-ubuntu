# TODO —— 待办与环境须知

> 本目录的**状态总览**。什么事实该去哪份文档查,见 [README.md](README.md)。
> **版本号、装了哪些包这类明细不在这里记** —— 那是 [02-install-software.md](02-install-software.md) §四 的职责(SSOT 原则)。

---

## 一、待办

| # | 事项 | 说明 |
|---|---|---|
| 1 | ~~GitHub/Gitee 双远端自动镜像~~（2026-12-08 已实现） | `origin` 配置 gitee + GitHub 两个 pushurl，一条 `git push` 双端同步。细节见 §三 |
| 2 | ~~Antigravity IDE 的 Markdown 工作树 diff 界面缺少左右联动与 diff 跳转~~（2026-12-28 已解决） | 根因：`workbench.editorAssociations` 的 `*.md` 映射到 `vscode.markdown.preview.editor`，导致 Git 工作树 diff 用了自定义编辑器 diff（无滚动联动、无 diff 跳转）。修复：在 `~/.config/Antigravity IDE/User/settings.json` 与 `~/.config/Code/User/settings.json` 的 `workbench.editorAssociations` 新增 `"git:/**/*.md": "default"`，使 `git:` 侧回退标准文本 diff 编辑器（保留普通 `.md` 默认预览）。详见 [antigravity/migration.md](antigravity/migration.md) 第 7 节 |



---

## 二、环境须知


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

## 三、已实现:GitHub/Gitee 双远端镜像(2026-12-08 落地)

**状态:已实现(2026-12-08)。** 背景:本机仓库通常 GitHub / Gitee 各一份,希望任一方 push 后另一边自动跟上。

**实现方式(2026-12-08)**:给 `origin` 加 gitee + GitHub 两个 pushurl,`git push`(含 `post-commit` 钩子)每次同时推两端;只在**这台机器** push,不接远端侧镜像。

- 命令:`git remote set-url --add --push origin <gitee>`、`git remote set-url --add --push origin <github>`。
  注意:一旦显式设置 `pushurl`,原 fetch URL 不再参与 push,需把原 URL 也加回(fetch 仍走 gitee)。
- 多 URL push 顺序执行,一个失败不影响另一个,但会报错;适合"镜像",不是强一致。

**以后若要覆盖网页/其他机器上的 push**,才需要远端侧机制:Gitee 官方「仓库镜像管理」支持
Push+Pull(最短 5 分钟;会覆盖目标分支/标签,官方警告两端勿同时提交),或用 GitHub Actions
(如 `Yikun/hub-mirror-action`)/第三方同步服务。

**验收**:本地 `git push` 后两个远端是同一 commit;任一远端失败可重试且不丢提交。

参考:[git-push 多 pushurl](https://git-scm.com/docs/git-push)、
[Gitee 仓库镜像管理](https://help.gitee.com/repository/settings/sync-between-gitee-github)、
[Yikun/hub-mirror-action](https://github.com/Yikun/hub-mirror-action)。
