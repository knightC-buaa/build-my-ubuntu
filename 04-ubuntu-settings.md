# Ubuntu 日常使用设置（电源 · 终端 · 开机自启 · 键盘 F 行）

> **状态：** 电源与终端按键已完成；开机自启已装好、**待一次登录实测**（2026-10-14）；键盘 F 行已修复并实测通过（2026-10-17）。
> **本文的权威范围(SSOT)**：这台 Ubuntu 的**日常设置** —— 电源与休眠、终端按键、开机自动拉起应用、键盘 F 行/`Fn` 层、风扇(存档)。
> 其中**只有 §六 需要 root 提权并重启一次**（改内核模块参数），其余全部是用户级设置。
> **实际值以配置本体为准**（`gsettings` / `~/.archer.bashrc` / `~/.config/autostart/`），本文记的是「为什么这么定、怎么验、怎么回滚」。
> 本文由三份旧文档 + 一份外部取证文档合并而成，偏长 —— 先看下面的**速览**定位到具体那节（合并史见文末）。

**术语**：下文 **挂起** = suspend（S3：切断风扇供电、内存保持）；**休眠** = hibernate（内存写盘后断电）。两者日常常被混叫，本文只用前者。

---

## 速览

| 场景 | 现在的行为 | 在哪一节 / 靠什么 |
|---|---|---|
| 息屏 | 25 min 无输入 → 黑屏 | §1.1 `idle-delay` |
| 机箱静音 | **80 min** 无输入 → 进 S3，风扇物理停转 | §1.1 `sleep-inactive-ac-timeout` |
| 跑长任务 | `never-sleep` 关掉自动挂起；跑完 `normal-sleep` | §1.3 |
| 终端：复制 / 粘贴 | `Ctrl+C` **有选中=复制、无选中=中断**；`Ctrl+V`=粘贴 | §二 |
| 终端：撤销 / 挂起 | **提示符处** `Ctrl+Z`=撤销；**程序运行时**照旧挂起 | §2.3 |
| VS Code 集成终端 | 与 Ptyxis 同一套语义 | §2.10 |
| 开机 | 自动拉起 Chrome / VS Code / Ptyxis / 微信 / MarkText / Thunderbird（每 0.5s 拉起一个） | §三 |
| F 行（不按 `Fn`） | 按 F1–F12 出**标准功能键**；亮度/播放/音量退到 `Fn+` | §六 `fnmode=2` |
| `Fn+F1`–`Fn+F12` | 苹果键位：亮度 / Exposé / Launchpad / 切输入源 / 中英 / 播放 / 音量 | §6.6 |
| 风扇 | Linux 侧读不到也改不了 —— 用「挂起」绕过 | §四（存档备查） |
| 概览窗口标题 | 始终显示（悬停不再是前提），`1.275em` 常规字重、深灰玻璃底 + 浅灰白文字、无描边 | §七 自建 GNOME Shell 扩展 |

以上**除 §六 外全部是用户级设置**（dconf / `~/.archer.bashrc` / `~/.config/autostart/`）—— 零提权、零重启、随时可改回。
**§六 是例外**：它改的是内核模块参数（`/etc/modprobe.d/` 一个文件 + 一次重启），要提权。

---

## 一、电源与休眠

### 1.1 最终配置

| 目标 | 设置项 | 值 |
|---|---|---|
| 25 min 自动息屏 | `org.gnome.desktop.session idle-delay` | `1500` |
| 80 min 自动挂起 | `org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout` | `4800` |
| 挂起动作 | `org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type` | `'suspend'` |

本机**无电池**（台式机），所以只配 AC 一档；`sleep-inactive-battery-*` 仍是发行版默认，未动。

#### 为什么是两段式（GNOME + 别名），而不是一个三级配置

**GNOME 的睡眠动作只能设一档。** `sleep-inactive-ac-type` 是单一枚举（已核实 `gsettings range` 与全部 schema 键，没有 suspend-then-hibernate），所以「息屏 → 挂起 → 更深一层」没法在同一处串起来。现状是：息屏由 `idle-delay` 独立管，长任务由别名在运行时切换。

#### 未做的第三档：休眠

最初设想是「10 min 息屏 / 40 min 挂起 / 90 min **休眠**」（前两项已按上表调整）。休眠未做 —— 真需求是夜间安静、挂起已解决，而它的代价不成比例：swap 要从 **8 GiB 扩到 ≥30 GiB**（内存 30 GiB）、内核加 `resume=` 参数、改 initramfs/GRUB、**重启验证**，换来的只是省掉 S3 的几瓦（`/sys/power/resume` 现为 `0:0` 未配；Secure Boot 已关，无 lockdown 障碍）。

真要做，还得多一个机制：GNOME 只能设一档（见上），挂起之后再转休眠需要自写空闲检测（可用 `org.gnome.Mutter.IdleMonitor.GetIdletime`，实测可用）→ `systemctl suspend-then-hibernate`。

### 1.2 为什么「挂起」就是答案

要的是风扇停转。台式机风扇由主板 Q-Fan/EC 控制，而 **S3 会切断 12V 供电，风扇物理停转** —— 软件层面读不到也改不动的东西（见 §四），用挂起一步绕过。

实测（2026-10-12，临时把超时改成 2 min 做的对照实验）：

```
13:27:02  PM: suspend entry (deep)
13:27:26  ACPI: PM: Preparing to enter system sleep state S3
13:27:26  ACPI: PM: Waking up from system sleep state S3
13:27:27  suspend: nvidia-resume.service        ← 显卡驱动正常恢复

/sys/power/suspend_stats/success = 1   fail = 0   ← 干净挂起 1 次、零失败
```

现场判断：**挂起后完全无风扇声**。

> ⚠️ **副作用**：GNOME 按「有没有输入」判定空闲，**不看负载**。80 分钟不敲键盘/动鼠标，即使正在后台编译或下载，也会被一起挂起。对策见 §1.3。

### 1.3 长任务开关：`never-sleep` / `normal-sleep`

§1.2 那条副作用的解法。定义在 `~/.archer.bashrc` 的 `#region 长任务睡眠开关`（本机独有，非 Windows 源配置内容）。

| 别名 | 作用 |
|---|---|
| `never-sleep` | `sleep-inactive-ac-timeout = 0`（永不自动挂起）—— **跑长任务前用** |
| `normal-sleep` | 恢复到 `$ARCHER_SLEEP_NORMAL`（现 `4800` 秒 = 80 min）—— **跑完用** |

`ARCHER_SLEEP_NORMAL` 是「正常值」的 SSOT，两个别名共用，改这一处即可同时生效。

**两个别名都只动挂起超时，不动息屏** —— 息屏只是关显示器，不打断编译/下载。

> ⚠️ `never-sleep` 之后机器就真的不睡了，半夜也不会静音。**跑完记得 `normal-sleep`**，否则整晚开机、风扇一直转。

### 1.4 验证

```bash
# 配置是否生效
gsettings get org.gnome.desktop.session idle-delay                                          # 应 1500
gsettings get org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout             # 应 4800
gsettings get org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type                # 应 'suspend'

# 长任务开关(别名需交互式 shell,即正常终端里跑)
never-sleep  && gsettings get org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout   # 应 0
normal-sleep && gsettings get org.gnome.settings-daemon.plugins.power sleep-inactive-ac-timeout   # 应 4800

# 挂起是否真的发生过(内核级计数器,最权威)
cat /sys/power/suspend_stats/success   # 成功次数
cat /sys/power/suspend_stats/fail      # 失败次数,应为 0

# 挂起/唤醒日志
journalctl -b -g 'suspend entry|sleep state S3|returned from sleep' --no-pager
```

---

## 二、终端按键（Ctrl+C/V 复制粘贴、Ctrl+Z 撤销）

> 状态：已完成（2026-10-13）。涉及两处 —— 终端模拟器（Ptyxis）与 shell（`~/.archer.bashrc`）。
> 本节是**执行记录**，含「为什么这么改」和源码依据。`~/.archer.bashrc` 的逐段取舍归 [03-bash-config.md](03-bash-config.md)，本节只负责「终端按键」这一段。

### 2.1 需求与结论

| # | 需求 | 结论 |
|---|---|---|
| 1 | **选中文字时 Ctrl+C = 复制**；原来的「中断进程」要么挪给 Ctrl+Shift+C，要么在没有选中时生效 | ✅ **按后者实现**（更自然），中断键原地不动 |
| 2 | **Ctrl+V = 粘贴** | ✅ |
| 3 | **Ctrl+Z = 撤销**；原来 suspend 挪给 **Ctrl+Shift+Z** | ⚠️ 撤销 ✅；**Ctrl+Shift+Z 挂起 ✗ 做不到**（见 §2.3），改用「提示符处撤销 / 程序运行时照旧挂起」，实际什么都没丢 |
| 4 | **VS Code 集成终端要有同一套体验** | ✅ 同样的条件式 Ctrl+C，加上 Ctrl+V（见 §2.10） |

**本机环境**：Ptyxis **50.1**（GTK4 + VTE **0.84.0**）、bash **5.3.9**、GNOME/Wayland。

### 2.2 改了什么，在哪

| 项 | 位置 | 旧值 → 新值 |
|---|---|---|
| 复制快捷键 | dconf `org.gnome.Ptyxis.Shortcuts` → `copy-clipboard` | `<ctrl><shift>c` → **`<ctrl>c`** |
| 粘贴快捷键 | 同上 → `paste-clipboard` | `<ctrl><shift>v` → **`<ctrl>v`** |
| 终端按键 region | `~/.archer.bashrc`（`#region 终端按键…`） | 新增 |
| VS Code 集成终端 | `~/.config/Code/User/keybindings.json` | 新增 `Ctrl+C`→复制（仅选中）、`Ctrl+V`→粘贴（原为 VS Code 默认的 Ctrl+Shift+C/V） |

**立即生效 / 回滚**：

```bash
# 新开一个 Ptyxis 窗口 / 新开一个 shell 才会全部生效。
# 当前 shell 想立刻生效:. ~/.archer.bashrc

# 回滚 Ptyxis 两键
gsettings set org.gnome.Ptyxis.Shortcuts copy-clipboard  '<ctrl><shift>c'
gsettings set org.gnome.Ptyxis.Shortcuts paste-clipboard  '<ctrl><shift>v'

# 回滚 tty 状态(不改文件,当前会话立刻恢复 Ctrl+Z 挂起)
stty susp '^Z'
```

### 2.3 为什么 Ctrl+Shift+Z 接不了「挂起」这班

**因为终端对 `Ctrl+Z` 和 `Ctrl+Shift+Z` 送的是同一个字节。**

VTE 把按键变成字节的那段代码（`vte.cc`，`Terminal::widget_key_press`，送普通字符给子进程前）：

```c
if ((normal != NULL) && (m_modifiers & GDK_CONTROL_MASK)) {
    /* Replace characters which have "control" counterparts … */
    for (size_t i = 0; i < normal_length; i++) {
        if ((((guint8)normal[i]) >= 0x40) && (((guint8)normal[i]) < 0x80)) {
            normal[i] &= (~(0x60));
        }
    }
}
```

按位算一遍：

| 按键 | keyval | 掩码后 |
|---|---|---|
| `Ctrl+Z` | `'z'` = `0x7A` | `0x7A & 0x9F` = **`0x1A`** |
| `Ctrl+Shift+Z` | `'Z'` = `0x5A` | `0x5A & 0x9F` = **`0x1A`** |

两者**同字节**，下层无从区分 —— 不是配置问题，是终端协议里就没这个信息。
（同理，任何 `Ctrl+Shift+<字母>` 都等价于 `Ctrl+<字母>`。Ptyxis 能把 Ctrl+Shift+C 单独绑成快捷键，是因为 GTK **快捷键层**在 VTE 之前就拦下了它并精确比对修饰键；但那层只有 Ptyxis 自己的动作，没有「suspend」。）

#### 所以换了思路：**不挪键，分场景**

| 场景 | Ctrl+Z 行为 | 靠什么 |
|---|---|---|
| 在**提示符**处 | **撤销**（readline `undo`） | 提示符处把 tty 的 `SUSP` 字符关掉 → `0x1A` 不被线路规程截走 → readline 收得到 |
| **前台程序运行时**（vi / sleep / …） | **挂起**（SIGTSTP，和原来完全一样） | 命令执行前把 `SUSP` 恢复回 `^Z` |

**结果：两个功能都在，且不占用 Ctrl+Shift+Z。**

### 2.4 Ctrl+C 为什么「有选中才复制」是白送的

不是我们拼出来的，是 Ptyxis + GTK 现成的语义，已从源码核实：

1. Ptyxis 把复制动作**做成条件启用**的 —— `ptyxis-terminal.c`：

   ```c
   has_selection = vte_terminal_get_has_selection (VTE_TERMINAL (self));
   gtk_widget_action_set_enabled (GTK_WIDGET (self), "clipboard.copy",   has_selection);
   gtk_widget_action_set_enabled (GTK_WIDGET (self), "clipboard.paste",  can_paste);
   ```

2. GTK 的 `GtkNamedAction` 在动作**被禁用时返回 `FALSE`**（`gtkshortcutaction.c` 的 `gtk_named_action_activate`：查询到 `!enabled` 直接 `return FALSE`）。
3. 快捷键动作返回 `FALSE` ⇒ **按键不被消费**，继续传给 VTE ⇒ 变 `0x03` ⇒ **SIGINT**。

所以：

| 情况 | 结果 |
|---|---|
| 有选中 → 按 Ctrl+C | 复制（动作启用，按键被消费） ✔ |
| 无选中 → 按 Ctrl+C | 中断进程（SIGINT） ✔ |
| 有选中，但想中断 | 鼠标先点掉选中，或按 Ctrl+Shift+C（它等价于 Ctrl+C） |

粘贴同理：`clipboard.paste` 只在**剪贴板里有文本**时启用，否则 Ctrl+V 会穿透给程序。

### 2.5 bash 侧怎么接线（两个钩子）

在 `~/.archer.bashrc` 新增的 region：

```bash
_archer_susp_off() { local _r=$?; stty susp undef 2>/dev/null; return $_r; }
_archer_hist_append() { local _r=$?; history -a 2>/dev/null; return $_r; }
_archer_susp_off
bind '"\C-z": undo'
PROMPT_COMMAND="${PROMPT_COMMAND:+$PROMPT_COMMAND; }_archer_hist_append; _archer_susp_off"
PS0='$(stty susp "^Z" 2>/dev/null || :)'"${PS0:-}"
```

| 钩子 | 触发时机 | 动作 |
|---|---|---|
| `PROMPT_COMMAND` | 显示提示符**之前** | 立即追加历史（`history -a`）并**关掉** `SUSP` → 提示符处 Ctrl+Z 归 readline |
| `PS0` | 读完命令、**执行之前**展开 | **恢复** `SUSP` → 前台程序照旧能挂起 |

三个细节，都是踩过才知道的：

- **`_archer_susp_off` 必须排在 `PROMPT_COMMAND` 最后一项。** 它前面有 VTE 的 `__vte_prompt_command` 和 `_archer_hist_append`；若排在前面，后面那条命令一跑就又把状态翻回去了。
- **`local _r=$?; …; return $_r` 保留退出码。** `PROMPT_COMMAND` 里每多执行一条命令都会覆盖 `$?`；两个函数都先保存再还原，保证 `vte.shell.postexec` 与 `echo $?` 看到的仍是上一条命令的真实退出码（实测 `true→0`、`false→1`）。
- **`_archer_hist_append` 解决终端被强杀/重启时历史丢失。** Antigravity/VS Code 中 `ms-python.debugpy` 激活后会给旧终端标“重新启动终端”提醒 产生黄色感叹号让人看着烦（新开终端仍会注入 `PYDEVD_DISABLE_FILE_VALIDATION`、`VSCODE_DEBUGPY_ADAPTER_ENDPOINTS`、`BUNDLED_DEBUGPY_PATH` 与 `PATH`，供终端 CLI `debugpy` 调试用）；点重启会直接杀掉旧 bash，来不及正常退出落盘。现已同时在 Antigravity 与 VS Code 的 `settings.json` 设置共享键 `terminal.integrated.environmentChangesRelaunch: false` 禁止自动重启（该键**只禁自动重启，不隐藏 ⚠ 徽标**）；并进一步在 Antigravity IDE（`~/.antigravity-ide/extensions/`）与 VS Code（`~/.vscode/extensions/`）的 `ms-python.debugpy` 2026.6.0 副本中去除 `registerNoConfigDebug` 调用，不再注入终端 CLI 调试环境变量（IDE UI 调试保留，不依赖这些变量），彻底消除该提示；同时用 `history -a` 让每条命令完成后立即追加到 `~/.bash_history`。

> **为什么不用 `trap … DEBUG`？**（走过的弯路）DEBUG 钩子会在 `PROMPT_COMMAND` 的**每一条**命令前触发，和它交错打架 —— 表现为「撤销时灵时不灵」。而 `PS0` 正好是「读完命令、执行前」这一个时机，且 **VTE 自己的 shell 集成用的就是 `PS0`**（见 `/etc/profile.d/vte-2.91.sh`），同一套机制，不引入新风险。

### 2.6 验证（pty 里真跑，非推理）

用 `pty.fork()` 起真的交互 bash，`--rcfile ~/.bashrc`（即正常启动），喂真字节：

| 用例 | 期望 | 结果 |
|---|---|---|
| `zzzz` + `Ctrl+Z` + 回车 | 行被撤销 → 执行空命令，无 `command not found` | ✅ |
| `sleep 30` + `Ctrl+Z` | `[1]+ Stopped sleep 30` | ✅ |
| `echo a && echo b` / `true; echo chained` | 命令链正常 | ✅ |
| `true` 后 → `false` 后 | `vte.shell.postexec` = `0` 然后 `1` | ✅ |
| 反例（改之前，旧版 DEBUG 方案） | —— | ❌ 撤销失效，抓到了 |

### 2.7 副作用与取舍（要知道的）

| 项 | 说明 |
|---|---|
| **vim 里的 Ctrl+V** | 被粘贴吃掉（Ptyxis 下仅当剪贴板非空；**VS Code 终端里是无条件**，见 §2.10）。块选择可改用 `Ctrl+Q`（vim 里同义）。这是需求 ② 的直接代价 |
| **Ctrl+Shift+C / Ctrl+Shift+V** | 旧绑定让位（Ptyxis 该字段是**单值** `s`，存不下两个）。`Ctrl+Shift+C` 会退化成 `0x03`，等同 Ctrl+C，所以「无选中即中断」仍成立 |
| **每次命令多一次 `stty`** | `PS0` 每次展开会 fork 一个 `stty`（约 1 ms）。换来的是提示符处能撤销 |
| **裸提示符按 Ctrl+Z** | 原本也不挂起 bash —— bash 在无前台作业时本就忽略 SIGTSTP，行为没变 |

### 2.8 顺带发现（未改，与本次无关）

`~/.archer.bashrc` 末尾那行 `PS1='…'` 会**整个覆盖** VTE 集成包好的提示符，于是 `vte.sh` 加的
`OSC 133;D;$?` / `133;A` / `133;B` 标记**全都不见了**（实测 0 次）。这是本次改动**之前就有**的，不是新引入的问题。
目前终端的状态显示仍走 `vte.shell.postexec=`（正常），所以影响有限；要恢复 133 系列标记，得把那行 PS1 改成「保留包装」的写法 —— 需要的话再说。

### 2.9 这是标准做法，不是自创（2026-10-13 网络调研）

**结论：我们没发明解法，是收敛到了业界已有的那一个。**

| 出处 | 做法 | 与本方案 |
|---|---|---|
| **Windows Terminal**（微软默认） | `Ctrl+C` **有选中就复制、无选中发 SIGINT**；`Ctrl+V` 粘贴 | **完全一致** —— 这套语义就是它的默认行为 |
| **VS Code 社区**（issue #19348 等的标准答案） | 绑 `Ctrl+C → copySelection`，条件 `terminalFocus && terminalTextSelected` | **完全一致的写法**（见 §2.10） |
| **GNOME/Ptyxis 官方默认** | `Ctrl+Shift+C/V` | 官方是为**回避**冲突而让位；我们显式接管 |
| 各家终端（GNOME Terminal / Konsole / XTerm / kitty …） | 都在「快捷键设置」里改 copy/paste | 同类做法，只是位置不同 |
| **bash 侧 Ctrl+Z** | 社区配方：`~/.inputrc` 写 `C-z: revert-line`（或 `undo`），并先 `stty susp ^-` 解除挂起 | **同款配方**，我们多用了一个 `PS0` 钩子把 `SUSP` 只在「程序运行时」恢复 |

#### 第一性原理

问题的结构是：**终端里 `Ctrl+<字母>` 是「控制字节」，不是「GUI 命令」** —— 一个按键有两个主人。
`Ctrl+C` = `0x03`（SIGINT）、`Ctrl+V` = `0x16`（readline 的 literal-next）、`Ctrl+Z` = `0x1A`（SIGTSTP）。
这套约定比 GUI 的复制粘贴早二十年，冲突是**结构性的**，不是配置疏漏。

既然一个键只能有一个主人，唯一站得住的裁决方式就是**看意图明不明确**：

| 键 | 「GUI 意图明确」的条件 | 不明确时 |
|---|---|---|
| `Ctrl+C` | **有选中** → 显然是想复制 | 无选中 → 没有可复制的东西 → 字节原样下传 = SIGINT |
| `Ctrl+V` | **剪贴板有文本** → 显然是想粘贴 | 空剪贴板 → 下传（Ptyxis 正是这么判的） |
| `Ctrl+Z` | **在提示符处** → 正在编辑，想撤销 | 有程序在跑 → 程序拥有这个键 → 挂起 |

**这就是本方案的骨架，也是 Windows Terminal 的骨架。** 至于「把挂起挪给 Ctrl+Shift+Z」：它假设终端能区分 Shift ——
而 §2.3 已证 `Ctrl+Z` 与 `Ctrl+Shift+Z` 同为 `0x1A`，协议层就没有这个信息，属于**前提不成立**。

> 顺带记两条被否掉的路：
> - **kitty 键盘协议 / `modifyOtherKeys`** 能让终端送出可区分的修饰键序列 —— 但需要**程序主动申请**，bash/readline 不会，所以这里用不上。
> - **Super/Cmd 键**（macOS 式）在原理上最干净（完全不碰 Ctrl 传统），但会**背离 Linux GUI 惯例**，而「与 GUI 一致」恰恰是本次的目标，故不取。

### 2.10 VS Code 集成终端（同语义）

VS Code 自带键绑定实测（解自 `/usr/share/code/.../workbench.desktop.main.js`，Code **1.141**）：

| 命令 | 默认键（本机 Linux） |
|---|---|
| `workbench.action.terminal.copySelection` | `primary:3105` = **Ctrl+Shift+C** |
| `workbench.action.terminal.paste` | `linux:{primary:3124}` = **Ctrl+Shift+V**（Windows 才是 Ctrl+V） |

★ 连整数都算得出来：`2048`=Ctrl、`1024`=Shift、`KeyC`=33、`KeyV`=52 → `3105`=`Ctrl+Shift+C`， `3124`=`Ctrl+Shift+V`。

在 `~/.config/Code/User/keybindings.json` 加了两条：

```jsonc
{"key":"ctrl+c","command":"workbench.action.terminal.copySelection",
 "when":"terminalFocus && terminalTextSelected || terminalTextSelectedInFocused"},
{"key":"ctrl+v","command":"workbench.action.terminal.paste",
 "when":"terminalFocus"}
```

- `when` 表达式**照抄 VS Code 自带 `copySelection` 的 precondition**，语义与 Ptyxis 完全对齐：**有选中才拦，没选中就落到 shell 变 SIGINT**。
- 这两个命令都在默认的 `terminal.integrated.commandsToSkipShell` 名单里（已核实），所以 VS Code 会真的拦下来。
- **`Ctrl+Z` 不用配**：它不在那份名单里 → 默认就透传给 shell → 自动继承 `~/.archer.bashrc` 的 Ctrl+Z = 撤销（挂起逻辑也一并生效）。

**两点差异（如实记录）**：

1. VS Code **没有**「剪贴板有内容」这类 context key，所以 `Ctrl+V` 是**无条件**拦截 —— 终端里 vim 的 Ctrl+V 会**总是**被吃掉（不像 Ptyxis 只在剪贴板非空时才抢）。
2. 快捷键改动需**重开终端窗口**才生效（必要时 `Developer: Reload Window`）。

**回滚**：删掉 `keybindings.json` 里那两条即可（原文件仅一条 `shift+enter`）。

---

## 三、开机自动拉起常用应用

> 状态：已装好，**待一次登录实测**（2026-10-14）。
> 做法：**一个 autostart 条目 + 一个脚本**，不依赖任何 GNOME 扩展。

### 3.1 两个文件，以及拉起的 6 个应用

| 路径 | 作用 |
|---|---|
| `~/.config/autostart/autostart-dev-apps.desktop` | 开机条目。**开关就是它** —— 删掉/改名即停 |
| `~/.local/bin/autostart-dev-apps.sh` | 干活的脚本（每 0.5s 拉起一个应用） |

> 按 SSOT 规则第 1 条，**脚本正文不在此粘贴** —— 以实际文件为准。

| 应用 | 命令 | 内部状态（标签页 / 打开的文件） | 最大化从哪来 |
|---|---|---|---|
| **Chrome** | `google-chrome` | **它自己**：本机 `restore_on_startup = 1`（恢复上次的标签页与窗口） | **它自己**：profile 里 `browser.window_placement.maximized = true`（实测存在） |
| **VS Code** | `code` | **它自己**：`window.restoreWindows` 默认 `all` | 设置 `window.newWindowDimensions: "maximized"`（见 §3.6） |
| 终端 | `ptyxis` | — | 不适用 |
| 微信 | `wechat` | 它自己 | — |
| MarkText | `marktext` | — | — |
| Thunderbird | `thunderbird` | 它自己 | — |

- **错峰**：脚本启动后每 0.5 秒拉起一个（Chrome → VS Code → Ptyxis → 微信 → MarkText → Thunderbird），6 个共约 3 秒。目的是别让 6 个冷启动在同一瞬间一起抢 CPU。
- **关机那一半不需要做任何事** —— 应用自己就会存状态，所以既没有「关机时保存」这个动作，也不用去碰关机流程。
- **Chrome 的「最大化」是它自己记住的状态**，不是脚本能决定的 —— 你哪天把它还原成小窗再关机，下次就是小窗回来。
- **「上次开着哪几个」不成立**：脚本是固定清单，你昨天特意关掉的 Chrome，今天开机照样会自己回来。

### 3.2 开机时到底是谁拉起它（实测，和想当然的不一样）

`~/.config/autostart/*.desktop` 有**两套**东西会读，本机真正生效的是前者：

| 谁 | 状态 | 证据 |
|---|---|---|
| **`gnome-session-service`**（GNOME 会话管理器） | ✅ **真在干活** | 本次开机它把 `FlClash.desktop` 起成了 `app-gnome-FlClash-4563.scope`（journal 标签就叫 `FlClash.desktop`）；二进制里有 `gsm_manager_add_autostart_apps_from_dir` |
| `systemd-xdg-autostart-generator` → `app-<名字>@autostart.service` | ❌ **摆设** | 单元确实生成了、也确实被软链进 `xdg-desktop-autostart.target.wants/`，**但本次开机一个 `@autostart.service` 都没被启动过**，而那个 target 本身是 `dead`、无人 `Wants` 它 |

> 换句话说：**不用写 systemd unit、不用 sudo**（这点没变），但别指望 systemd 那套。
> 那条单元只在手动 `systemctl --user start` 时才跑（单元名里 `-` 被转义成 `\x2d`：
> `'app-autostart\x2ddev\x2dapps@autostart.service'`）。

| 坑 | 说明 |
|---|---|
| **延时键无效** | `X-GNOME-Autostart-Delay` **没人认** —— `gnome-session-service` 里只有 `X-GNOME-Autostart-enabled` 与 `X-GNOME-Autostart-Phase` 两个键的字符串（后者还会让它吐一句 "no longer manages session services"），整个二进制里搜不到 `Delay`。**所以错峰只能写进脚本的 `sleep`** |
| **脚本不能「放完炮就跑」** | gnome-session 把每个自启条目放在自己的 scope 里。脚本若 background 完立刻退出，那些应用有被该 scope 回收的风险 → 脚本末尾用 `wait` 留在前台，直到应用全部退出 |

### 3.3 日常操作

```bash
journalctl --user -t autostart-dev-apps    # 看脚本日志(脚本自己写进 journal 的)
~/.local/bin/autostart-dev-apps.sh         # 现在就跑一遍(和开机那一趟同一条路径,只是不必等登录)
$EDITOR ~/.local/bin/autostart-dev-apps.sh # 改清单 / 改错峰
rm ~/.config/autostart/autostart-dev-apps.desktop   # 停用整条自启
```

> 这个新条目（连同原有的 `FlClash.desktop`）也会出现在 **gnome-tweaks → 启动应用程序** 面板里
> （它枚举的就是 `~/.config/autostart/`，已读源码确认），可以在那儿勾选、删除；但**加应用、改延时**仍得动文件。

### 3.4 验证

| 验的是什么 | 怎么验的 | 结果 |
|---|---|---|
| 条目 → 脚本 这条管线能跑通 | 临时造一个只写标记文件的条目，`daemon-reload` 后手动 `start` 它生成的单元 | ✅ 标记文件按脚本里 `sleep` 的时长出现，验完已删 |
| **开机时到底由谁拉起** | 查本次开机的 journal + `gnome-session-service` 的二进制字符串 | ✅ 是 **`gnome-session-service`**；systemd 那套单元本次开机**零启动** |
| 错峰与顺序 | 替身命令 + `PATH` 覆盖，读调用时刻 | ✅ 每 0.5s 拉起一个，顺序正确 |
| 脚本用 `wait` 留在前台 | 同上，看脚本自己的退出时刻 | ✅ 活到最后一个替身退出才结束 |
| 命令没装就跳过 | 全隔离 `PATH` 跑一遍 | ✅ 5 条都走 `skip` 分支并记了日志 |
| 脚本日志进 journal | `journalctl --user -t autostart-dev-apps` | ✅ 逐条可见 |
| `settings.json` 仍可解析 | 剥 `//` 注释与尾逗号后 `json.loads` | ✅ **47** 个顶层键（迁移时是 46） |
| **登录时真的自动拉起** | 需要一次**登录** | ✅  实测应用已被开机自启 |

### 3.5 回滚

```bash
rm ~/.config/autostart/autostart-dev-apps.desktop      # 停自启
rm ~/.local/bin/autostart-dev-apps.sh                  # 删脚本
# 再删掉 ~/.config/Code/User/settings.json 里 "window.newWindowDimensions": "maximized" 那一行及其上方注释
```

> 无 root 操作、无 systemd unit 落地文件（生成的单元在 `/run/`，重启即消失），删完即回到装之前。

### 3.6 关联的一条 VS Code 设置

`~/.config/Code/User/settings.json` 末尾新增（原文件 46 键 → **47** 键）：

```jsonc
// 开机自启脚本会把 VS Code 一起拉起（见 04-ubuntu-settings.md）：新窗口一律最大化
"window.newWindowDimensions": "maximized"
```

本机 VS Code `1.141.0` 的配置 schema 里该键枚举为 `default | inherit | offset | maximized | fullscreen`，
`maximized` 的官方描述是 "Open new windows maximized."。
**副作用**：以后你从终端 `code .` 开的新窗口也会是最大化。

> 文档职责：这一条的**存在与来由**记在这里；`settings.json` 整体的迁移与逐项适配记在
> [05-vscode-settings.md](05-vscode-settings.md)（那边 §十 有指向本文的补记）。

---

## 四、风扇控制调查（Linux 侧不可用，存档备查）

「放着不动也吵」的排查结论：**待机噪音来自主板 Q-Fan 管的 CPU/机箱风扇**，Linux 侧读不到也改不了。

| 项 | 实测 |
|---|---|
| GPU RTX 3060 Ti | 41 °C，`fan 0 %` —— **零风扇模式正常**，待机本来就停 |
| CPU (i5-12490F) | 待机全核 29–34 °C，`powersave` 调速器 |
| 主板 | `ASUSTeK DIY-APE B660 PRO MAX PLUS OC` |
| 风扇传感器 | **hwmon 里零个风扇通道、零个 PWM 通道** |

### 根因（非显而易见，重点存档）

加载 `nct6775` 后芯片**认得出**，却挂不上：

```
nct6775: Found NCT6798D or compatible chip at 0x2e:0x290
ACPI Warning: SystemIO range 0x295-0x296 conflicts with OpRegion 0x290-0x299 (\RMTW.SHWM)
ACPI: OSL: Resource conflict; ACPI support missing from driver?
```

这行日志**最容易得出的结论是错的** —— 看着像「驱动不支持这块芯片」，实际是 BIOS 用 ACPI OpRegion `\RMTW.SHWM` 占住了 Super I/O 的风扇端口，内核对资源冲突默认**严格拒绝**，驱动随即放弃。

- `nct6683` / `it87` / `asus-ec-sensors` → 全部 `No such device`（芯片实为 Nuvoton NCT6798D）
- `/sys/module/acpi/parameters/enforce_resources` → **本机内核没暴露这个文件**，无法运行时切换
- 唯一解法：内核启动参数 **`acpi_enforce_resources=lax`** + 重启

该参数是 ASUS 板上的标准做法，但它是**全局**放宽 ACPI 资源检查（非仅风扇）。**是否真能写 PWM 仍需挂上后实测**（ASUS 的 EC 可能抢回控制权）。本次未做 —— 挂起已经解决了问题。

### 如果哪天要解锁

1. `/etc/default/grub`：把 `GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"` 改成 `"quiet splash acpi_enforce_resources=lax"`
2. `pkexec update-grub` → 重启
3. 重启后 `modprobe nct6775`，确认 `/sys/class/hwmon/` 出现带 `fan*_input` / `pwm*` 的新设备
4. 若 PWM 可写：设 `pwm*_enable=1` 后写 `pwm*`，再做成 systemd service 持久化
5. **零风险的替代路线**：重启进 BIOS 调 Q-Fan 曲线 / 选「静音」预设

> 本次 `modprobe nct6775` 已把驱动载入，它现在**什么都没绑定、无害**（核实于 2026-10-12）。不想要的话：`pkexec modprobe -r nct6775`。

---



## 五、grub界面延时调整为2s, 默认进入上次使用的系统

```
# sudo code /etc/default/grub, 修改配置文件 具体改动哪几行见下

GRUB_DEFAULT=saved
GRUB_SAVEDEFAULT=true
GRUB_TIMEOUT_STYLE=menu
GRUB_TIMEOUT=2
GRUB_RECORDFAIL_TIMEOUT=2
```

每个配置项具体含义解释:

1. `GRUB_DEFAULT=saved`：启用记忆上次选择
2. `GRUB_SAVEDEFAULT=true`：每次选中系统自动保存为下次默认
3. `GRUB_TIMEOUT_STYLE=menu`：避开 os-prober 强制改超时的坑，直接显示菜单
4. `GRUB_TIMEOUT=2`：倒计时 2 秒
5. `GRUB_RECORDFAIL_TIMEOUT=2`：启动失败场景也固定 2 秒，不会跳到 30 秒长等待



## 六、键盘 F 行与 `Fn` 层（`hid_apple` 驱动改写，2026-10-17 已修复）

> 状态：**已修复并实测通过**（2026-10-17）。本节含一次完整的驱动层取证，以及 **F 行 / `Fn` 层的完整键码映射表**（备查）。
> ⚠️ 与 §一–三 不同，**本节改的是内核模块参数**，要提权 + 重启一次 —— 本文里唯一的非用户级设置。
> 证据分级（沿用当时那份取证文档的约定）：**[实测]** = 本机读到/抓到的原始数据；**[外部]** = 非本机取证；**[推断]** = 由前两者推出，未直接观测。

### 6.1 起因与结论

**起因**：在 `/home/archer/code/leetcode` 里按 **F5** 起不了 C++ 调试 —— 屏幕底部弹出 GNOME 的键盘背光 OSD，VS Code 毫无反应（`Ctrl+F5` 不调试运行同样不行）。

**结论：不是 VS Code，也不是键盘固件，是内核驱动 `hid_apple` 把整个 F 行改写了。**

| # | 事实 | 分级 |
|---|---|---|
| 1 | A87 固件 USB 枚举时上报 `VID:PID = 05ac:024f`（苹果厂商号） | [实测] |
| 2 | `hid_apple` 的匹配表**逐字包含** `05ac:024f`，设备因此被它接管（而非通用 `hid-generic`） | [实测] |
| 3 | 该模块 `fnmode` 默认 `3 = auto`，对 USB 键盘解析为**多媒体键优先**：直接按 F1–F12 出多媒体/系统键，`Fn+F1–F12` 才是标准 F 键 | [实测] |
| 4 | 于是 F5 被翻译成「键盘背光减」，VS Code 全程收不到 `KEY_F5` | [实测] |
| 5 | 同一颗键盘在 Windows 下 F5 正常 —— Windows 的 HID 栈不按 VID/PID 套苹果规则 | [外部] |

**修复**：`fnmode=2`（fkeysfirst）—— 直接按 F1–F12 就出标准功能键。**已于 2026-10-17 落地并实测通过**（§6.5）。

### 6.2 现象

| # | 现象 |
|---|---|
| 1 | 光标在 VS Code 编辑器里按 **F5** → 屏幕**底部居中弹图标**（GNOME 键盘背光 OSD），VS Code 毫无反应 |
| 2 | 按 **Fn+F5** → 输出 `Super+Space`，触发 GNOME 切换输入源（**不是 F5**） |
| 3 | 按键时**焦点一直在代码编辑器里** —— 不是集成终端吃掉了按键 |
| 4 | 长按 `Fn+W` 3 秒切 Win/Mac 模式、拔插 USB 重新枚举，键码行为**完全不变**（§6.3.3） |
| 5 | **Windows 下同一颗键盘 USB 直连：F5 正常刷新网页、VS Code F5 可启动调试** **[外部]** |

### 6.3 根因证据

#### 6.3.1 `hid_apple` 逐字匹配这个 VID/PID

```
$ modinfo hid_apple | grep -i 'p0000024f'
alias:          hid:b0005g*v000005ACp0000024F
alias:          hid:b0003g*v000005ACp0000024F

$ udevadm info -q all -p /sys/bus/hid/devices/0003:05AC:024F.0003
E: DRIVER=apple
E: HID_NAME=A87 Keyboard A87 Keyboard
```

不是「沾了 Apple 厂商号的边」，是**逐字匹配** `05ac:024f`。两个 HID 接口都挂在 `apple` 驱动上。

> **两处容易搞反的地方**：
> ① 模块叫 `hid_apple`，但注册的**驱动名是 `apple`** —— 路径是 `/sys/bus/hid/drivers/apple/`，查 `.../drivers/hid_apple/` 会得到「目录不存在」的假象。
> ② **不是「缺少厂商 Linux 驱动」** —— 通用 `hid-generic` 本就不需要厂商单独写驱动。问题恰恰相反：是**多了一个**驱动（`hid_apple`）抢着接管了它。

#### 6.3.2 `fnmode` 的语义

```
$ cat /sys/module/hid_apple/parameters/fnmode                            →  3

$ modinfo hid_apple | grep fnmode
parm: fnmode:Mode of fn key on Apple keyboards
      (0 = disabled, 1 = fkeyslast, 2 = fkeysfirst, [3] = auto, 4 = fkeysdisabled) (uint)
```

方括号 `[3]` 是**内核默认值**。本机原状 = `auto`，对 USB 键盘解析为「多媒体键优先」。

#### 6.3.3 `Fn+W`、拔插 USB 都改不了

| | Mac 模式 | Win 模式（`Fn+W` 长按 3 秒） | Win 模式 + 拔插 USB |
|---|---|---|---|
| 普通 F5 | 背光减 | 背光减（未变） | 背光减（仍未变） |
| `Fn+F5` | 裸 `Super` → Activities 总览 | `Super+Space` | `Super+Space`（未变） |
| USB VID/PID | `05ac:024f` | `05ac:024f` | `05ac:024f`（未变） |

拔插确实触发了重新枚举（USB 设备号 005 → 010），但描述符一字未变。[实测]

**[推断]** `Fn+W` 只影响键盘固件自身的 Fn 层修饰行为，而改写发生在 `hid_apple` 驱动层 —— 两者不在同一层，所以怎么切都没用。

**旁注**：这个 Win/Mac 设置**不持久** —— 重启（USB 断电重新枚举）后回到 Mac 模式，表现为 `Fn+F5` 又变回裸 `Super`（触发 Activities 总览）。本次修复**不依赖它**。

#### 6.3.4 `wev` 键码实测（决定性）与 GNOME 的拦截

修复**前**，在 VS Code 之外抓原始事件（方法见 §6.8；操作为「普通 F5 ×3 → 点窗口 → Fn+F5 ×3」）：

```
[wl_keyboard] key: 237; state: 0 (released)   sym: XF86KbdBrightnessDown (269025030)   ← 普通 F5 ×3
[wl_keyboard] key: 472; state: 1 (pressed)    sym: XF86Fn  (268964304)                 ← Fn 键
[wl_keyboard] key: 133; state: 1 (pressed)    sym: Super_L (65515)                     ← Fn+F5 ×3
[wl_keyboard] key:  65; state: 0 (released)   sym: space   (32)
```

- `sym:` 取自**合成器自己的 keymap**，权威。`F5` 这个符号在整个抓包里出现 **0 次**。
- 普通 F5 只有 `released`、没有 `pressed` → **[推断]** pressed 被合成器抓走了（GNOME 把该键绑成了全局动作）；同包里 `space` 也是同样形态，而 `space` 正是 `Super+Space` 的一半 —— 两个独立样本互证。
- 与之对应的 GNOME 绑定（`gsettings` 实测，与上面的 sym **逐字相同**）：

```
org.gnome.settings-daemon.plugins.media-keys keyboard-brightness-down-static ['XF86KbdBrightnessDown']
org.gnome.settings-daemon.plugins.media-keys keyboard-brightness-up-static   ['XF86KbdBrightnessUp']
```

- `gsd-power` 的报错互证（台式机没有可调背光设备）：`gsd_power_backlight_abs_to_percentage: assertion 'max > min' failed`

### 6.4 已排除的假设（配置层，全部实测）

| # | 假设 | 取证方式 | 结果 |
|---|---|---|---|
| 1 | 没装 C/C++ 扩展，`cppdbg` 类型不认 | `ls ~/.vscode/extensions/` | `ms-vscode.cpptools-1.34.4-linux-x64` 在位 → 排除 |
| 2 | 用户自己把 F5 绑去别处了 | `cat ~/.config/Code/User/keybindings.json` | 只有 `shift+enter`、`ctrl+c`、`ctrl+v` 三条，均为终端语义 → 排除 |
| 3 | 某个扩展抢了 F5 | 扫 35 个扩展的 `contributes.keybindings` | **无任何扩展**注册 F5 → 排除 |
| 4 | GNOME 全局快捷键占用裸 F5 | `gsettings list-recursively` | 只有 `mutter: switch-to-session-5 = <Ctrl><Alt>F5` → 排除 |
| 5 | `.vscode` 放错层级 / 配置语法坏了 | workspaceStorage + `json.tool` | 打开的文件夹确是 `/home/archer/code/leetcode`，5 个 JSON 全合法 → 排除 |

> 这 5 条的意义：**把「配置层」整个排干净之后，剩下的解释只能是驱动/硬件层** —— 这是当时定位到 `hid_apple` 的路径，也是「先穷尽低成本假设、再动内核」这个顺序的价值。VS Code 侧的工作区文件见 §6.9。

### 6.5 修复（已实施）

```bash
# 1) 写入持久配置
sudo tee /etc/modprobe.d/hid_apple.conf <<'EOF'
options hid_apple fnmode=2
EOF
# 2) 仅当开机能用到键盘（如 LUKS 输密码）才必要，桌面场景可省
sudo update-initramfs -u
# 3) 重启
sudo reboot
```

**为什么选 `2`**：只有 `2 = fkeysfirst` 是「直接按出标准 F 键」；`4 = fkeysdisabled` 是反向的（多媒体优先且 `Fn` 也拿不到 F 键）；`0 = disabled` 语义模糊，显式写 `2` 最稳。

> 本机 `sudo` 是 `sudo-rs`、askpass 不可靠 —— 提权注意事项见 [02-install-software.md](02-install-software.md) §五。以上是在真实终端里跑的。

**验证结果**（重启后逐项核对）：

| 检查项 | 结果 |
|---|---|
| `/etc/modprobe.d/hid_apple.conf` 内容 | `options hid_apple fnmode=2` |
| `/sys/module/hid_apple/parameters/fnmode` | **`2`** ← 配置已生效 |
| `hid_apple` 是否仍接管键盘 | 是（`0003:05AC:024F.0003` / `.0004` 都在 `drivers/apple/` 下） |
| `wev` 实测普通 F5 | **`sym: F5`**，keycode `71`（= evdev `63` = `KEY_F5`），3 组完整 press/release |
| VS Code 内按 F5 | **调试正常启动** ← 最初的目标达成 |

| | 修复前 | 修复后 |
|---|---|---|
| 普通 F5 的 sym | `XF86KbdBrightnessDown` | **`F5`** |
| 事件形态 | 只有 `released`（press 被 GNOME 抓走） | **press/release 成对**，无人拦截 |

**代价（已接受）**：整行 F 键翻转成标准 F1–F12，**音量 / 静音 / 亮度 / 键盘背光全部退到 `Fn+`**。

**当时评估过、未采用的方案**：

| 方案 | 做法 | 为什么没选 |
|---|---|---|
| `keyd` 重映射 | 把 `kbdillumdown` 映射成 `f5`，在更低的 evdev 层翻译 | 需常驻守护进程，为一个键引入新组件 |
| 只改 VS Code 快捷键 | 调试起始绑到 `ctrl+shift+alt+d` 等非 F 行的键 | 只治 VS Code，F 行在别处照样错乱 |
| 临时应急 | `Ctrl+Shift+D` 开 Run and Debug 面板 → 点 ▶ | 零改动，但每次都要多点一次 |

**也没走「运行中 `modprobe -r` 热重载」**：本机只有 A87 一颗键盘，卸载模块期间它会被解绑；正常会立刻被 `hid-generic` 接管，**万一没接上，跑着的系统就没有键盘输入了**。走重启不存在这个窗口 —— 启动时模块带新参数加载，即使加载失败也有 `hid-generic` 兜底。

### 6.6 F 行与 `Fn` 层的完整映射（2026-10-17 实测）

> ⚠️ **2026-12-03 起输入法为微信拼音(vtype-linux)**,rime 保留安装;见 [11-voice-input.md](11-voice-input.md)。本节里 `Fn+F5` / `Fn+F6` 与 ibus 的结论是**历史记录**：`Fn+F6` 发出的 `Ctrl+Space` 不再触发中英切换；现在中英切换用左/右 Shift，标点默认半角。

修复后，**不按 `Fn`** 直接按 F1–F12 就是标准功能键；下表是 **`Fn+` 那一层** —— 它仍是 `hid_apple` 的「多媒体优先」层，**映射本身一字未改**，只是退到了需要按 `Fn` 才够得着的位置。

- **抓取条件**：`fnmode=2`；键盘处于 **Win 模式**（按过 `Fn+W`）；`stdbuf -oL wev -f wl_keyboard`；用户按 `Fn+F1` … `Fn+F12`，每键两次。
- **读法**：`wev` 的 `key:` 数值 = xkb keycode = **evdev 码 + 8**；evdev 名查 `/usr/include/linux/input-event-codes.h`，`sym` 对称关系查 `/usr/share/X11/xkb/symbols/inet`。

| 键 | sym（实测） | wev `key:` | evdev / 内核名 | 语义 | 实按效果 |
|---|---|---|---|---|---|
| `Fn+F1` | `XF86MonBrightnessDown` | 232 | 224 `KEY_BRIGHTNESSDOWN` | 屏幕亮度减 | ⛔ 无反应 —— 本机 `/sys/class/backlight/` **为空**，没有可调背光的显示面板 |
| `Fn+F2` | `XF86MonBrightnessUp` | 233 | 225 `KEY_BRIGHTNESSUP` | 屏幕亮度加 | ⛔ 同上（显示器亮度得用显示器自己的 OSD 调） |
| `Fn+F3` | `XF86LaunchA` | 128 | 120 `KEY_SCALE`「AL Compiz Scale (Expose)」 | 显示所有窗口（Exposé） | ⛔ 无反应 —— GNOME 没绑这个 sym |
| `Fn+F4` | `XF86LaunchB` | 212 | 204 `KEY_ALL_APPLICATIONS`「AC Desktop Show All Applications」 | 显示应用（Launchpad） | ⛔ 无反应 —— 同上 |
| `Fn+F5` | `Super_L`(133) + `space`(65) | 133 / 65 | 125 `KEY_LEFTMETA` / 57 `KEY_SPACE` | GNOME 切换输入源 | ⚠️ 绑定在，但**当前只配了 1 个输入源**，切无可切 → 无感 |
| `Fn+F6` | `Control_L`(37) + `space`(65) | 37 / 65 | 29 `KEY_LEFTCTRL` / 57 `KEY_SPACE` | 中英切换（当时为 ibus-rime） | ❓ **未实测**，见 §6.7 |
| `Fn+F7` | `XF86AudioPrev` | 173 | 165 `KEY_PREVIOUSSONG` | 上一曲 | ✅ 生效 |
| `Fn+F8` | `XF86AudioPlay` | 172 | 164 `KEY_PLAYPAUSE` | 播放 / 暂停 | ✅ 生效 |
| `Fn+F9` | `XF86AudioNext` | 171 | 163 `KEY_NEXTSONG` | 下一曲 | ✅ 生效 |
| `Fn+F10` | `XF86AudioMute` | 121 | 113 `KEY_MUTE` | 静音 | ✅ 生效 |
| `Fn+F11` | `XF86AudioLowerVolume` | 122 | 114 `KEY_VOLUMEDOWN` | 音量减 | ✅ 生效 |
| `Fn+F12` | `XF86AudioRaiseVolume` | 123 | 115 `KEY_VOLUMEUP` | 音量加 | ✅ 生效 |

**三条读表须知**：

1. **这一层就是苹果键位布局**（F1/F2 亮度、F3 Mission Control、F4 Launchpad、F7–F12 播放与音量），与 §6.3 的 `hid_apple` 结论自洽 —— 也再次说明**映射是驱动写死的，键盘模式切不动它**。
2. **`Fn+F5` / `Fn+F6` 不是 F 行媒体键**，而是键盘固件**直接合成**的 `Super+space` / `Control+space`。判据：`Fn` 自身的 press/release（`key: 472`）**只包住 F1–F4 和 F7–F12 两段，没包住 F5/F6** —— 说明固件在这两个键上没走内核的 F 行翻译。它们又恰好命中两个真实绑定（`gsettings` 实测）：

```
org.gnome.desktop.wm.keybindings switch-input-source           ['<Super>space', 'XF86Keyboard']
org.freedesktop.ibus.general.hotkey  trigger                   ['Control+space', 'Zenkaku_Hankaku', ...]
```

   当时本机 `ibus-daemon` + `ibus-rime` 在跑。**`Fn+F5` 无感的原因**：`org.gnome.desktop.input-sources sources` 只有一项 `[('ibus', 'rime')]` —— 切换输入源要在多个源之间循环，只配一个就是空操作（`mru-sources` 里还留着 `libpinyin`、`xkb:cn` 的历史记录，说明以前配过、后来删了）。当前已改用 fcitx5，ibus 整套(含 ibus-rime)于 2026-12-03 卸载，见 [11-voice-input.md](11-voice-input.md)。

3. **press 被吞的规律**：F1/F2/F7/F8/F9/F11/F12 在 `wev` 里**只有 `released`、没有 `pressed`**；F3/F4/F10 则是完整的 press+release。F3/F4 无绑定 → 完整，这条自洽；**[推断]** 其余是命中了 keybinding 的键，press 被 mutter 消费、release 仍转发给客户端（形态与修复前普通 F5 完全一致）。

### 6.7 未闭合项与已知怪癖

| 项 | 状态 |
|---|---|
| **`Fn+F6` 到底能不能切中英** | **未实测**。它发 `Ctrl+Space`，ibus 的 `trigger` 配置里确实有 `Control+space`，**但抓包里 `space` 的 press 没被任何东西吞掉**（对比真被系统接管的媒体键，press 全被吞）—— 这暗示 GNOME/Wayland 下 ibus 的热键**可能没生效**。判定方法：在任意输入框按 `Fn+F6` 再打 `nihao`，出中文即生效 |
| **`Fn+F10` 的 press 未被吞** | `XF86AudioMute` 明明有绑定（`volume-mute-static = ['XF86AudioMute']`）却没被吞，与相邻的音量键**不一致**，机制未解释（动作照常触发，用户无感） |

### 6.8 取证工具：`wev`

```bash
sudo apt install wev        # 需在真实终端执行（sudo 无法在无终端环境下认证）
stdbuf -oL wev -f wl_keyboard > /tmp/wev.log 2>&1
# 点击 wev 的空白窗口拿到焦点 → 按待测键 → 看 sym: 字段
```

`wev` 运行**不需要 root**，也不需要把用户加进 `input` 组（那是长期扩大攻击面）。本机 `libinput` 与 `evtest` **未安装**。

⚠️ **重定向到文件时必须加 `stdbuf -oL`**（踩过）：输出重定向后 stdout 由行缓冲变成 **4 KiB 块缓冲**，此刻用 `SIGTERM` 停 `wev`，缓冲区里没落盘的内容**直接丢弃**。第一次抓包正好停在 4096 字节（末行是半个 `[`），`Fn+F5`…`Fn+F12` 全部无声消失 —— 现场看起来像「键盘根本没发事件」，**是抓包工具吃掉了数据，不是硬件或驱动的问题**。

`-f wl_keyboard` 只留键盘事件，日志干净；`leave`/`enter` 仍会打印（`-f` 是按接口过滤，不是按事件类型）。

> **本机只有一颗真键盘** —— 别被另外三个带 `kbd` handler 的 HID 设备带偏（它们的名字里也有 "Keyboard"/"Audio"）：

| 系统名 | USB ID | 实际是什么 |
|---|---|---|
| `A87 Keyboard` | `05ac:024f` | **唯一一颗键盘**（被 `hid_apple` 接管） |
| `Compx 2.4G Dual Mode Mouse Keyboard` | `260d:1087` | 鼠标（名字里的 "Mouse Keyboard" 是 dongle 的复合设备名） |
| `V13U PRO` | `0d8c:0147` | C-Media 芯片 → 音频设备 |
| `BlueTrm UGREEN CM564 USB Audio` | `2b89:0234` | USB 音频（耳机） |

### 6.9 相关文件

| 文件 | 作用 |
|---|---|
| `/home/archer/code/leetcode/.vscode/launch.json` | 调试配置（`cppdbg` + `gdb`；`program` 指向 `${workspaceFolder}/${fileBasenameNoExtension}.out`） |
| `/home/archer/code/leetcode/.vscode/tasks.json` | 构建当前文件（`g++ -g -O0 -std=c++17 -Wall`，默认构建任务） |
| `/home/archer/code/leetcode/.vscode/c_cpp_properties.json` `settings.json` `extensions.json` | IntelliSense 头文件路径 / C++ 标准 / 推荐扩展 |
| **`/etc/modprobe.d/hid_apple.conf`** | **本节改动的落点**：`options hid_apple fnmode=2`（§6.5） |

> 该工作区的 `.vscode/` 被 `/home/archer/code/leetcode/.gitignore` 第一条忽略，**不进 git**。

---

## 七、GNOME Shell 概览窗口标题常显与大号醒目样式（2026-12-28）

**需求**：Ubuntu 桌面（GNOME Shell 50.1 / Wayland）概览里同时开两个 Antigravity IDE 窗口时，标题默认只悬停显示且样式普通；希望所有窗口标题**始终显示**、字体比原默认大 50%、颜色更醒目。

**现状与实现**：GNOME Shell 没有对应的内置开关——`WindowPreview`（`resource:///org/gnome/shell/ui/windowPreview.js`）把标题 `St.Label` 初始 `visible: false`，仅由悬停/聚焦触发的 `showOverlay()` / `hideOverlay()` 切换。本机通过自建本地扩展实现：

- 扩展目录：`~/.local/share/gnome-shell/extensions/always-show-window-titles@archer.local/`（dotfiles 副本 `dotfiles/gnome-shell-extensions/always-show-window-titles@archer.local/`）
- `extension.js`：导入 shell 的 `WindowPreview` 模块，替换 `WindowPreview.prototype._init`、`showOverlay`、`hideOverlay`，让 `_title` 始终 `show()` 且 `opacity = 255`（关闭按钮仍保留原悬停显示/隐藏与窗口缩放行为）；并在 `Main.overview` 的 `showing` / `shown` 信号后扫描已有预览，兜底处理启用前已创建的实例。
- `stylesheet.css`：覆盖 `.window-caption`，字号 `1.275em`（由 1.5em 缩小 15%）、常规字重 `font-weight: 400`、浅灰白文字 `#f3f4f6`、深灰玻璃底 `rgba(24, 26, 31, 0.74)`、无黄色描边（改为极细 10% 白高光 `border: 1px solid rgba(255, 255, 255, 0.10)`）、小圆角 `8px`、紧凑内边距 `3px 12px`、极轻投影 `0 1px 3px rgba(0,0,0,0.25)`，不加文字阴影——保持 GNOME 原生克制感，同时在浅/深壁纸下均保持可读性。
- `metadata.json`：`uuid` 为 `always-show-window-titles@archer.local`，`shell-version` 为 `["50"]`。

**启用与验证**：GNOME Shell 仅在启动时扫描用户扩展目录，因此已将 UUID 加入 `gsettings` 的 `org.gnome.shell enabled-extensions`，**需注销并重新登录（或整机重启）后生效**。重登后可用 `gnome-extensions info always-show-window-titles@archer.local` 确认状态为 `ENABLED` / `ACTIVE`；打开概览即可看到两个窗口标题同时常显。

**调整与回滚**：

- 修改字体/颜色：编辑上述扩展目录的 `stylesheet.css`（已修改时执行 `gnome-extensions disable always-show-window-titles@archer.local && gnome-extensions enable always-show-window-titles@archer.local` 即可热重载样式，无需注销；旧版文档里“必须注销重登”仅首次安装扫描扩展目录时适用）。
- 回滚：`gsettings set org.gnome.shell enabled-extensions "['ding@rastersoft.com', 'ubuntu-dock@ubuntu.com', 'tiling-assistant@ubuntu.com', 'kimpanel@kde.org']"`，并删除该扩展目录，注销重登即可恢复原悬停标题行为。

---

## 附：本文档的合并历史（2026-10-14 / 2026-10-17）

### 2026-10-14：原三份文档并入本文

编号取最早那份。旧文件名留档于此，便于按旧名检索：

| 旧文件名 | 首次写出 | 现在的位置 |
|---|---|---|
| `4-power-and-fans.md` | 10-12 13:29 | §一、§四 |
| `6-terminal-keys.md` | 10-13 02:24 | §二 |
| `8-window-session-restore.md` | 10-14 01:34 | §三 |

> 并入的理由与新规矩见 [README.md](README.md) 开头「文档索引」下的编号规矩那两段。

### 2026-10-17：并入键盘 F 行取证（来自 leetcode 工作区）

`/home/archer/code/leetcode/.vscode/f5-debug-issue.md`（10-17 写出）并入 **§六**；**并入后原文件已删除**。

它**不是**本目录的编号文件 —— 那份取证随「VS Code 里 F5 起不了调试」这个问题写在 leetcode 工作区里，
根因查清后发现落点是**本机的内核键盘驱动**（不是 VS Code），属于本机设置，故并入本文。
原文档里的 `wev` 取证方法与 F 行/`Fn` 层映射表一并保留（§6.6、§6.8）。
