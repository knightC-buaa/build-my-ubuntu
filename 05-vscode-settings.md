# VS Code(本机 `~/.config/Code`)全部配置——迁移记录与后续改动

> **状态:Windows 迁移已完成(2026-10-13)。** 遗留的三项运行时(JDK / `pwsh` / conda)本次不装,用到时再装。
> **本文此后是本机 VS Code 全部内容的归属文档** —— 按 [README.md](README.md) 里「同一主题并入已有文档,不新开文件」那条规矩,
> 迁移记录、后续每一次配置改动、快捷键、AI 补全开关都记在这里。**现状以实际文件为准**,本文只记「在哪、为什么、哪些改不动」。
> 本文件 2026-10-16 由 `5-vscode-migration.md` 改名而来(旧名只剩「迁移」一层含义,装不下实际范围);经过见 [README.md](README.md) 的改名注。

## 本文导航

| 节 | 内容 |
|---|---|
| §一–§三 | 为什么 Settings Sync 没带过来、迁移当时的关键事实、Windows→Linux 路径映射 |
| §四–§六 | 逐项适配(46 键里的 8 处改动)、33 个扩展、没迁的项及理由 |
| §七–§八 | 迁移当天的验证、本次不做的事 |
| §九 | 补记:装 `clang-format` 与 `.clang-format` 落位 |
| §十 | 补记:开机自启相关的 `window.newWindowDimensions` |
| **§十一** | **补记:AI 补全的两个来源与三档切换(`use-*`)、快捷键现状** |
| **§十二** | **补记:等宽字体与 0/O 区分(`editor.fontFamily` / `fontLigatures`)** |
| **§十三** | **补记:Alt+Tab 切回后 webview 输入框被 VSCode 菜单抢焦点(`customMenuBarAltFocus` / `enableMenuBarMnemonics`)** |
| **§十四** | **补记:卸载 Java 相关扩展(`redhat.java` + 6 个 `vscjava.*`)** |

---

## 一、先说结论:为什么自带的 Settings Sync 没把配置带过来

不是「没登录」,是**云端那份已经被这台新机器覆盖了**。证据在 `~/.config/Code/User/sync/*/lastSync*.json`:

| 同步组 | 云端 ref | 含义 |
|---|---|---|
| `settings` / `keybindings` / `snippets` / `tasks` / … | `"0"` | **从未同步过** —— 云端就没有这些数据 |
| `extensions` | `9927d592-…`(有值) | 有数据,但… |

关键在于后者的 `syncData.machineId` = **`82c55480-c6c3-40cf-b208-c9e013107f3a`**,而本机 `~/.config/Code/machineid` **一模一样**。
machineId 是**每台机器**独有的 —— 说明云端那份扩展列表是**本机(新 Linux)第一次登录时推上去的**,Windows 那份在云端已经不存在了。

> 那份列表里除了 VS Code 自带的内置扩展(`vscode.* 10.0.0`),只有 `github.copilot-chat`、`ms-vscode.js-debug` 等本来就随发行版附带的条目 —— 也印证了它是「一台干净新装的 VS Code」推上去的。

**所以云端无货可捞,只能走磁盘。** 而磁盘上真正的配置不在 C 盘:

- `C:\Users\Administrator\.vscode` → 符号链接 → `C:\CDiskMigration\VSCode\dot-vscode`
- `C:\Users\Administrator\AppData\Roaming\Code` → 符号链接 → `C:\CDiskMigration\VSCode\Roaming-Code`
- 但 **`C:\CDiskMigration` 在 C 盘上已不存在**(实测 `test -d` 为假),这两个链接是**悬空的**

真身在 **D 盘**(`nvme0n1p4`)的 `CDiskMigration/VSCode/` 下 —— 也就是本文的迁移来源。

> 附带发现:除 C 盘外,**D 盘不会开机自动挂载**,本次是执行时临时 `udisksctl` 挂上来的。
> 那个悬空链接意味着**回 Windows 开 VS Code 也会看起来「配置全丢了」**,得先把 `CDiskMigration` 放回 C 盘或重建 junction。

---

## 二、关键事实(执行当时核实)

| 项 | 事实 |
|---|---|
| 本机 VS Code | **`1.141.0`**(`2a59476c`,x64),`/usr/share/code/code`,`/usr/bin/code` |
| 迁移前本机状态 | **几乎是空的** —— 无 `settings.json`、无 `keybindings.json`、`snippets/` 为空、只有 **2** 个扩展(`anthropic.claude-code`、`ms-ceintl.vscode-language-pack-zh-hans`) |
| Windows 侧版本 | 未知(无 `.vscode/cli` 内容),但扩展版本普遍晚于本机内置版 |
| Windows 配置真身 | `/run/media/archer/4E5CA2D95CA2BB5B/CDiskMigration/VSCode/`(`Roaming-Code/` + `dot-vscode/`) |
| Windows 扩展数 | **33** 个(不含 `extensions.json`) |
| 语言环境 | 两边都是 `zh-cn`:Windows 在 `argv.json` 的 `locale`,本机已在 CLI 安装语言包 |
| Marketplace 可达性 | **直连/代理均通**(`httpproxy=127.0.0.1:7890`,FlClash)`code --install-extension` 实测可用,单个约 10–15 s |

---

## 三、路径映射(Windows → Linux)

| Windows | Linux |
|---|---|
| `D:\CDiskMigration\VSCode\Roaming-Code\User\settings.json` | `~/.config/Code/User/settings.json` |
| `…\User\keybindings.json` | `~/.config/Code/User/keybindings.json` |
| `…\User\snippets\{cpp,go}.json` | `~/.config/Code/User/snippets/` |
| `D:\CDiskMigration\VSCode\dot-vscode\extensions\`(33 个) | `~/.vscode/extensions/`(按 ID 重装,非拷贝) |
| `…\dot-vscode\argv.json` | `~/.vscode/argv.json`(**未动**,见 §六) |

> 注意 C 盘侧路径不是 `C:\Users\Administrator\AppData\Roaming\Code` —— 那只是指向 D 盘的悬空链接。

---

## 四、逐项适配(32 处设置里的 8 处改动)

`settings.json` 共 **46** 个顶层键,用「在原文上定点替换」的方式生成(不是重写),**长串(如 clang-format 风格)原样保留**,改动仅以下 8 处:

| Windows 原值 | Linux 现值 | 为什么 |
|---|---|---|
| `update.enableWindowsBackgroundUpdates: true` | **删除** | Windows 专属开关,Linux 无对应项 |
| `terminal.integrated.defaultProfile.windows: "Git Bash"` + `profiles.windows{...}`(4 个 profile,含 `D:\Program Files\Git\bin\bash.exe`) | `terminal.integrated.defaultProfile.linux: "bash"` | Windows 终端 profile **整体不可移植**;Linux 上 bash 就是对应物。**未**照搬 `--login -i` 参数 —— 本机个人配置在 `~/.archer.bashrc` 且由 `~/.bashrc` source,登录 shell 会改变加载路径,故按 VS Code 默认的交互式非登录 bash 走 |
| `clang-format.executable: "D:\\Program Files\\clang-format-16.0.0-win64.exe"` | `"/usr/bin/clang-format"` | apt 包路径;已装 **21.1.8** 并实测可用 → §九 |
| `python.defaultInterpreterPath: "F:\\ML_Env\\miniconda3\\python.exe"` | `"/usr/bin/python3"` | 本机**没有** conda(见 §五);先指系统 python,建 venv/conda 后再改 |
| `python.condaPath: "F:\\…\\conda.exe"` | **删除** | 同上 |
| `python.autoComplete.extraPaths: ["F:\\ML_Env\\miniconda3\\Lib\\site-packages", …]` | **删除** | Windows conda 专有路径 |
| `python.analysis.extraPaths`(同上) | **删除** | 同上 |
| 首行注释 `// ? C:\Users\localuser\…\settings.json` | 换成 Linux 路径 + 来源说明 | 原文连用户名都是旧的(`localuser`) |

**原样保留**(可移植,无需改):`editor.fontSize: 18`、`wordWrap: on`、`files.autoSave: onWindowChange`、`formatOnSave` 三件套、
`C_Cpp.clang_format_fallbackStyle`(长串)、`better-comments.tags`(6 条)、`doxdocgen.*`(工作用作者模板)、
`remote.SSH.remotePlatform{centos-7, alma-10}`、`security.workspace.trust.untrustedFiles: open`、各类字号、`workbench.colorTheme: "Dark+"` 等。

> **2026-10-17 补改**:`update.mode` 由迁移来的 `"start"` 改为 **`"manual"`**。
> 起因:本机升级已改由 apt 每日自动执行(机制、落点、验证见 [02-install-software.md](02-install-software.md) §四「VS Code 自动更新」,SSOT 在那里),
> 那就不必让它每次启动自查、再弹一个「可下载更新」**等你手点** —— 而手点下去走的是 `@vscode/sudo-prompt` 提权,正是本机最不稳的那条路。
> `manual` 只是关掉自动检查,**手动入口保留**:需要时从「帮助 → 检查更新」自查。
> 改完**未重启即生效**(实测日志):`update#ctor - manual checks only; automatic updates are disabled by user preference`。

### 另外三样
| 项 | 处理 |
|---|---|
| `keybindings.json` | **原样拷贝** —— 只有 1 条:`shift+enter` 在终端里发送 `ESC\r`,纯按键、无路径 |
| `snippets/cpp.json`、`snippets/go.json` | **原样拷贝** —— 纯代码片段(`coutcc` / `#includecc` / `pln` / `plf`) |
| 33 个扩展 | **按 ID 重装**,不拷贝目录 —— Windows 那份含 `-win32-x64` 原生二进制,直接搬过来必坏 |

---

## 五、扩展:33 个全部到位

> 注:本节记录的是 2026-10-13 迁移当时的状态;2026-12-31 已卸载 Java 相关扩展,当前状态见 §十四。

用 `code --install-extension <ID>` 逐个装,Marketplace 自动挑 Linux 构建。结果:

- **33 / 33 全部成功**(`code --list-extensions` 现在 **34** 条)
- 多出的第 34 条是 `ms-python.vscode-pylance@2026.4.1` —— `ms-python.python` 的**自动依赖**,非人工添加
- 平台相关的几个已换成本地构建:如 `ms-python.python`(Windows 是 `-win32-x64`,本机无后缀)、`ms-vscode.cpptools`、`redhat.java`、`ms-python.debugpy`
- 两个本机已有、未重复安装:`anthropic.claude-code@2.1.296`、`ms-ceintl.vscode-language-pack-zh-hans`(本机 `1.131` 比 Windows 的 `1.130` 更新)

清单(与原 Windows 侧一一对应):`aaron-bond.better-comments` · `cschlosser.doxdocgen` · `foxundermoon.shell-format` · `jeff-hykin.better-cpp-syntax` · `mechatroner.rainbow-csv` · `moshfeu.compare-folders` · `ms-python.{black-formatter,debugpy,isort,python,vscode-python-envs}` · `ms-vscode-remote.{remote-ssh,remote-ssh-edit}` · `ms-vscode.{cmake-tools,cpp-devtools,cpptools,cpptools-extension-pack,cpptools-themes,makefile-tools,powershell,remote-explorer}` · `redhat.java` · `shd101wyy.markdown-preview-enhanced` · `vscjava.{vscode-gradle,vscode-java-debug,vscode-java-dependency,vscode-java-pack,vscode-java-test,vscode-maven}` · `xaver.clang-format` · `yzane.markdown-pdf`

> **装了 ≠ 能用**。其中 2 类扩展的**运行时**本机还没有,用到时再装:
> Java 全家桶要 **JDK**、`ms-vscode.powershell` 要 **pwsh**。
> `yzane.markdown-pdf` 首次使用会去抓 Chromium(走代理)。
> `xaver.clang-format` 依赖的 `clang-format` **已装好并验证** → §九。

---

## 六、没迁的,以及为什么

| 项 | 处置 | 理由 |
|---|---|---|
| 53 个 `workspaceStorage/` 记录 | **不迁** | 记的是 Windows 上的工作区路径(`F:\…`),本机实际用的是 `~/code/**`,对不上 |
| `History/`(文件编辑历史) | **不迁** | 同上,按路径索引 |
| `globalStorage/state.vscdb`、`storage.json` | **不迁** | 含 `telemetry.machineId`、窗口状态等机器绑定数据 |
| `globalStorage/agent-host-config.json` | **不迁** | Claude Code 扩展的会话态;其中 `defaultShell` 写死 `D:\Program Files\Git\bin\bash.exe`,扩展会按 Linux 重建 |
| `argv.json` | **不动** | 本机已是 `locale: zh-cn`,`crash-reporter-id` 是机器独有的,不应覆盖 |
| `Preferences` | **不动** | 本机 spellcheck 已一致;Windows 多出的 `migrated_user_scripts_toggle` 是一次性迁移标记 |
| `profiles/`、`userDataProfiles` | **不迁** | 实测只有 `profiles/builtin`(空),**没有自定义 profile** |
| `sync/` 云端同步 | **不动** | 见 §一;要不要重新打开同步由你定,重开后本机这份会被推上云端 |
| `ms-ceintl` 语言包版本 | **不动** | 本机 `1.131` 更新,不必降级 |

---

## 七、验证

| 检查 | 结果 |
|---|---|
| `settings.json` 可解析 | JSONC 解析通过,**46** 个顶层键 |
| 无 Windows 残留 | 全表扫描无 `X:\` 盘符、无 `…windows` 键;`clang-format.executable`、`python.defaultInterpreterPath` 均为 `/usr/…` |
| 编码干净 | `settings.json` / `keybindings.json` / 两个 snippet **均无 CRLF** |
| 扩展 | `code --list-extensions` = **34** 条,与 Windows 33 条逐一对齐(+Pylance) |
| 安装日志 | `/tmp/vscode-ext-install.log`:30 条 `exit=0`,无失败 |
| 片段/按键 | 两个 snippet 与 `keybindings.json` 字节数与原文件一致 |
| 只读原则 | 全程只读访问 4 个 Windows 挂载点,未写入 |

> **未做端到端 UI 验证** —— 需要重启 VS Code 后确认设置生效(尤其编辑器字号、终端默认 profile、格式化器)。
> 重启后新设置会自动加载;若 VS Code 当前会话仍在跑,`settings.json` 是热加载的,但**扩展需重启窗口**才会激活。

---

## 八、本次不做

- 不迁任何工作区/历史/机器态数据(见 §六)。
- 不打开 Settings Sync(云端那份已不可信)。
- 不安装 JDK / `pwsh` / conda —— 用到时再装(提权方式见 [02-install-software.md](02-install-software.md) §五)。(`clang-format` 后来装了,见 §九。)
- 不修 C 盘那两个悬空符号链接(那属于 Windows 侧的事,且 C 盘只读)。

---

## 九、补记:装 `clang-format` 与 `.clang-format` 落位(2026-10-13)

`xaver.clang-format` 扩展只是壳,真正干活的是 **`clang-format` 可执行文件 + 一份 `.clang-format` 样式**。两件都办了。

### 1. 装可执行文件

```bash
pkexec apt-get install -y clang-format
```

→ `/usr/bin/clang-format` = **21.1.8**(`clang-format` wrapper `1:21.1.6-71` + `clang-format-21` `1:21.1.8-6ubuntu1`),与 §四 里 `clang-format.executable` 写死的路径一致。

### 2. Windows 侧有「两份不同」的 `.clang-format`,按你的选择取了**旧**的那份

| | Windows 位置 | mtime | 差异 |
|---|---|---|---|
| 新(未取) | `C:\Users\Administrator\code\archer_preference\clang-format\.clang-format` | 2026-07-04 | `BraceWrapping` 含 `AfterControlStatement: Always` + 全 `true`(**「都换行」**) |
| ✅ **旧(取用)** | `D:\Users-Administrator\Documents\00---code\.clang-format`(根) | **2024-04-28** | `BeforeElse/BeforeWhile/BeforeCatch/AfterCaseLabel: false`(「除类/结构体都不换行」);与同树 `…\archer_preference\clang-format\` 下那份**字节相同**(md5 `3420cc2f…`) |

> 另两处命中的 `.clang-format`(`xaver.clang-format` 扩展自带、`胡光-海贼班` 讲义、golang 第三方源码)**都不是你的**,未取。

### 3. 落位

`~/code/.clang-format`(`644`,**1773 B**,md5 `3420cc2fff7d8ba895b8738c86609b30`)。
clang-format 从**被格式化文件所在目录逐级向上**查找,最近的一份胜出 —— `~/code/**` 用这份。

> ⚠️ **已知不一致**:`~/code/archer_preference/clang-format/.clang-format` **仍是「新」那版**(2026-07-04,md5 `341ae3d1…`,10-12 随 `~/code` 迁入),
> 而它目录上**更近**,会盖住 `archer_preference/**` 下的文件 —— 即现在的实际效果是「`archer_preference` 树内用新样式、树外用旧样式」。
> 要全局统一,那份也得换成旧的(未擅自改)。

### 4. 实测(clang-format 21 是否吃 16 时代写的配置)

| 检查 | 结果 |
|---|---|
| `clang-format --style=file` 解析该配置 | **exit 0,stderr 为空** —— 无 deprecated / 未知选项告警 |
| 向上查找 | 在 `~/code` 下 `--style=file --dump-config` 解析到的正是它(`ColumnLimit 120` / `IndentWidth 4` / `PointerAlignment Left` / `BreakBeforeBraces Custom`) |
| 输出样式 | `if/else` 走 K&R、类与函数换行、4 空格缩进、`int* p` 指针贴左、连续 `#define` 对齐、include 按大小写不敏感排序并分块 —— 均与配置声明一致 |
| 版本声明 | 文件首行自称「要求 clang-format-16.0.0 及以上」,**21 已验证兼容** |

### 5. `C_Cpp.clang_format_fallbackStyle` 已与 `.clang-format` 同步

原值是 Windows 上留下的手写版,和文件**并不一致**:多了个重复键 `BreakBeforeBraces: Linux`,还有个 `Regroup ,` 的多余空格。
现改为**由 `~/code/.clang-format` 自动生成**的一条单行样式(去掉 `Language:` 行与注释后逐行逗号连接),两者此后不会再漂移。

**验证**:用同一份含 include / `#define` / 类 / 模板 / `switch` / 行尾注释的样例,分别以
`--style="<fallbackStyle>"` 与 `--style=file` 格式化 → **输出字节完全相同**,两条命令 stderr 均为空。

> 意义:此键只在**找不到 `.clang-format` 文件时**兜底(C/C++ IntelliSense)。现在 `~/code/**` 走文件、`~/code` 之外走这个键,**两边样式一致**。

---

## 十、补记：开机自启相关的一条设置（2026-10-14）

`settings.json` 末尾新增一个键（**46 → 47** 键）：

```jsonc
// 开机自启脚本会把 VS Code 一起拉起（见 04-ubuntu-settings.md）：新窗口一律最大化
"window.newWindowDimensions": "maximized"
```

**为什么**：给「开机自动恢复工作台」用 —— 开机由一个 autostart 脚本拉起 VS Code，希望窗口直接最大化。
本机 `1.141.0` 的 schema 里该键枚举为 `default | inherit | offset | maximized | fullscreen`，
`maximized` 的官方描述是 "Open new windows maximized."。

**副作用**：以后从终端 `code .` 开的新窗口也会是最大化。

> 本文 §四/§七 里的「**46** 键」是 **2026-10-13 迁移当时**的快照，不改写；现状以本节为准。
> 开机自启那一节（含那条设置的正文） → [04-ubuntu-settings.md](04-ubuntu-settings.md) §3.6。

---

## 十一、补记:AI 补全的两个来源与三档切换(2026-10-16)

### 1. 起因与结论

起因是刷题时嫌 AI「题目刚写完就把答案补出来」,想把幽灵补全关掉;关完发现它确实好用,真正的痛点
只是 **Copilot 免费额度有限**。最终落到的状态:**两个来源并存,终端命令一键切换**。

```bash
use-copilot    # Copilot 补全开、Continue 关 —— 吃免费额度,快(370–900 ms)
use-continue   # Continue(DeepSeek FIM)开、Copilot 关 —— 不计次,慢(约 1 s)
use-basic      # VS Code 两个 AI 补全和 Antigravity 幽灵文本都关 —— 刷题
use-agy        # Antigravity 幽灵补全开（不动 VS Code）
vscode-ai-mode status / antigravity-ai-mode status   # 只看当前状态,不改
```

别名在 `~/.archer.bashrc`;VS Code 侧实现是 `~/.local/bin/vscode-ai-mode`(见 §5),Antigravity 侧是 `~/.local/bin/antigravity-ai-mode`(写 `~/.config/Antigravity IDE/User/settings.json` 的 `editor.inlineSuggest.enabled` 标记块;参数与 `vscode-ai-mode` 对称：`antigravity-ai-mode agy` / `antigravity-ai-mode basic` / `antigravity-ai-mode status`)。`use-copilot`、`use-continue`、`use-agy` 只操作各自的编辑器，互不干扰；`use-basic` 同时关闭两边的 AI 补全。Antigravity 幽灵文本另需模型配置包含 `"modelType": "MODEL_TYPE_CHAT"`，否则会报 `unexpected model type: MODEL_TYPE_UNSPECIFIED`（详见 [antigravity/model-gateway.md](antigravity/model-gateway.md)）。

### 2. 事实核实(全部从本机文件读出,不是文档抄的)

| 项 | 事实 | 出处 |
|---|---|---|
| 补全是谁提供的 | **Copilot**,而且是 VS Code 1.141 **内置**的 `copilot` 扩展(`/usr/share/code/resources/app/extensions/copilot`),不是 Marketplace 装的那个 | 内置扩展目录 |
| 你的 Copilot 档位 | **`free_limited_copilot`** → 免费额度 **2000 次补全/月 + 50 次对话/月**,硬上限 | `~/.config/Code/logs/<时间戳>/window*/exthost/GitHub.copilot-chat/*.log`(每窗口一份,随会话轮转) |
| Copilot 补全实际请求 | `proxy.individual.githubcopilot.com/v1/engines/gpt-41-copilot/completions`,实测 **370–900 ms** | 同上日志的 `[fetchCompletions]` 行 |
| 官方开关命令 | `github.copilot.chat.completions.toggle`(enable / disable 会写 `github.copilot.enable.<语言>`) | 内置扩展 `package.json` |
| Continue | `continue.continue@2.0.0`(linux-x64) | `~/.vscode/extensions/` |
| DeepSeek FIM 端到端 | **HTTP 200、1.18 s** 返回可用解法(样例:LIS) | 用本机 key 直接 `curl` `<apiBase>/beta/completions` |

### 3. 为什么不是「给原生补全换个自有 key」

**这条路走不通。** 1.122 起 Copilot 的 BYOK / Custom Endpoint 已不必登录 GitHub,但**只覆盖 chat / agent**;
幽灵补全(inline suggestions)与 NES **仍然必须登录 Copilot**。想在补全上用自有模型,只能上第三方扩展。

### 4. 为什么是 Continue + DeepSeek FIM

幽灵补全要的是 **FIM**(`POST /completions` 带 `suffix`),不是 `/chat/completions` —— 这一条就卡掉了绝大多数
「中转 API」(它们只代理 chat)。筛完剩下:`Continue`(装机 4.36M、10+ provider、可自定义 FIM 模板)、
`Tabby`(补全最好但需自建服务端)、`CodeGPT`(偏 chat)、`Twinny`(偏本地 Ollama)。选 Continue。

Continue 的四个坑(逐条对着 `out/extension.js` 核对,不是照抄文档):

| 项 | 事实 | 不处理的后果 |
|---|---|---|
| `apiBase` | deepseek provider **自动拼** `<apiBase>/beta/completions` | 写成 `.../beta` → `/beta/beta/...` 静默失败 |
| `roles` | 默认 `[chat, edit, apply, summarize]`,**不含** autocomplete | 不显式写 → 按 Tab 没反应 |
| `modelTimeout` | 默认 **150 ms**,源码是 `stopAfterMaxProcessingTime(gen, modelTimeout*2.5)`,即**硬取消** | DeepSeek 出字约 1 s → **一个字都看不到**。故改 2000 |
| `temperature` | DeepSeek 服务端默认 1.0 | 补全结果发散。故显式压到 0.0 |

另外两条实测结论:

- **`${{ secrets.X }}` 在本地 `config.yaml` 里不生效** —— 那条插值只接在 Continue Hub 的解析链上
  (`extractFQSNMap` → `platformClient.resolveFQSNs`),本地加载不经过它,会把模板字符串当 key 原样发出。
  症状:401 报错里出现 `****Y}}`(模板尾巴)。**结论:key 直接写在 `~/.continue/config.yaml`,权限 600**;
  `~/.continue/.env` 已清空,避免同一份密钥存两处。
- 补全的 token 消耗与上下文正相关:`maxPromptTokens` 从默认 1024 压到 **512**、`debounceDelay` 提到 **500 ms**。
  省速度也省钱 —— 云端模型做补全,上下文越大越慢越贵。

> 配置正文在 `~/.continue/config.yaml`(带注释),此处不抄。

### 5. 三档切换是怎么实现的

`~/.local/bin/vscode-ai-mode` 只改 `~/.config/Code/User/settings.json` 里**一段带标记的块**:

```
// >>> vscode-ai-mode >>>
"continue.enableTabAutocomplete": …                    // Continue 幽灵补全总开关
"continue.enableNextEdit": false                       // Continue 的"帮你改下一处"
"github.copilot.enable": { … }                         // Copilot 幽灵补全(按语言,* 为兜底)
"github.copilot.nextEditSuggestions.enabled": false    // Copilot 的同类功能(NES)
// <<< vscode-ai-mode <<<
```

**为什么用标记块而不是重写整个 settings.json**:那文件里有几十行注释和尾随逗号,任何 JSON 序列化器
写回都会抹掉它们。脚本只替换标记之间的行,其余一个字节不动。

- 两类 **Next-Edit**(Continue 的与 Copilot 的 NES)在**所有模式**下都关 —— 它们会主动改你的代码,
  与「保留语法提示、但不让 AI 代笔」冲突。要开就改脚本里的 `MODES`。
- 标记块**丢了自己会补回**:从别处恢复 settings.json 后再跑一次 `use-*` 即可,块会插到文件末尾。
- 块外若出现同名键(手写或旧快捷键留下的语言级覆盖),`status` 会告警 —— 否则会变成「设了却不生效」。

### 6. 快捷键现状(`~/.config/Code/User/keybindings.json`)

| 键 | 命令 | 说明 |
|---|---|---|
| `shift+enter` | `workbench.action.terminal.sendSequence` | 终端里发送 `ESC\r`(换行,不提交) |
| `ctrl+c` / `ctrl+v` | 终端 `copySelection` / `paste` | 与 GUI、Ptyxis 同一套语义(背景见 [04-ubuntu-settings.md](04-ubuntu-settings.md) §二) |
| `ctrl+f12`(仅 C/C++) | `editor.action.revealDeclaration` | 跳转到**声明**(头文件原型)。C++ 里原本无 implementation provider,Ctrl+F12 是空转,零代价 |

该键的 `when` 为 `editorTextFocus && editorHasDeclarationProvider && (editorLangId == cpp || editorLangId == c)`:
语言限定保证 Java/TS 等其他语言仍落到默认的 Ctrl+F12 = Go to Implementation。
不用 `alt+shift+f12`:被内置 `references-view` 扩展的「查找所有引用」占用;
不用 `ctrl+alt+f12`:Linux 下 `ctrl+alt+F1~F12` 会触发 VT 切换。

**本次删除的两个键**(2026-10-16):

| 删除的键 | 原命令 | 删的原因 |
|---|---|---|
| `ctrl+alt+shift+c` | `github.copilot.chat.completions.toggle` | 它会往上面的标记块里塞**语言级覆盖**(如在 `.cpp` 里按一下会变成 `"cpp": true`),下次跑任何 `use-*` 又被清掉 —— 状态不可预期 |
| `ctrl+alt+c` | `continue.toggleTabAutocompleteEnabled` | 它写的是**同一个受管键**(`continue.enableTabAutocomplete`,`ConfigurationTarget.Global` = 用户 settings.json)。后果:在 `use-copilot` / `use-basic` 模式下按它,`!enabled` = `true` → **把 Continue 打开**。一个叫"开关"的键在两档里做的是"开"而非"静音",还会让两套补全同时出字 |

**原则:补全来源一律走 `use-*` 命令,不占快捷键** —— 同一个事实只由一个机制管。
编辑器内想临时静音仍有两条路:终端敲 `use-basic`(切回用 `use-continue`),或点右下角 Continue 状态栏图标
(命令 `continue.openTabAutocompleteConfigMenu`)。后者同样写那个键,会漂出三档之外,下次 `use-*` 归位。

### 7. 验证

| 检查 | 结果 |
|---|---|
| `settings.json` 顶层键数 | **47 → 51**(本节新增受管键 4 个:`continue.enableTabAutocomplete` / `continue.enableNextEdit` / `github.copilot.enable` / `github.copilot.nextEditSuggestions.enabled`) |
| 切换脚本 | **19 项断言全过**(在临时副本上跑,不动真文件):三模式键值、**47 项非受管设置零改动**、幂等、非法参数被拒、标记丢失自愈、块外重复键告警 |
| 两个 JSONC 文件 | 解析通过(注释与尾随逗号保留);`bash -n ~/.archer.bashrc` 通过 |
| 幽灵补全出字 | **已实际确认**(Continue + DeepSeek),延迟明显高于 Copilot |
| 换来源即时生效 | **未实测**(见 §8) |

### 8. 遗留与待观察

1. **`use-*` 是否即时生效未实测** —— 脚本改的是用户设置文件,VS Code 按设计会监听并热加载;
   若实测没反应,`Ctrl+Shift+P` → Reload Window 即可(这是唯一可能的粗糙处)。
2. **`modelTimeout: 2000` 是估的** —— 依据是 1.18 s 那次实测(且那是小提示词)。真实上下文更大更慢;
   嫌不出现就调大到 3000,嫌迟滞就调小。
3. **Continue 的 Next Edit 被关掉了** —— 它的默认值是 `true`(即一直开着帮你改代码),本次主动关掉以配合
   「别代笔」的目标。这是本次的**额外决定**,不在原始需求里;要恢复就改脚本 `MODES`。
4. Continue 只配了 `autocomplete` 角色,**没配 chat** —— 想用它的对话,再往 `config.yaml` 的 `models` 里加一条带 `roles: [chat]`。

## 十二、补记:等宽字体与 0/O 区分(2026-11-16)

### 1. 起因

`exercise/02-bluestore-key-encoding/key_codec.h` 的注释表格在编辑器里对不齐。诊断下来是三层叠加:

1. 表格填充本身就算错 —— 按「中文 2 格、ASCII 1 格」量,边框 91 格,字节行 98 格(多 7),括线 81 格(少 10)。
2. 编辑器字体的中英宽度比不是 2:1 —— 见下两节。
3. 浏览器侧页面写死了字体栈 —— 见 [01-chrome-settings.md](01-chrome-settings.md) §7。

### 2. 改前的实际字体

`settings.json` 原本没有 `editor.fontFamily`,走 VS Code Linux 默认 `'Droid Sans Mono', monospace`。
本机**没装** Droid Sans Mono(只有中文兜底用的 Droid Sans Fallback),fontconfig 实际兜到
**Noto Sans CJK SC** —— 比例字体,32px 下 `i`=8.8 / `M`=26。所以改动前连拉丁都不等宽。

### 3. 改动(两行)

```jsonc
"editor.fontFamily": "'Sarasa Mono SC', 'Noto Sans Mono CJK SC', monospace",
"editor.fontLigatures": "'zero' on, 'calt' off",
```

- `fontFamily`:等距更纱黑体,拉丁取自 Iosevka、中文思源黑体;32px 实测 ASCII 16px / 中文 32px,**严格 2:1**。
- `fontLigatures`:`zero` 让 0 带斜杠,与字母 O 区分;`calt` 关掉,避免上下文替换改动代码符号。改完重启生效。

### 4. 2:1 是怎么判定的(32px 实测)

| 字体 | 拉丁 | 中文 | 比例 |
|---|---|---|---|
| Noto Sans CJK SC(VS Code 改前兜底) | i=8.8 / M=26 | 32 | 不等宽 |
| Ubuntu Mono(Chrome 里实际用到) | 17.9 | 32 | 1.79:1 |
| DejaVu Sans Mono / Liberation Mono | 19.2 | 32 | 1.67:1 |
| Sarasa Mono SC / Noto Sans Mono CJK SC / 文泉驿等宽正黑 / 霞鹜文楷等宽 | 16 | 32 | **2:1** |

结论:拉丁必须是 0.5em 宽度,才能和中文字形的 1em 凑成整 2:1。

### 5. 验证与回滚

- 验证:编辑器里打开含中文的等宽表格,列边界对齐;`fc-list | grep "Sarasa Mono SC"` 能列出 4 个字重。
- 回滚:注释掉上述两行即回到 VS Code 默认。字体的安装与卸载见
  [02-install-software.md](02-install-software.md) §四「字体」。

## 十三、补记:Alt+Tab 切回后 webview 输入框被 VSCode 菜单抢焦点(2026-12-01)

### 1. 症状

在 Claude Code 扩展的输入框(webview)里打字,Alt+Tab 切到浏览器再切回 VSCode,
焦点看起来仍在输入框;用中文输入法(fcitx5)时,前两个字母能进组合,后续字符却被
VSCode 当成快捷键/菜单操作拦截。不是每次必现。

### 2. 根因

不是 Claude 扩展的中文输入法逻辑,也不是输入法本身。Alt+Tab 切回时,桌面只把
「Alt 松开」事件交给 VSCode,Tab 被桌面拿走;VSCode 的自定义标题栏菜单把这次 Alt
当成「单独按了一下 Alt」,把键盘焦点从 webview 抢到菜单栏。webview 里的光标和输入法
候选窗可能还在,所以看着像焦点没丢,实际后续 keydown 已经进了菜单系统。

本机环境:VSCode 1.148.0(原生 Wayland,`--ozone-platform=wayland`)、
Claude Code 扩展 2.1.332、fcitx5 5.1.19。

- 最小复现:[microsoft/vscode#349659](https://github.com/microsoft/vscode/issues/349659)
  用一个无脚本的 webview + `<textarea>` 就能复现,说明与具体扩展无关。
- 同环境报告:[anthropics/claude-code#95114](https://github.com/anthropics/claude-code/issues/95114)
  (Linux/Wayland + custom title bar)与本机一致;另一个 webview 扩展
  [openai/codex#27480](https://github.com/openai/codex/issues/27480) 是同症状。
- Claude 扩展侧的跟踪 issue:[anthropics/claude-code#104127](https://github.com/anthropics/claude-code/issues/104127)
  仍 open,扩展无法根治。

### 3. 改动(两行,`~/.config/Code/User/settings.json` 以实际文件为准)

```jsonc
"window.customMenuBarAltFocus": false,
"window.enableMenuBarMnemonics": false,
```

- 第1条关掉「Alt 单击聚焦菜单栏」;第2条关掉 Alt+字母的菜单助记键。
- 副作用:Alt 不再打开菜单,Alt+字母菜单快捷键失效;F10 和鼠标菜单仍可用。
- 回滚:删除上述两行并重载窗口。
- `window.titleBarStyle` 仍为默认 `custom`,窗口外观不变。
- 这两行在 `>>> vscode-ai-mode >>>` 受管块之外,`use-*` 不会覆盖;它与补全模式无关,
  不需要改 `~/.local/bin/vscode-ai-mode` 脚本。

### 4. 验证

1. `Ctrl+Shift+P` → **Developer: Reload Window**。
2. Claude 输入框打字 → Alt+Tab 到浏览器 → Alt+Tab 切回 → 不点鼠标,直接输中文拼音。
3. 预期:焦点留在输入框,后续拼音不再被菜单拦截。

状态:两行配置已落位;真实的 Alt+Tab 操作需在桌面会话里完成,本记录未代做实测。
验证后若有效,在本节补一句结果即可;若无效,按下一节处理。

### 5. 若仍复现(备选,按强度排序)

1. 加 `"window.titleBarStyle": "native"`:这是
   [microsoft/vscode#311819](https://github.com/microsoft/vscode/issues/311819)
   里多人确认有效的更强规避;代价是窗口变成系统原生标题栏。
2. 切回后先按一下 Ctrl(清掉残留 Alt 状态),或点一下输入框;不改配置的临时办法。
3. 若中文输入法本身仍有异常(候选框/组合丢失),可让 VSCode 走 XWayland:
   `code --ozone-platform=x11`。

参考:[anthropics/claude-code#95114](https://github.com/anthropics/claude-code/issues/95114)、
[anthropics/claude-code#104127](https://github.com/anthropics/claude-code/issues/104127)、
[microsoft/vscode#349659](https://github.com/microsoft/vscode/issues/349659)、
[microsoft/vscode#311819](https://github.com/microsoft/vscode/issues/311819)、
[openai/codex#27480](https://github.com/openai/codex/issues/27480)。

---

## 十四、补记:卸载 Java 相关扩展(2026-12-31)

2026-12-31 按用户要求,VS Code 与 Antigravity 双双卸载全部 7 个 Java 相关扩展:

- `redhat.java`
- `vscjava.vscode-gradle`
- `vscjava.vscode-java-debug`
- `vscjava.vscode-java-dependency`
- `vscjava.vscode-java-pack`
- `vscjava.vscode-java-test`
- `vscjava.vscode-maven`

处置与验证:

- 使用 `code --uninstall-extension` 与 `antigravity-ide --uninstall-extension` 逐个卸载;`vscjava.vscode-java-pack` 卸载时会级联移除 `vscjava.vscode-java-test`、`vscjava.vscode-maven` 等依赖扩展。
- 卸载后 `code --list-extensions` 为 **32** 条(含 `continue.continue`;扩展清单剔除 Continue 后为 31 条),`antigravity-ide --list-extensions` 为 **25** 条,均无上述扩展。
- 编辑器运行期间,已卸载扩展的目录暂留并被标记在 `extensions/.obsolete` 中,重启或重载窗口后自动清理。
- 扩展清单已同步:[automation/packages/vscode-extensions.txt](automation/packages/vscode-extensions.txt)(同时补上此前遗漏的 `uctakeoff.vscode-counter`)与 `~/software/config-anti-gravity/extensions.json`;Antigravity 侧详情见 [antigravity/migration.md](antigravity/migration.md) 第 3.4.1 节。

> 遗留:两份 `settings.json` 仍保留 `redhat.telemetry.enabled` 键;对应扩展已卸载,该键当前无扩展读取。
