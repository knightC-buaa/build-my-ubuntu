# 在 Linux 上重建与 Windows 一致的 Claude Code 配置

> **状态:已完成(2026-10-12)。** 曾挂起的两项 —— 免密 sudo 安装、插件安装(当时在等代理)—— **均已收尾**。
> 当前待办见 [99-TODO.md](99-TODO.md)。
>
> 本文是**执行记录**,留的是「为什么这么搬」和当时的核实结果。`~/.claude` 的**现状以实际文件为准**。

---

## 背景

用户把 Windows 用户目录(只读挂载于 `/run/media/archer/74EEAF42EEAEFC0C/Users/Administrator`)下的 `.claude` 与 `.claude.json` 直接拷进了 `~`。拷贝有两个问题:

1. **双层嵌套** —— 整个 Windows `.claude` 落在 `~/.claude/.claude/`(244 MB),真正的 `~/.claude/` 里只有一层由当前会话生成的 Linux 壳。于是有两份 `settings.json`、两套 `projects/`。
2. **Windows 专有内容原样混入** —— `settings.json` 的 hook 指向 `bash.exe` / `powershell.exe`;`plugins/*.json` 写死 `C:\` 安装路径;`skills/` 下 15 条软链指向 `./../../../../Users/Administrator/.agents/skills/`(在 Linux 上解析为不存在的 `/home/Users/...`,全是断链);`debug/latest` 也是断的。

**目标**:产出一套 Linux 原生、组织干净、与 Windows 侧功能对齐的配置。

## 已确认的决策

| 议题 | 决定 |
|---|---|
| 插件(223 MB) | **重新安装**,不搬 Windows 检出 |
| Windows 侧 6 个项目的记忆与对话历史 | **都不迁** |
| 项目在 Linux 的根目录 | **暂不定**,本次只搭配置本体 |
| hooks | **移植成 Linux 版**;音频从 Windows 脚本定位后复制过来 |
| 自动更新 | **每次启动会话更新一次**,配**免密 sudo** |
| DeepSeek 令牌 | 存于 GNOME 钥匙环,由 `apiKeyHelper` 读取(见「后续调整」) |

## 关键事实(执行当时的核实结果)

| 项 | 事实 |
|---|---|
| Linux Claude Code | `2.1.296`,npm 全局装于 `/usr/local/lib/node_modules/@anthropic-ai/claude-code`,由 `/usr/local/bin/claude` 软链到包内 `bin/claude.exe` |
| 权限 | `/usr/local` 属 root 不可写,`sudo` 需密码 → 更新脚本走免密 sudo(本机 sudo 实为 **`sudo-rs`**,见 [02-install-software.md](02-install-software.md) §五) |
| 会话环境 | Wayland + GNOME,PipeWire active |
| 可用播放器 | `pw-play`、`aplay`;**无** `paplay`/`ffplay`/`mpv` |
| D 盘挂载点 | `/run/media/archer/4E5CA2D95CA2BB5B`(nvme0n1p4,只读) |
| 音频资产 | `…/custom-claude-sounds/{notification,stop}/01–08.wav`,16 个文件 ≈ 2.2 MB |
| 外部技能 | 真身在 `W/.agents/skills/`(15 技能 / 52 文件 / 508 KB),`.skill-lock.json` 记来源 |
| 插件现状 | `superpowers@claude-plugins-official` 启用;`ecc@ecc` 禁用但保留 marketplace 登记 |

> `settings.json` 不含明文令牌;DeepSeek key 存于 GNOME 钥匙环,由 `apiKeyHelper` 读取,见「后续调整」的「凭证与安全配置」。

## 路径映射(Windows → Linux)

| Windows | Linux |
|---|---|
| `C:\Users\Administrator\.claude\` | `~/.claude/` |
| `C:\Users\Administrator\.agents\` | `~/.agents/` |
| `C:\Users\Administrator\scripts\crontab\update-claude-code.sh` | `~/.claude/scripts/update-claude-code.sh` |
| `D:\…\doubao\custom-claude-sounds\` | `~/.claude/sounds/` |
| `C:\Users\Administrator\.claude.json` | `~/.claude.json` |

---

## 执行步骤

### 0. 安全网
建 `build-my-ubuntu/{backup,audit}`;备份当前 `~/.claude/settings.json` 与 `~/.claude.json`。全程只读访问两个 Windows 挂载点。

> 收尾时这两个目录已按你要求删除(原件在只读 Windows 盘上仍可取回)—— 删除记录见 git 历史。

### 1. 从嵌套树里取走需要的,其余全删
整棵 `~/.claude/.claude/` 里**只取 `CLAUDE.md`** → `~/.claude/CLAUDE.md`(全局规则:SSOT 原则 + 9 条编码准则)。

**明确丢弃**(用户决定):`commands/ds-max.md`、`commands/ds-normal.md`、`skills/luopan.md`、`skills/professor-synapse/`、`skills/professor-synapse-skill/`、`status-line.sh`、`stats-cache.json`。

**删除**:`~/.claude/.claude/` 整棵(244 MB,含 223 MB 插件检出、91 MB `node_modules`、Windows `projects/`、断链、`history.jsonl`、`file-history/`、`session-data/`、`metrics/`、`daemon/*.key`);`~/.claude/backups/`;空壳 `~/.claude/plugins/`。

**保留**:`~/.claude/projects/-home-archer-jobs/`、`~/.claude/history.jsonl`(Linux 原生)、`shell-snapshots/`、`sessions/`、`session-env/`。

### 2. 补齐 `~/.agents/`(技能真身)
`cp -r W/.agents ~/.agents`;在 `~/.claude/skills/` 下重建 15 条**绝对路径**软链指向 `~/.agents/skills/<name>`,消除原相对断链。逐个 `ls -L` 验证。

### 3. 重写 `~/.claude/settings.json`
保留 `env`(DeepSeek)/`model`/插件/权限开关(模型配置后于 2026-10-27 改为单源,见文末「后续调整」);三条 hook 换成 Linux 版:

| Hook | 新命令 |
|---|---|
| `SessionStart` | `bash ~/.claude/scripts/update-claude-code.sh`(async) |
| `Notification` | `bash ~/.claude/scripts/play-random-sound.sh notification`(async) |
| `Stop` | `bash ~/.claude/scripts/play-random-sound.sh stop`(async) |

### 4. 移植两个 hook 脚本 + 音频
音频:只拷 `notification/` 与 `stop/`(16 个 wav)到 `~/.claude/sounds/`,连 `README.md` 留档;跳过 2.3 GB 制作中间产物。

`~/.claude/scripts/play-random-sound.sh` —— 复刻 `play-random-sound.ps1` 逻辑(扫 `sounds/<type>/*.wav` → 随机 → 后台播放),播放器优先 `pw-play`、回退 `aplay`;无文件时静默退出。

`~/.claude/scripts/update-claude-code.sh` —— 以 Windows 版为骨架按 Linux 布局重写:日志 `~/.claude/logs/`、保留防并发锁、当前版本 `claude --version`、最新版本 `npm view @anthropic-ai/claude-code version`、不同则 `sudo -n npm install -g @anthropic-ai/claude-code`;**删掉** Windows 的"先重命名再复制"舞步;失败一律写日志后 `exit 0` 不阻塞会话。

### 5. 重装插件
```bash
claude plugin marketplace add anthropics/claude-plugins-official
claude plugin install superpowers@claude-plugins-official
claude plugin marketplace add affaan-m/everything-claude-code
claude plugin disable ecc@ecc
```
由 CLI 生成 `installed_plugins.json` / `known_marketplaces.json`,路径天然为 Linux。

### 6. 清理 `~/.claude.json`
删除 `projects` 下 19 个 Windows 路径键,保留 `/home/archer/jobs`;其余顶层键原样。用 `python3 -I` 落地,写回保持 `600`。

### 7. 免密 sudo
新增 `/etc/sudoers.d/claude-code-update`(`visudo -c -f` 校验):
```
archer ALL=(root) NOPASSWD: /usr/bin/npm install -g @anthropic-ai/claude-code
```
**风险**:`npm install -g` 以 root 执行安装脚本,此规则**实质等于给该命令完整 root 权限**,只是收窄了入口。更干净的做法是改用用户级 npm prefix(`npm config set prefix ~/.local`),本方案不采用。

### 8. 收尾:权限与清理
数据文件 `644`;脚本 `755`;`~/.claude.json` 与 `settings.json` `600`;删空目录残留;核对 settings 引用的每个路径真实存在。

---

## 验证

1. **结构**:`~/.claude` 只有一层;`test ! -d ~/.claude/.claude` 通过;`du -sh` 从 245 MB 降到 <3 MB。
2. **无 Windows 残留**:`grep -rIl 'C:\\Users\|C:/Users\|Administrator\|\.exe' ~/.claude --exclude-dir=projects` 无输出;CRLF 消失。
3. **配置可解析**:`python3 -I -c "import json;...json.load(...)"` 无异常。
4. **技能**:`ls -L ~/.claude/skills/` 全解析;`~/.agents/skills/` 15 个非空目录。
5. **Hooks 实测**:两个播放脚本出声;更新脚本写日志且报告版本状态。
6. **插件**:`claude plugin list` 显示 superpowers 启用、ecc 禁用。
7. **端到端**:`cd ~/jobs && claude` 新会话 —— 全局 `CLAUDE.md` 生效、技能可枚举、`projects/-home-archer-jobs/` 完好。

## 后续调整

**2026-10-27 · 模型改为单源**

`settings.json` 原先同时有顶层 `model` 与 `env.ANTHROPIC_MODEL`,两者取值不同;实测会话实际用的是 `env` 的值。已删除顶层 `model` 键,主模型只由 `env.ANTHROPIC_MODEL`(`deepseek-flash[1m]`)决定。`env.ANTHROPIC_DEFAULT_OPUS_MODEL` 仍映射 `deepseek-v4-pro[1m]`,只在 `/model opus` 或 agent/hook 显式指定 opus 时使用。

**2026-10-27 · 全局 `CLAUDE.md` 措辞修正**

第 2 条的事实源改为仓库根 `README.md`(本仓库没有 `docs/`);第 3 条明确项目级 `.claude/CLAUDE.md` 可覆盖全局 `~/.claude/CLAUDE.md`。规则正文以 `~/.claude/CLAUDE.md` 为准,此处只记改动点。

**2026-10-31 · 浏览器操作能力(MCP)**

目标:让 Claude Code 直接操作 Chrome。本机请求走 DeepSeek 的 Anthropic 兼容端点(`settings.json` 的 `env`),官方 Chrome 扩展(`claude --chrome`,要求 Anthropic 官方订阅账号)未采用,改用 MCP。

已配置为**用户级** MCP(实际配置见 `~/.claude.json`):

```bash
claude mcp add -s user chrome-devtools -- npx -y chrome-devtools-mcp@1.12.0 --no-usage-statistics --no-performance-crux
```

- Google 官方 `chrome-devtools-mcp`,固定 `1.12.0`;关闭 Google 使用统计与 CrUX 的 URL 外发。
- 启动**独立 Chrome 实例**,持久 profile 在 `~/.cache/chrome-devtools-mcp/chrome-profile`,与日常 Chrome 隔离;在该窗口登录一次即可保留登录态。
- 要直接接管日常 Chrome(复用已登录会话):先在 `chrome://inspect/#remote-debugging` 开启远程调试(Chrome 144+),再给 MCP 命令加 `--autoConnect` 并重开会话。注意随机网页内容可能诱导它操作已登录账号。
- 更强的批量抓取/脚本化自动化可另装 Playwright MCP:`claude mcp add -s user playwright -- npx -y @playwright/mcp@latest --browser chrome`。
- 验证(当日):`claude mcp list` 显示 Connected;新会话实测打开 `https://example.com` 并读到标题 `Example Domain`。

**2026-10-31 · 凭证与安全配置(当前状态)**

- **密钥**:DeepSeek key 存于 GNOME 钥匙环(schema `com.archer.ClaudeCode.DeepSeek`,属性 `service=deepseek-claude`、`account=archer`)。`settings.json` 不含明文令牌,顶层 `apiKeyHelper` 指向 `~/.claude/scripts/deepseek-key`。
- **轮换**:DeepSeek 用 `~/.claude/scripts/set-deepseek-key`;GLM/MiMo 用 `set-provider-key glm|mimo`(getpass,不回显、不落盘、不进 shell history)。
- **权限**:`~/.claude` 700 并递归 `go-rwx`;`settings.json`、`.claude.json` 600。
- **自动更新**:`SessionStart` hook 运行 `~/.claude/scripts/update-claude-code.sh`;依赖免密 sudo 规则 `/etc/sudoers.d/claude-code-update`(`archer` 可免密执行 `npm install -g @anthropic-ai/claude-code`)。这是有意保留的便利性取舍,风险是用户可写脚本 + root npm。
- **bypass 模式**:`skipDangerousModePermissionPrompt` 为 `true`;`--dangerously-skip-permissions` 可用且不再弹警告。若要禁用,加 `permissions.disableBypassPermissionsMode: "disable"`。
- **旧副本**:`~/.claude/backups` 中原含 key 的备份与 `~/.claude/file-history` 已删除;5 个 transcript 与 2 个 VS Code History 仍含旧 key,轮换后失效,保留作为历史记录。
- **验证**:新会话在 `ANTHROPIC_AUTH_TOKEN` 未设置时通过 `apiKeyHelper` 认证成功;Bash 工具环境中无该变量。

**2026-10-31 · 多 Provider 切换(2026-10-31 状态,后续变化见下条)**

- 普通 `claude` 仍走 DeepSeek;`claude-glm` / `claude-mimo` 通过 `--settings` 加载 `~/.claude/providers/{glm,mimo}.json`,不修改主 `settings.json`。
- 密钥存 GNOME 钥匙环:GLM `com.archer.ClaudeCode.GLM`、MiMo `com.archer.ClaudeCode.MiMo`;helper 为 `~/.claude/scripts/{glm,mimo}-key`,写入/轮换用 `set-provider-key glm|mimo`。
- 模型:GLM 默认 `glm-5.3-flash[1m]`,`--model opus` → `glm-5.3[1m]`;MiMo 默认 `mimo-v2.6-flash[1m]`,`--model opus` → `mimo-v2.6-pro[1m]`;MiMo 默认关闭 thinking。
- 启动器在 `~/.local/bin/claude-glm` / `claude-mimo`;三类会话可同时运行。
- 验证:四组 `--no-session-persistence` 探测均返回 `OK`,`modelUsage` 分别为上述四个模型。

**2026-12-23 · 六个启动器与 VSCode 会话自动沿用原 Provider(当前状态)**

- 新增 `~/.claude/providers/deepseek.json`(原 `settings.json` 里 DeepSeek 的 `env` 与 `apiKeyHelper`,不改 `settings.json`),补齐 `~/.local/bin/claude-ds`。
- 共 6 个启动器:`claude-{glm,mimo,ds}` 供终端显式选择 provider;`claude-{glm,mimo,ds}-vscode` 供扩展使用(薄壳,声明各自的默认 provider,统一转交 `~/.claude/scripts/claude-vscode-route`)。
- VSCode 扩展的 `claudeCode.claudeProcessWrapper` 会把扩展自带 claude 二进制路径作为第 1 个参数传入;当前指向 `/home/archer/.local/bin/claude-glm-vscode`,即**新会话**默认 GLM,换 `-vscode` 脚本即可换新会话默认。
- **旧会话恢复沿用原 provider**:路由核心见参数带 `--resume=<id>`(或 `--resume <id>`)时,读 `~/.claude/projects/*/<id>.jsonl` 中第一条 `message.model`,按各 profile `env` 的 `*_MODEL`(去掉 `[1m]` 后缀)匹配 provider;新会话、无法推断或匹配有歧义时回退到脚本默认 provider。
- 验证:用回显参数的假 claude 测过(旧 GLM 会话→`glm.json`、旧 DeepSeek 会话→`deepseek.json`、新会话/未知会话 id→脚本默认);真实自带 claude 经壳 `--version` 正常。
- 已纳入 dotfiles 映射(`dotfiles/MAPPING.md`):6 个启动器、`claude-vscode-route`、provider key 脚本与 `~/.claude/providers/`。

**2026-12-23 · 配置审计后的清理(当前状态)**

- `~/.claude/CLAUDE.md`:由 114 行压缩为 74 行;标题改为 `# Claude 配置与协作规则` + `## 1`–`## 7` 编号结构,使其与自身第 3 节的 Markdown 格式规则一致;原「通用编码准则」49 行替换为 5 条精简规则,删除了强制编码前提问、固定 2-3 方案、困惑即暂停及通用美德等条目。
- `~/.claude/settings.json`:删除顶层 `model: "opus"`,主模型只由 `env.ANTHROPIC_MODEL` 决定;新增顶层 `autoCompactWindow: 600000`,统一各 provider 的自动压缩窗口;`ANTHROPIC_DEFAULT_HAIKU_MODEL` 改为 `deepseek-flash`(不带 `[1m]`),对齐 DeepSeek 官方推荐,`ANTHROPIC_DEFAULT_OPUS_MODEL` 仍为 `deepseek-flash[1m]`。
- `~/.claude/providers/deepseek.json`:`ANTHROPIC_DEFAULT_HAIKU_MODEL` 同步改为 `deepseek-flash`。
- `~/.claude/providers/glm.json`:移除 `CLAUDE_CODE_AUTO_COMPACT_WINDOW: "1000000"`,改为继承全局 `autoCompactWindow`;当前 `ANTHROPIC_DEFAULT_OPUS_MODEL` 为 `glm-5.3-flashx[1m]`(修正 2026-10-31 条目中 `glm-5.3[1m]` 的旧记录)。
- Superpowers 插件:`7.0.0` → `7.0.2`(官方 marketplace 当前版本,重启会话生效;插件版本不由 dotfiles 同步)。
- 本次保留未改:`includeCoAuthoredBy`、`skipDangerousModePermissionPrompt` 与 `claude-auto`、`CLAUDE_CODE_SUBAGENT_MODEL`、GLM/MiMo 的 haiku 映射、MiMo 的 `CLAUDE_CODE_DISABLE_THINKING`。

**2026-12-30 · 提醒声音总开关(当前状态)**

- 新增 `~/.local/bin/ai-notify`（`on|off|status|toggle`、`volume [mute|low|mid|high]`，也可直接 `mute|low|mid|high`），状态文件 `${XDG_STATE_HOME:-$HOME/.local/state}/ai-notify/state`，音量档位文件 `${XDG_STATE_HOME:-$HOME/.local/state}/ai-notify/volume`（默认 `high`）；一键控制 Claude Code 与 Antigravity 共用的全部提醒声音。
- 音量档位映射：`mute` 0%、`low` 20%、`mid` 50%、`high` 100%；只调节提醒音频播放流本身的音量（`pw-play --volume`），不改系统整体音量。
- 实际播放出口仍是两个共享脚本：`~/.agents/scripts/play-random-sound.sh`（`notification` / `stop`）与 `~/.agents/scripts/cache-ttl-reminder.py`（缓存倒计时提醒）；二者在各自入口读取总开关状态与音量档位，`off` 或 `mute` 时静默退出或不再启动倒计时，`ai-notify off` / `ai-notify mute` 同时取消所有客户端待触发的缓存倒计时。
- 共享脚本路径与 hooks 收口见 [antigravity/migration.md](antigravity/migration.md) 第 3.2 节；dotfiles 映射见 [dotfiles/MAPPING.md](dotfiles/MAPPING.md)。

## 本次不做 / 待后续

- 不迁 Windows 项目记忆与对话历史。
- 不迁任何 Windows 项目源码;`~/code/` 根目录待定。
- 不改动两个 Windows 挂载点。
- `~/jobs/migration-kit/` 的双系统文档与本任务无关,保持原样。
