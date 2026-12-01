# bash 配置从 Windows 迁移

> **状态:已完成(2026-10-12)。**
>
> 本文是**执行记录**,留的是「为什么这么取舍」。配置的**现状以实际文件为准**:
> `~/.archer.bashrc` 实际内容 = SSOT,本文不复制正文。

---

## 一、来源与目标

| 项 | 值 |
|---|---|
| 源文件 | `~/download/move-from-windows/.bashrc`(2.2 KB,Git Bash 版,含 Windows 专属段落) |
| 目标 | 这台 Ubuntu 26.04 上仍然有意义的那部分 |
| 本机 shell | `/bin/bash`,登录 shell 也是 bash |

源文件是一份**完整** `.bashrc`,混了三类东西:跨平台环境判断、Windows 专属别名、真正的个人配置。直接整体替换会丢掉本机系统 `.bashrc` 里必需的 `.local/bin/env` 与 `.cargo/env`(第 119–120 行),因此**不能覆盖**。

## 二、布局决定

个人配置独立成 `~/.archer.bashrc`,由 `~/.bashrc` **末尾** source:

```bash
# ~/.bashrc 末尾追加(系统部分一行未改)
# Archer's own config (SSOT: ~/.archer.bashrc)
[ -f "$HOME/.archer.bashrc" ] && . "$HOME/.archer.bashrc"
```

选独立文件而非直接追加,理由:

1. 系统 `.bashrc` 保持与发行版默认一致,apt 升级或从 `/etc/skel` 重建不会冲掉个人配置。
2. 以后从 Windows 再同步配置,只需替换**一个文件**。
3. 职责清晰 —— 系统文件归系统,个人文件归个人。

## 三、逐段取舍

| 源文件段落 | 处置 | 理由 |
|---|---|---|
| 环境识别(MINGW/MSYS)+ `winpty python.exe` | **删** | 本机为原生 Linux,该分支永不命中 |
| `alias python='python3'` / `pip='pip3'` | **不加** | 源文件即是注释掉的;显式敲 `python3` 可避免踩 PEP 668,见 [99-TODO.md](99-TODO.md) §四 |
| `claude-auto` | **保留** | 关闭权限门禁的启动器;经你明确同意,见下方 §四 |
| `taskkillpid` / `cmd` / `myps` | **删** | 依赖 `powershell.exe` 与 Win32 进程 |
| `cdact` / `cddact` / `cdlst` / `cdlst2` | **保留** | 惰性别名;本机暂无 conda,装上即可用 |
| `HISTTIMEFORMAT="%F %T "` | **保留** | 原样 |
| `PATH=$PATH:~/bin/` | **保留** | `~/bin` 原本不存在,已 `mkdir`;`.profile` 也引用它 |
| `SVN_EDITOR=vim` | **删** | 本机未装 vim(`vi`、`nano` 有),也未装 svn |
| `grep`/`fgrep`/`egrep`/`ls`/`ll`/`la`/`l` | **删** | 与系统 `.bashrc` 第 78–93 行完全重复 |
| `gitgraph` | **保留** | 系统未定义,本条为净增 |
| `pypreprocess_script` | **删** | 指向 Windows 路径 `/c/Users/Administrator/scripts/...` |
| 自定义 `PS1` | **保留** | 覆盖 Ubuntu 默认;用 `\W`(仅末级目录名,不显示全路径) |
| **终端按键 region**(Ctrl+Z 撤销 / tty `SUSP` 切换) | **新增**(本机独有,2026-10-13) | 与 Windows 源无关。用 `PROMPT_COMMAND` + `PS0` 两个钩子做「提示符处撤销、程序运行时照旧挂起」→ 机制、源码依据、取舍与回滚见 **[04-ubuntu-settings.md](04-ubuntu-settings.md)** |

> ⚠️ 上表「自定义 PS1」那一行有个**已知副作用**:`~/.archer.bashrc` 末尾的 `PS1=` 会整个覆盖 VTE 集成包好的提示符,
> 导致 `OSC 133;D/$?`、`133;A`、`133;B` 标记丢失(2026-10-13 实测 0 次)。属于既有问题,详见 [04-ubuntu-settings.md](04-ubuntu-settings.md) §2.8。

## 四、claude-auto(经你明确同意后保留)

源文件含 `alias claude-auto='claude --dangerously-skip-permissions'`,**已写入**。

过程:首轮落盘被安全策略拦截 —— 该别名会持久化一个「关闭全部权限门禁」的 Claude 启动器,agent 不得替你默认写入,须由你明确点名同意。你确认后加入。

> 该别名启动的会话**不做任何工具调用的权限确认**。你已表示知情。

## 五、验证(2026-10-12 实测)

| # | 检查 | 命令 | 结果 |
|---|---|---|---|
| 1 | 语法 | `bash -n ~/.bashrc ~/.archer.bashrc` | 均通过 |
| 2 | 别名生效 | `bash -ic 'alias'` | conda 四条 + `gitgraph` 均在 |
| 3 | PS1 已覆盖 | `bash -ic 'echo "$PS1"'` | 含 `\W`,为个人版 |
| 4 | PATH | `bash -ic 'echo $PATH'` | `/home/archer/bin/` 已入列 |
| 5 | 原有环境未破坏 | `command -v cargo / claude / python3` | 三者均正常 |

`bash -ic` 而非 `bash -c`:`~/.bashrc` 开头对非交互 shell 直接 `return`,不交互读不到本配置。

## 六、回滚

改动前已备份 `~/.bashrc` 至 `/tmp/bashrc.bak-20261012-125914`(重启后清空)。

- 撤销 hook:删掉 `~/.bashrc` 末尾那两行。
- 彻底还原:`cp -p /tmp/bashrc.bak-20261012-125914 ~/.bashrc && rm ~/.archer.bashrc`。
