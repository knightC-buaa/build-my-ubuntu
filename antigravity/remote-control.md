# Antigravity Remote Control 调研与接入方案

> 本文档记录 2026-12-27 至 2026-12-28 对「手机端 Antigravity 连接电脑端远程控制」在本机的调研结论与可行方案。文档总览见 [README.md](README.md)；双模式模型认证与本地网关细节以 [model-gateway.md](model-gateway.md) 为准；本机 Antigravity 安装、迁移与验证以 [migration.md](migration.md) 为准。

## 1 结论摘要

1. 官方原生 **Antigravity Mobile** 的 Remote Control 功能要求电脑与手机登录**同一个 Google 账号**，且电脑端宿主必须是 **Antigravity App（桌面版）** 或 **Antigravity CLI（`agy`）**；独立版 **Antigravity IDE** 不在官方 Remote Control 宿主列表中。
2. 本机当前处于**本地统一网关模式**：`antigravity-mode status` 显示 `mode: gateway (local router)`，`agy login --status` 显示 `Signed in via Enterprise LLM Gateway (http://127.0.0.1:18765)`。本地网关认证与 Google OAuth 登录是互斥模式，官方没有提供「模型走本地网关、Remote Control 走 Google 身份」的混合模式。
3. 因此在**保持本地网关模式**的前提下，无法通过原生 Antigravity Mobile App 的 Remote Control 连接本机；可行替代是 **`agy --hub` 网页工作台 + Tailscale SSH 端口转发 + 手机浏览器**。
4. 本机已将 CLI/Hub 与 Antigravity IDE/桌面 App 的会话目录统一到 `~/.gemini/antigravity/`；通过 `~/.local/bin/agy` 启动的 Hub 与 CLI 可直接看到并续接 IDE 的既有对话（同一对话避免在 IDE 与 Hub 同时写入）。
5. 如果必须使用原生 Antigravity Mobile App，则只能临时执行 `antigravity-mode google` 切回 Google 账号模式并完成 `agy login`，再用 `agy remote-control start` 暴露主机；此时模型请求不再经过本地网关。

## 2 本机现状核查

| 项目 | 当前值 | 说明 |
| --- | --- | --- |
| Antigravity IDE | `2.10.0` | 已安装于 `~/.local/opt/antigravity-ide/`；不在官方 Remote Control 宿主支持列表中。 |
| Antigravity CLI | `1.6.4` | 二进制位于 `~/.gemini/bin/agy`，包装入口 `~/.local/bin/agy`；支持 `--hub` 与 `remote-control` 子命令。 |
| 独立 Antigravity App | 未安装 | 本机只有 Antigravity IDE 与 Antigravity CLI。 |
| 模型模式 | 本地统一网关 | `antigravity-mode status` 显示 `gateway (local router)`，上游为 `http://127.0.0.1:18765`。 |
| CLI 登录状态 | Enterprise LLM Gateway | `agy login --status` 返回 `Signed in via Enterprise LLM Gateway (http://127.0.0.1:18765)`，没有 Google OAuth 登录态。 |
| Tailscale | 已运行 | 本机 `archer-ubuntu` 地址 `<本机 tailnet IP>`；tailnet 中已有手机节点 `cc-magic5`。 |
| SSH 与终端复用 | 可用 | 本机 `22` 端口监听，已安装 `tmux` 与 `screen`；`4400` 端口当前空闲。 |
| 系统代理 | 手动代理 | GNOME 代理为 `127.0.0.1:7890`；`~/.local/bin/agy` 启动包装会自动转为 `HTTP_PROXY` / `HTTPS_PROXY`，但 systemd 用户守护进程可能不继承代理环境。 |
| 统一会话目录 | `~/.gemini/antigravity/` | 2026-12-28 起 `~/.local/bin/agy` 默认注入 `--app_data_dir=antigravity`，CLI、Hub、IDE/桌面 App 共用同一会话与数据目录；旧 `~/.gemini/antigravity-cli/` 暂留作回滚备份。 |

## 3 官方 Remote Control 的前提与限制

参考官方文档 [Remote Control](https://antigravity.google/docs/remote-control/) 与 [Antigravity Mobile overview](https://antigravity.google/docs/mobile/overview/)：

| 维度 | 官方要求 | 对本机的影响 |
| --- | --- | --- |
| 宿主（电脑端） | Antigravity App（桌面版）或 Antigravity CLI | 独立版 Antigravity IDE 不支持作为 Remote Control 宿主；本机未装独立 App，只能依赖 CLI 或切换到 `agy --hub` 方案。 |
| 客户端 | Antigravity Mobile（Android 14+ / iOS 26+ / iPadOS 26+）、Web（`antigravity.google.com`）或另一桌面端 | 手机需安装原生 App 或浏览器；移动 App 在 EEA、英国、瑞士不可用。 |
| 账号 | 电脑端与客户端登录同一个合格 Google 账号 | 个人 Google 账号全部支持；Workspace / Gemini Team 需管理员开启；**Gemini Enterprise 不支持** Mobile 与 Web。 |
| 身份认证 | Google OAuth 登录 | 与本地网关模式互斥；当前本机没有 Google OAuth 登录态。 |
| 传输 | 加密 WebRTC 或 Google 中继 | 依赖 Google 云端信令与账号身份，不能仅靠本地网关 Token 建立。 |
| 守护进程 | `agy remote-control start` 注册 systemd 用户服务（Linux），使用 CLI 自己的登录凭据 | CLI 登录与编辑器登录相互独立；本地网关未配置时该命令才有 Google 凭据可用。 |

### 3.1 本地网关模式与 Remote Control 互斥的依据

CLI 二进制与日志中可见以下明确行为（`agy` 为编译后二进制，以下为字符串证据）：

- `agy login --status` 输出 `Signed in via Enterprise LLM Gateway (http://127.0.0.1:18765).`，并伴随提示 `Using Enterprise LLM Gateway (...); Google OAuth login is not needed.`。
- 退出命令提示 `cannot log out while using Enterprise LLM Gateway ... remove any gateway entry from ...`，说明网关模式下没有可切换的 Google OAuth 会话。
- 存在认证模式枚举 `AUTH_MODE_ENTERPRISE_GATEWAY`，与个人 Google OAuth 认证互斥；官方文档也未提供混合认证说明。
- 已知其他限制：`--remote-control` 不支持 Application Default Credentials（ADC）；不支持 Cloudtop；`remote-control pair` 与 `unpair` 仅用于 Business 场景。

## 4 推荐方案：`agy --hub` + Tailscale SSH + 手机浏览器

官方文档 [Web UI (`--hub`)](https://antigravity.google/docs/cli/hub/) 明确说明：`agy --hub` 可直接复用本地 CLI 认证与网关配置，绑定 `localhost` 并校验 `Host` / `Origin`，不依赖 Google 云中继；远程访问必须通过 `ssh -L` 本地端口转发。

### 4.1 电脑端启动 Hub

在电脑终端执行（建议放在 `tmux` 中常驻）：

```bash
tmux new -s agy-hub
/home/archer/.local/bin/agy --hub --hub-port 4400 \
  --add-dir /home/archer/software/config-anti-gravity
```

1. 务必使用 `~/.local/bin/agy` 包装脚本启动：它会注入本地网关 Token，并默认传入 `--app_data_dir=antigravity`，使 Hub 与 IDE/桌面 App 共用 `~/.gemini/antigravity/` 的会话历史（详见 [migration.md](migration.md) 第 3.7 节与 `~/.local/bin/agy`）。
2. 终端会打印 `http://127.0.0.1:4400/#t=<token>`，记录完整链接，`#t=` 后的 token 是本次会话的本地认证凭据。
3. 按 `Ctrl+B` 再按 `D` 将 `tmux` 会话转入后台；重新进入用 `tmux attach -t agy-hub`，停止服务用 `tmux kill-session -t agy-hub`。
4. 可选：也可以尝试在 `tmux` 内运行 `agy --hub --remote-control`，但在本地网关模式下没有 Google OAuth 会话，官方 Remote Control 隧道无法按前提建立，实际仍以本地 Web UI 为准。
5. 并发注意：IDE 与 Hub 共享同一数据库时，尽量不要在两个入口同时操作同一个对话，避免非官方保证的写入竞争。

### 4.2 手机端建立 SSH 隧道

1. 手机打开 Tailscale 并登录同一账号，确认能访问 `archer-ubuntu`（`<本机 tailnet IP>`）。
2. 在手机安装 SSH 客户端，推荐 Termux + OpenSSH，或其他支持本地端口转发的 SSH App。
3. 在 Termux 中执行：

```bash
pkg install openssh
ssh -L 4400:127.0.0.1:4400 archer@<本机 tailnet IP>
```

4. 保持该 SSH 会话不退出；手机本地的 `127.0.0.1:4400` 会转发到电脑的 `127.0.0.1:4400`。
5. **两端端口必须一致**：如果电脑端改为 `--hub-port 4401`，手机端也必须写 `ssh -L 4401:127.0.0.1:4401 ...`，否则 Hub 的 `Origin` 校验会返回 `403 Forbidden Origin`。

### 4.3 手机浏览器访问工作台

在手机浏览器打开电脑端打印的完整地址：

```text
http://127.0.0.1:4400/#t=<token>
```

- 首次打开后 token 会从地址栏自动清除，之后可直接访问 `http://127.0.0.1:4400`；也可把页面添加到手机主屏幕作为入口。
- `agy --hub` 只绑定 `127.0.0.1` 并校验 `Host` / `Origin`，**不能**直接用 `http://<本机 tailnet IP>:4400` 访问，也不建议通过 `tailscale serve` 等反向代理改写 `Host` / `Origin`。
- 这是浏览器版 Antigravity Web 工作台，不是原生 Antigravity Mobile App；没有原生 App 的推送通知与 `Watch live` 等特性，但支持查看会话、发消息、审阅 diff 与 artifacts，模型请求继续走本地网关。
- 安全提醒：`#t=` token 等同于本机登录凭据，不要泄露或暴露到公网；用完断开手机端 SSH 并停止电脑端 Hub。

### 4.4 更轻量的终端方案

如果不需要图形界面，可在手机 Termux 通过 Tailscale 直接 SSH 到电脑运行终端：

```bash
ssh archer@<本机 tailnet IP>
cd /home/archer/software/config-anti-gravity
/home/archer/.local/bin/agy
```

或运行 `agy agentview` 进入多会话面板。终端 TUI 同样完全走本地网关，不需要 Google OAuth 登录，并通过包装脚本与 IDE 共用 `~/.gemini/antigravity/` 会话目录。

### 4.5 本机实施状态（2026-12-28）

| 项目 | 状态 | 说明 |
| --- | --- | --- |
| 电脑端 Hub | 已启动 | 在 `tmux` 会话 `agy-hub` 中运行 `/home/archer/.local/bin/agy --hub --hub-port 4400 --add-dir /home/archer/software/config-anti-gravity`，监听 `127.0.0.1:4400`，日志在 `/tmp/agy-hub-4400.log`；访问地址形如 `http://localhost:4400/#t=<token>`，本次 token 不写入文档，查看日志获取。 |
| 会话目录 | 已统一 | 包装脚本默认注入 `--app_data_dir=antigravity`，Hub 可列出全部 `13` 个会话（含 IDE 原有 4 个与 CLI 原有 8 个，以及后续新增的 LeetCode 会话）。 |
| Tailscale | 已连通 | 电脑 `archer-ubuntu`（`<本机 tailnet IP>`）与手机 `cc-magic5`（`<手机 tailnet IP>`）在线，直连可 ping 通。 |
| 手机 SSH 服务 | Termux `sshd` 正常 | 手机 `<手机 tailnet IP>:8022` 可达，Termux 已安装 OpenSSH；电脑用 `~/.ssh/id_ed25519` 可登录手机 Termux，用于远程维护。 |
| 手机密钥 | 已授权 | Termux 新生成的 `termux-cc-magic5`（`SHA256:S2yuMdocreTBZFO3WD51Ns5BFfDoVLxIwWRRjjB3unQ`）已加入电脑 `~/.ssh/authorized_keys`。 |
| 手机别名 | 已写入 | 手机 Termux `~/.bashrc` 新增 `alias agyhub="ssh -N -L 4400:127.0.0.1:4400 archer@<本机 tailnet IP>"`（原文件备份 `~/.bashrc.bak.20261228-005737`）；旧 Termius 公钥（`SHA256:BksiGU5a...`）仍保留在电脑 `authorized_keys`。 |
| 端口转发 | 已验证 | 手机 Termux → 电脑 SSH 公钥认证成功，手机本地 `127.0.0.1:4400` 经隧道访问电脑 Hub 返回 HTTP `200`。 |
| Termius 方案 | 已放弃 | Termius 安卓版端口转发需 Pro；其新生成的密钥不在电脑 `authorized_keys` 中；App 私有目录 `/data/data/com.server.auditor.ssh.client` 无法从 Termux 读取。当前改用 Termux + `agyhub` 别名。 |
| 手机访问 URL | 已确认 | `http://127.0.0.1:4400/#t=<token>` 中的 token 随 Hub 重启变化，Hub 运行期间打开一次后可在同一浏览器仅访问 `http://127.0.0.1:4400`。 |
| 文档记录 | 已写入 | 本节已记录于本文档；2026-12-28 06:18 重启 Hub 后已验证手机端/浏览器页面可列出全部 13 个会话（含 `config-anti-gravity` 最新状态与 LeetCode 对话）；状态卡旧的排查见第 4.7 节。 |

### 4.6 整机重启后的重连步骤

电脑整机重启后：

- **自动恢复**：Tailscale（`tailscaled` 开机自启，tailnet IP 不变）、SSH（`ssh.socket` 已启用，`22` 端口监听）、本地网关（`antigravity-router.service` 用户服务）、Antigravity IDE（`autostart-dev-apps.sh` 登录后自启）。
- **不会自动恢复**：`tmux` 会话 `agy-hub` 会随重启消失，电脑端 `agy --hub` 进程停止，上一次的 `#t=<token>` 与之绑定而失效。

重连步骤：

1. 电脑登录桌面后重新启动 Hub（每次启动 token 都会变化）。电脑端已写入别名 `agy-hub`（定义在 `~/.archer.bashrc`，dotfiles 副本在 `~/build-my-ubuntu/dotfiles/user-home/.archer.bashrc`）；在终端直接执行：

```bash
agy-hub
```

等价于以下手动命令（若 `agy-hub` tmux 会话已存在会跳过启动，只打印当前日志中的访问地址）：

```bash
tmux new-session -d -s agy-hub '/home/archer/.local/bin/agy --hub --hub-port 4400 --add-dir /home/archer/software/config-anti-gravity 2>&1 | tee /tmp/agy-hub-4400.log'
cat /tmp/agy-hub-4400.log
ss -ltn | grep 4400
```

从输出中复制新的 `http://localhost:4400/#t=<token>`。

2. 手机确认 Tailscale 已连接；打开 Termux，输入 `agyhub` 重新建立 `4400` 隧道（旧隧道会因电脑重启断开；该别名保存在手机 `~/.bashrc`，电脑重启不影响它）。如手机也重启过，先在 Termux 执行 `sshup` 启动 `sshd` 与唤醒锁。
3. 手机浏览器打开第 1 步得到的新完整 URL；在本次 Hub 运行期间首次打开后，后续可直接访问 `http://127.0.0.1:4400`。
4. 验证：电脑执行 `agy conversations list` 应仍列出统一目录 `~/.gemini/antigravity/` 下的 13 个会话；`antigravity-mode status` 应显示 `mode: gateway (local router)` 且 `local router: reachable`。

### 4.7 常见问题：手机网页状态不更新或新会话不显示

- **现象**：在电脑端 IDE 使用 `config-anti-gravity`，同时在手机端 Hub 操作 LeetCode 对话；随后手机退出 LeetCode、电脑关闭 `config-anti-gravity`，手机再切回 `config-anti-gravity` 时仍只能看到较早的内容，退出/切换对话无效。
- **原因**：Antigravity IDE 与其内置后端（如端口 `40405`），以及独立 `agy --hub`（端口 `4400`）是**多个独立的 `agy` 进程**；它们虽然通过 `--app_data_dir=antigravity` 共享同一套 `~/.gemini/antigravity/` SQLite 文件，但各自在内存中维护会话摘要与已加载对话的 trajectory 缓存，**没有跨进程缓存失效或实时通知**。
  - 当手机端 Hub 曾打开过 `config-anti-gravity` 后，该 Hub 进程会把当时的 trajectory 缓存在内存中；电脑 IDE 后续对同一对话的写入（SQLite WAL）不会推送到 Hub 进程。
  - 在 Hub 中退出当前对话、切换对话或刷新网页只会重新请求 Hub 内存里的缓存，**不会从磁盘重新加载**；因此必须重启 Hub 进程才能看到本地 IDE 最新更新的内容。
  - 即使本地和远程操作的是**不同**对话（如本地改 `config-anti-gravity` + 远程操作 LeetCode），两个独立 `agy` 进程之间的缓存也不会同步；只有各自进程自己写入的数据会反映在自己的内存中。
- **处理**：在电脑端重启 4400 端口的 Hub 进程，使其重新从 SQLite 加载最新会话数据：

```bash
tmux kill-session -t agy-hub 2>/dev/null || true
pid=$(ss -ltnp 2>/dev/null | grep ':4400 ' | sed -n 's/.*pid=\([0-9]\+\).*/\1/p' | head -1)
[ -n "$pid" ] && kill "$pid"
agy-hub
tail -n 10 /tmp/agy-hub-4400.log   # 获取本次新的 #t=<token> 链接
```

- 重启后 token 会变化；手机端 SSH 隧道（`agyhub`）仍然可用，只需在手机浏览器打开新链接（`http://127.0.0.1:4400/#t=<token>`）。
- **规避建议**：
  1. 手机端查看前若本地 IDE 刚更新过同一对话，先重启电脑端 Hub 再刷新。
  2. 如只需要偶尔看最新内容/续接，可用手机 Termux 直接 SSH 到电脑执行 `agy agentview` 或 `agy --conversation <id>`：CLI 每次新启进程，启动时会从数据库读取最新状态，不会受长期运行 Hub 缓存影响（但同样避免同一对话在 IDE 与 CLI 同时写入）。
  3. 若希望两端真正实时同步，应让桌面与手机浏览器都连接同一个 Hub 进程（例如都用 `http://127.0.0.1:4400`），不要一边用 IDE 内置对话面板、一边用独立 Hub 并行操作。
- **并发提醒**：IDE 与 Hub 同时操作同一个对话仍存在写入竞争风险，尽量避免。

可选优化：若不想每次手动建 `tmux`，可把上述启动命令加入桌面登录自启（如 `~/.config/autostart/` 或 systemd 用户服务）；但新 token 仍需从 `/tmp/agy-hub-4400.log` 读取。

## 5 备选方案：切回 Google 账号模式使用原生 Mobile App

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

### 5.1 备选方案排障

- 查看守护进程日志：`journalctl --user -u antigravity-cli-daemon -n 50`。
- 检查状态：`agy remote-control status`；若提示总线连接失败，请在已登录的桌面用户会话中执行，或确保 `DBUS_SESSION_BUS_ADDRESS` 与 `XDG_RUNTIME_DIR` 存在。
- 代理问题：本机系统代理为 `127.0.0.1:7890`，`agy` 包装脚本只对直接启动的 CLI 生效；若 systemd 守护进程无法连接 Google，需要检查 `systemctl --user cat antigravity-cli-daemon.service` 并为其配置 `HTTP_PROXY` / `HTTPS_PROXY`。
- 账号可用性：个人 Google 账号默认支持；Workspace / Gemini Team 账号需管理员在 Gemini Admin Console 开启 Remote Control；Gemini Enterprise 不支持 Mobile 与 Web。

## 6 参考来源

- 官方文档：[Remote Control](https://antigravity.google/docs/remote-control/)、[Web UI (`--hub`)](https://antigravity.google/docs/cli/hub/)、[Antigravity Mobile overview](https://antigravity.google/docs/mobile/overview/)、[Authenticate](https://antigravity.google/docs/install/)、[Enterprise authentication](https://antigravity.google/docs/authentication/)
- 本机事实源：[README.md](README.md)、[migration.md](migration.md)、[model-gateway.md](model-gateway.md)、`~/.local/bin/agy`、`~/.local/bin/antigravity-mode`、`~/.gemini/config/config.json`
- 调研命令：`antigravity-mode status`、`agy login --status`、`agy --help`、`agy remote-control --help`、`agy --hub` 文档、Tailscale 状态与 CLI 二进制字符串检查（2026-12-27）。
