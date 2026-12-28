# Antigravity 远程控制

## 1 日常常用命令与机制

> **机制简述**：本机处于本地统一网关模式，原生 Remote Control 不可用，改用 `agy --hub` 网页工作台（`127.0.0.1:4400`）+ Tailscale SSH 端口转发 + 手机浏览器。IDE 自带对话面板与独立 Hub 是两个独立 `agy` 进程，各自在内存缓存会话内容且不会跨进程刷新；日常按串行模式使用——在电脑前用 IDE，离开电脑准备用手机前执行 `agy-hub` 重启 Hub，再用新链接打开即可（手机和 IDE 同时编辑的情况并不存在，不需要跨端实时同步）。

### 1.1 电脑端常用命令

```bash
agy-hub                              # 默认重启 4400 Hub（tmux 会话 agy-hub）并打印最新访问链接
tail -n 10 /tmp/agy-hub-4400.log     # 查看当前访问链接与启动日志
tmux attach -t agy-hub               # 进入 Hub 终端查看/调试（Ctrl+B 再按 D 退出查看）
tmux kill-session -t agy-hub         # 停止 Hub；如旧 agy 子进程仍占用 4400，再执行 fuser -k 4400/tcp
antigravity-mode status              # 查看模型模式与本地网关状态
agy conversations list               # 列出统一目录 ~/.gemini/antigravity/ 下的会话
```

`agy-hub` 的实际实现是 `~/.local/bin/agy-hub`（`~/.archer.bashrc` 中保留同名别名），默认行为就是**重启**：先清理旧 tmux 会话和占用 4400 的 `agy` 进程，再重新拉起并打印日志中的 `http://localhost:4400/#t=<token>` 链接。该脚本已加入登录自启（`~/.local/bin/autostart-dev-apps.sh`）。

### 1.2 手机端常用步骤

1. 手机打开 Tailscale；在 Termux 中执行（仅用于建立 SSH 隧道，不用于对话）：

```bash
agyhub        # 后台建立 4400 SSH 隧道；重复执行会先清理旧隧道再重建，不占用当前终端
remote-ctrl   # 一键同时建立 agyhub(4400) 与 pcfiles(8080) 两条隧道（薄壳：agyhub && pcfiles）
```

> 手机 `~/.bashrc` 里通过 `_tunnel_bg` 函数实现：先执行 `termux-wake-lock`（不启动 `sshd`），再 `ssh -fN -M -S ~/.ssh/cm-agyhub -L 4400:127.0.0.1:4400 archer@<本机 tailnet IP>`，认证后转入后台，执行后立即返回提示符。

2. 手机浏览器打开电脑端 `agy-hub` 输出的完整链接（`http://127.0.0.1:4400/#t=<token>`）；本次 Hub 运行期间首次打开后，后续可直接访问 `http://127.0.0.1:4400`。

### 1.3 串行使用约定

1. **电脑前**：直接使用 Antigravity IDE 自带的对话面板。
2. **离开电脑改用手机**：在电脑终端执行一次 `agy-hub` 重启 Hub，再用手机浏览器打开新链接；手机主屏可保留入口。
3. **不要同时操作**：手机上操作期间人不在电脑前，不再去动 IDE 对话面板；反之亦然。因此不存在两个进程同时写同一对话的问题，也不需要追求两边实时同步。
4. **开机自启**：登录桌面时会自动启动一次 Hub；如果登录后先在 IDE 中改过对话，出门用手机前仍需要执行一次 `agy-hub` 以重新加载最新数据。

## 2 结论摘要

1. 官方原生 **Antigravity Mobile** 的 Remote Control 功能要求电脑与手机登录**同一个 Google 账号**，且电脑端宿主必须是 **Antigravity App（桌面版）** 或 **Antigravity CLI（`agy`）**；独立版 **Antigravity IDE** 不在官方 Remote Control 宿主列表中。
2. 本机当前处于**本地统一网关模式**：`antigravity-mode status` 显示 `mode: gateway (local router)`，`agy login --status` 显示 `Signed in via Enterprise LLM Gateway (http://127.0.0.1:18765)`。本地网关认证与 Google OAuth 登录是互斥模式，官方没有提供「模型走本地网关、Remote Control 走 Google 身份」的混合模式。
3. 因此在**保持本地网关模式**的前提下，无法通过原生 Antigravity Mobile App 的 Remote Control 连接本机；可行替代是 **`agy --hub` 网页工作台 + Tailscale SSH 端口转发 + 手机浏览器**。
4. 本机已将 CLI/Hub 与 Antigravity IDE/桌面 App 的会话目录统一到 `~/.gemini/antigravity/`；独立 Hub 启动时会读取该目录下的最新对话数据，但运行后会把已加载内容缓存在内存中，因此按第 1.3 节的串行模式使用（切换入口前执行 `agy-hub` 重启）。
5. 如果必须使用原生 Antigravity Mobile App，则只能临时执行 `antigravity-mode google` 切回 Google 账号模式并完成 `agy login`，再用 `agy remote-control start` 暴露主机；此时模型请求不再经过本地网关。

## 3 本机现状核查

| 项目 | 当前值 | 说明 |
| --- | --- | --- |
| Antigravity IDE | `2.10.0` | 已安装于 `~/.local/opt/antigravity-ide/`；不在官方 Remote Control 宿主支持列表中。 |
| Antigravity CLI | `1.6.4` | 二进制位于 `~/.gemini/bin/agy`，包装入口 `~/.local/bin/agy`；支持 `--hub` 与 `remote-control` 子命令。 |
| 独立 Antigravity App | 未安装 | 本机只有 Antigravity IDE 与 Antigravity CLI。 |
| 模型模式 | 本地统一网关 | `antigravity-mode status` 显示 `gateway (local router)`，上游为 `http://127.0.0.1:18765`。 |
| CLI 登录状态 | Enterprise LLM Gateway | `agy login --status` 返回 `Signed in via Enterprise LLM Gateway (http://127.0.0.1:18765)`，没有 Google OAuth 登录态。 |
| Tailscale | 已运行 | 本机 `archer-ubuntu` 地址 `<本机 tailnet IP>`；tailnet 中已有手机节点 `cc-magic5`。 |
| SSH 与终端复用 | 可用 | 本机 `22` 端口监听，已安装 `tmux` 与 `screen`；`4400` 端口由 `agy-hub` 常驻管理。 |
| 系统代理 | 手动代理 | GNOME 代理为 `127.0.0.1:7890`；`~/.local/bin/agy` 启动包装会自动转为 `HTTP_PROXY` / `HTTPS_PROXY`，但 systemd 用户守护进程可能不继承代理环境。 |
| 统一会话目录 | `~/.gemini/antigravity/` | 2026-12-28 起 `~/.local/bin/agy` 默认注入 `--app_data_dir=antigravity`，CLI、Hub、IDE/桌面 App 共用同一会话与数据目录；旧 `~/.gemini/antigravity-cli/` 暂留作回滚备份。 |

## 4 官方 Remote Control 的前提与限制

参考官方文档 [Remote Control](https://antigravity.google/docs/remote-control/) 与 [Antigravity Mobile overview](https://antigravity.google/docs/mobile/overview/)：

| 维度 | 官方要求 | 对本机的影响 |
| --- | --- | --- |
| 宿主（电脑端） | Antigravity App（桌面版）或 Antigravity CLI | 独立版 Antigravity IDE 不支持作为 Remote Control 宿主；本机未装独立 App，只能依赖 CLI 或切换到 `agy --hub` 方案。 |
| 客户端 | Antigravity Mobile（Android 14+ / iOS 26+ / iPadOS 26+）、Web（`antigravity.google.com`）或另一桌面端 | 手机需安装原生 App 或浏览器；移动 App 在 EEA、英国、瑞士不可用。 |
| 账号 | 电脑端与客户端登录同一个合格 Google 账号 | 个人 Google 账号全部支持；Workspace / Gemini Team 需管理员开启；**Gemini Enterprise 不支持** Mobile 与 Web。 |
| 身份认证 | Google OAuth 登录 | 与本地网关模式互斥；当前本机没有 Google OAuth 登录态。 |
| 传输 | 加密 WebRTC 或 Google 中继 | 依赖 Google 云端信令与账号身份，不能仅靠本地网关 Token 建立。 |
| 守护进程 | `agy remote-control start` 注册 systemd 用户服务（Linux），使用 CLI 自己的登录凭据 | CLI 登录与编辑器登录相互独立；本地网关未配置时该命令才有 Google 凭据可用。 |

### 4.1 本地网关模式与 Remote Control 互斥的依据

CLI 二进制与日志中可见以下明确行为（`agy` 为编译后二进制，以下为字符串证据）：

- `agy login --status` 输出 `Signed in via Enterprise LLM Gateway (http://127.0.0.1:18765).`，并伴随提示 `Using Enterprise LLM Gateway (...); Google OAuth login is not needed.`。
- 退出命令提示 `cannot log out while using Enterprise LLM Gateway ... remove any gateway entry from ...`，说明网关模式下没有可切换的 Google OAuth 会话。
- 存在认证模式枚举 `AUTH_MODE_ENTERPRISE_GATEWAY`，与个人 Google OAuth 认证互斥；官方文档也未提供混合认证说明。
- 已知其他限制：`--remote-control` 不支持 Application Default Credentials（ADC）；不支持 Cloudtop；`remote-control pair` 与 `unpair` 仅用于 Business 场景。

## 5 推荐方案：`agy --hub` + Tailscale SSH + 手机浏览器

官方文档 [Web UI (`--hub`)](https://antigravity.google/docs/cli/hub/) 明确说明：`agy --hub` 可直接复用本地 CLI 认证与网关配置，绑定 `localhost` 并校验 `Host` / `Origin`，不依赖 Google 云中继；远程访问必须通过 `ssh -L` 本地端口转发。

### 5.1 电脑端启动与重启 Hub

日常直接执行 `agy-hub`（默认重启并输出链接）：

```bash
agy-hub
```

该命令由 `~/.local/bin/agy-hub` 执行：结束旧 `tmux` 会话 `agy-hub` 与占用 4400 端口的旧进程，再用 `~/.local/bin/agy --hub --hub-port 4400 --add-dir /home/archer/software/config-anti-gravity` 重新启动并等待打印访问地址。

等价的手动命令如下（不建议日常手敲）：

```bash
tmux kill-session -t agy-hub 2>/dev/null || true
fuser -k 4400/tcp 2>/dev/null || true
tmux new-session -d -s agy-hub '/home/archer/.local/bin/agy --hub --hub-port 4400 --add-dir /home/archer/software/config-anti-gravity 2>&1 | tee /tmp/agy-hub-4400.log'
```

1. 务必使用 `~/.local/bin/agy` 包装脚本启动：它会注入本地网关 Token、默认传入 `--app_data_dir=antigravity` 使 Hub 与 IDE 共用 `~/.gemini/antigravity/` 会话历史，并默认导出 `AGY_CLI_AUTO_COMPACT_OVERRIDE=588000`（仅 `agy` CLI/ACP 读取；IDE/Hub 的自动压缩阈值见 [migration.md](migration.md) 第 3.6 节与 `~/.local/bin/agy`）。
2. 终端会打印 `http://127.0.0.1:4400/#t=<token>`，`#t=` 后的 token 是本次 Hub 的本地认证凭据；每次重启都会变化。
3. 按 `Ctrl+B` 再按 `D` 可将 `tmux` 会话转入后台；重新查看用 `tmux attach -t agy-hub`，停止用 `tmux kill-session -t agy-hub`。
4. 可选：也可以尝试在 `tmux` 内运行 `agy --hub --remote-control`，但在本地网关模式下没有 Google OAuth 会话，官方 Remote Control 隧道无法按前提建立，实际仍以本地 Web UI 为准。
5. 串行注意：IDE 与 Hub 共享同一数据库但各自缓存，按第 1.3 节约定不同时操作；切换入口前执行 `agy-hub` 重启即可。

### 5.2 手机端建立 SSH 隧道

1. 手机打开 Tailscale 并登录同一账号，确认能访问 `archer-ubuntu`（`<本机 tailnet IP>`）。
2. 手机端只需通过 Termux 建立 SSH 隧道，不需要在其中运行 CLI 或输入命令调试。若尚未配置，安装 OpenSSH 后执行：

```bash
pkg install openssh
ssh -fN -M -S ~/.ssh/cm-agyhub -o ExitOnForwardFailure=yes -L 4400:127.0.0.1:4400 archer@<本机 tailnet IP>
```

3. 上述命令认证成功后转后台，**不再占用 Termux 终端**；手机本地的 `127.0.0.1:4400` 会转发到电脑的 `127.0.0.1:4400`。手机 `~/.bashrc` 已配置 `agyhub`，日常直接执行即可：它会先通过控制套接字 `~/.ssh/cm-agyhub` 关闭旧 `agyhub` 隧道，并兜底清理占用 4400 端口的残留 `ssh -L` 进程，再后台重建（重复执行幂等）。两个独立控制套接字可同时运行 `agyhub` 与 `pcfiles`；一条命令同时建立两者用 `remote-ctrl`。
4. **两端端口必须一致**：如果电脑端改为 `--hub-port 4401`，手机端也必须写 `ssh -L 4401:127.0.0.1:4401 ...`，否则 Hub 的 `Origin` 校验会返回 `403 Forbidden Origin`。

### 5.3 手机浏览器访问工作台

在手机浏览器打开电脑端 `agy-hub` 输出的完整地址：

```text
http://127.0.0.1:4400/#t=<token>
```

- 首次打开后 token 会从地址栏自动清除，本次 Hub 运行期间之后可直接访问 `http://127.0.0.1:4400`；也可把页面添加到手机主屏幕作为入口。
- `agy --hub` 只绑定 `127.0.0.1` 并校验 `Host` / `Origin`，**不能**直接用 `http://<本机 tailnet IP>:4400` 访问，也不建议通过 `tailscale serve` 等反向代理改写 `Host` / `Origin`。
- 这是浏览器版 Antigravity Web 工作台，不是原生 Antigravity Mobile App；没有原生 App 的推送通知与 `Watch live` 等特性，但支持查看会话、发消息、审阅 diff 与 artifacts，模型请求继续走本地网关。
- 安全提醒：`#t=` token 等同于本机登录凭据，不要泄露或暴露到公网；用完可断开手机端 SSH 隧道，若不再远程使用也可执行 `tmux kill-session -t agy-hub` 停止 Hub（不影响下次开机自启）。

### 5.4 本机实施状态（2026-12-28）

| 项目 | 状态 | 说明 |
| --- | --- | --- |
| 电脑端 Hub | 已启动且默认重启 | 通过 `~/.local/bin/agy-hub` 管理（`~/.archer.bashrc` 中 `agy-hub` 别名）；在 `tmux` 会话 `agy-hub` 中运行，监听 `127.0.0.1:4400`，日志在 `/tmp/agy-hub-4400.log`；访问地址形如 `http://localhost:4400/#t=<token>`，每次重启 token 变化，查看日志获取。 |
| 开机自启 | 已加入 | `~/.local/bin/autostart-dev-apps.sh` 登录后自动调用 `agy-hub` 启动一次 Hub；新 token 仍从 `/tmp/agy-hub-4400.log` 读取。 |
| 会话目录 | 已统一 | 包装脚本默认注入 `--app_data_dir=antigravity`，Hub 可列出统一目录下全部会话（当前 `13` 个，含 IDE 原有 4 个、CLI 原有 8 个与后续新增的 LeetCode 会话）。 |
| Tailscale | 已连通 | 电脑 `archer-ubuntu`（`<本机 tailnet IP>`）与手机 `cc-magic5`（`<手机 tailnet IP>`）在线，直连可 ping 通。 |
| 手机 SSH 服务 | Termux `sshd` 正常 | 手机 `<手机 tailnet IP>:8022` 可达，Termux 已安装 OpenSSH；电脑用 `~/.ssh/id_ed25519` 可登录手机 Termux，用于远程维护。Termux SSH 服务端安装、启停别名（`sshd-on` 仅启动 `sshd`；`sshd-off` 仅停止 `sshd`；彻底退出用 `kill-all`）与加固见 [../09-remote-access.md](../09-remote-access.md) §5。 |
| 手机密钥 | 已授权 | Termux 新生成的 `termux-cc-magic5`（`SHA256:S2yuMdocreTBZFO3WD51Ns5BFfDoVLxIwWRRjjB3unQ`）已加入电脑 `~/.ssh/authorized_keys`。 |
| 手机别名 | 已写入 | 手机 Termux `~/.bashrc` 定义 `_tunnel_bg` 函数与 `alias agyhub="_tunnel_bg agyhub 4400"`：每次执行先叠加 `termux-wake-lock`（不启动 `sshd`），再用 `ssh -fN -M -S ~/.ssh/cm-agyhub -L 4400:127.0.0.1:4400` 在后台建立隧道、不占用终端；重复执行会先清理旧控制套接字与同端口残留 `ssh -L` 进程再重建（2026-12-28 由前台 `ssh -N -L` 升级；原文件备份 `~/.bashrc.bak.<时间戳>`）；旧 Termius 公钥（`SHA256:BksiGU5a...`）仍保留在电脑 `authorized_keys`。 |
| 端口转发 | 已验证 | 手机 Termux → 电脑 SSH 公钥认证成功，手机本地 `127.0.0.1:4400` 经隧道访问电脑 Hub 返回 HTTP `200`。 |
| Termius 方案 | 已放弃 | Termius 安卓版端口转发需 Pro；其新生成的密钥不在电脑 `authorized_keys` 中；App 私有目录 `/data/data/com.server.auditor.ssh.client` 无法从 Termux 读取。当前改用 Termux + `agyhub` 别名。 |
| 手机访问 URL | 已确认 | `http://127.0.0.1:4400/#t=<token>` 中的 token 随 Hub 重启变化；本次 Hub 运行期间打开一次后可在同一浏览器仅访问 `http://127.0.0.1:4400`。 |
| 文档记录 | 已写入 | 本文档已补充日常命令、串行使用约定与跨进程缓存说明（第 1、5.6 节）。 |

### 5.5 整机重启后的重连步骤

电脑整机重启后：

- **自动恢复**：Tailscale（`tailscaled` 开机自启，tailnet IP 不变）、SSH（`ssh.socket` 已启用，`22` 端口监听）、本地网关（`antigravity-router.service` 用户服务）、Antigravity IDE 与 `agy-hub`（均由 `autostart-dev-apps.sh` 登录后自启）。
- **仍会变化**：每次开机 Hub 重启，`#t=<token>` 都会变化并于本次运行期间固定；若登录后先使用 IDE 再转手机，仍按串行约定执行一次 `agy-hub` 重启并取新链接。

重连步骤：

1. 电脑登录桌面后等待自启完成；直接读取本次访问地址（若登录后已用过 IDE 再转手机，执行 `agy-hub` 重启刷新并取新链接）：

```bash
tail -n 10 /tmp/agy-hub-4400.log
agy-hub   # 需要刷新最新数据或重新生成链接时执行
```

2. 手机确认 Tailscale 已连接；打开 Termux 执行 `agyhub`（或 `remote-ctrl` 同时建立文件共享隧道）重新建立 `4400` 隧道（后台运行、立即返回，并自动执行 `termux-wake-lock`；旧隧道会因电脑重启断开，重复执行会先清理旧隧道再重建；该别名保存在手机 `~/.bashrc`）。此方向手机只是 SSH **客户端**，**不需要**在手机启动 `sshd`（即不需要 `sshd-on` 里的 `sshd`）；`sshd-on` 仅在还需要电脑反向 SSH 登录手机时使用（见 [../09-remote-access.md](../09-remote-access.md) §5）。
3. 手机浏览器打开第 1 步得到的完整 URL；本次 Hub 运行期间首次打开后，后续可直接访问 `http://127.0.0.1:4400`。
4. 验证：电脑执行 `agy conversations list` 应列出统一目录 `~/.gemini/antigravity/` 下的会话；`antigravity-mode status` 应显示 `mode: gateway (local router)` 且 `local router: reachable`。

### 5.6 常见问题：跨进程缓存与串行使用约定

- **现象**：在电脑端 IDE 更新 `config-anti-gravity` 后，手机浏览器切回该对话仍只看到较早内容；退出/切换对话或刷新网页都不更新。
- **原因**：Antigravity IDE 与其内置后端（临时端口），以及独立 `agy --hub`（4400 端口）是**多个独立的 `agy` 进程**；它们虽然通过 `--app_data_dir=antigravity` 共享 `~/.gemini/antigravity/` 下的 SQLite 文件，但各自在内存中缓存会话摘要与已加载对话的 trajectory，**没有跨进程缓存失效或实时通知**。
  - Hub 曾打开过某个对话后，会缓存该对话的快照；IDE 后续写入（SQLite WAL）不会推送给 Hub 进程，退出/切换对话或刷新网页只会读取 Hub 内存旧缓存。
  - 因此需要重启 Hub 进程来重新从磁盘加载最新内容；重启会生成新的 `#t=<token>`。
- **这正是采用串行模式的原因**：人的实际使用是「在电脑前用 IDE、离开电脑后用手机」，两种场景天然不同时发生。按第 1.3 节约定，切换入口前执行一次 `agy-hub` 即可，不必每次本地更新都重启，也不存在手机和 IDE 同时编辑同一对话的情况。
- **处理命令**（`agy-hub` 默认即重启）：

```bash
agy-hub
tail -n 10 /tmp/agy-hub-4400.log   # 获取本次新的 #t=<token> 链接
```

- 重启后手机端 SSH 隧道（`agyhub`）无需重建，只需在手机浏览器打开新链接即可。

## 6 备选方案：切回 Google 账号模式使用原生 Mobile App

仅当必须使用原生 Antigravity Mobile App 时，才需要临时放弃本地网关认证：

```bash
antigravity-mode google
/home/archer/.local/bin/agy login
/home/archer/.local/bin/agy remote-control start --name "home-ubuntu"
/home/archer/.local/bin/agy remote-control status
```

1. `antigravity-mode google` 会备份并移除 `~/.gemini/config/config.json` 顶层的 `gateway` 与 `models`，并停止本地路由器；具体行为见 `~/.local/bin/antigravity-mode`。
2. `agy login` 需要完成 Google OAuth 登录（无桌面浏览器时可加 `--no-browser`）；`agy remote-control start` 会注册 systemd 用户服务 `antigravity-cli-daemon.service`。
3. 手机安装 Antigravity Mobile（Android 14+ 或 iOS 26+），用同一 Google 账号登录，在首页 **All devices** 或 **Devices** 中选择 `home-ubuntu`，按提示用生物识别或锁屏密码解锁主机。
4. 如需使用 `remoteControlHostname` 与 `cliRemoteControlHostname` 区分编辑器与 CLI 守护进程：前者是编辑器昵称，后者是 CLI 守护进程昵称（当前配置中 `remoteControlHostname` 为 `home-ubuntu-zero-plume`，CLI 侧可通过 `--name` 或 `cliRemoteControlHostname` 指定）。
5. 使用完毕后恢复本地网关模式：`antigravity-mode gateway`。切换后模型目录与默认模型会按路由器配置重新生成；若此前手动精简过 `models.list`，需要自行确认。

### 6.1 备选方案排障

- 查看守护进程日志：`journalctl --user -u antigravity-cli-daemon -n 50`。
- 检查状态：`agy remote-control status`；若提示总线连接失败，请在已登录的桌面用户会话中执行，或确保 `DBUS_SESSION_BUS_ADDRESS` 与 `XDG_RUNTIME_DIR` 存在。
- 代理问题：本机系统代理为 `127.0.0.1:7890`，`agy` 包装脚本只对直接启动的 CLI 生效；若 systemd 守护进程无法连接 Google，需要检查 `systemctl --user cat antigravity-cli-daemon.service` 并为其配置 `HTTP_PROXY` / `HTTPS_PROXY`。
- 账号可用性：个人 Google 账号默认支持；Workspace / Gemini Team 账号需管理员在 Gemini Admin Console 开启 Remote Control；Gemini Enterprise 不支持 Mobile 与 Web。

## 7 参考来源

- 官方文档：[Remote Control](https://antigravity.google/docs/remote-control/)、[Web UI (`--hub`)](https://antigravity.google/docs/cli/hub/)、[Antigravity Mobile overview](https://antigravity.google/docs/mobile/overview/)、[Authenticate](https://antigravity.google/docs/install/)、[Enterprise authentication](https://antigravity.google/docs/authentication/)
- 本机事实源：[README.md](README.md)、[migration.md](migration.md)、[model-gateway.md](model-gateway.md)、`~/.local/bin/{agy,agy-hub,antigravity-mode}`、`~/.archer.bashrc`、`~/.local/bin/autostart-dev-apps.sh`、`~/.gemini/config/config.json`
- 调研与验证命令：`antigravity-mode status`、`agy login --status`、`agy --help`、`agy remote-control --help`、`agy --hub` 文档、Tailscale 状态与 CLI 二进制字符串检查（2026-12-27/28）。
