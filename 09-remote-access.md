# 远程接入:双向 SSH、Tailscale 与 tmux 只读围观

> **状态:已配置,关键路径全部实测(2026-10-15);真机(Android)已实际接入 —— 经 tailnet 与经局域网两条路都通。**
> **电脑 → 手机 Termux SSH 服务端已配置并实测(LAN 2026-11-21;tailnet 2026-12-28 确认可达),见 §5。**
> **电脑 → 手机只读文件共享(rclone + SSH 隧道,共享 `~/code`)已配置并实测(2026-12-28),见 §6。**
> **远程值守模式(B 状态:定时唤醒 + 远程 SSH 期间保持唤醒)已实现并实测(2026-12-30),见 §9;2027-01-02 修复 timer 首次触发后卡死不再排期的问题(改为 oneshot 中转服务触发,已重新安装并通过 verify.sh)。**
> 本文是**执行记录** —— 为什么这么选、怎么装的、
> 只读机制到底怎么用,以及**对起草稿三处错误的更正**。
> **装了哪些包、版本号、来源**归 [02-install-software.md](02-install-software.md) §四(SSOT);
> **配置现状以 `~/.tmux.conf`、`/etc/ssh/sshd_config.d/99-remote.conf`、`ufw status` 的实际值为准。

---

## 1 需求与结论

场景:家里 Linux 挂着**物理显示器、现场有人**。本地用 tmux 干活,屏幕实时可见;
外出用**手机 / 笔记本经 Tailscale + SSH 接入同一个 tmux**,**默认只读**围观,必要时切读写。

| # | 需求 | 结论 |
|---|---|---|
| 1 | 外出能看家里这块屏 | ✅ Tailscale 虚拟网 + OpenSSH + tmux 多路 attach |
| 2 | 默认只读,现场可解锁 | ✅ 机制见 §4 —— **原草稿的三条命令是错的** |
| 3 | 语音 | 走微信 / 会议,**不绑 Linux**(不在本文范围) |
| 4 | 不用 VNC / `ssh -X` | ✅ 见 §2.2 |
| 5 | 公网 IPv6 备份通道 | ❌ **主动放弃** —— 理由见 §2.3 |
| 6 | 电脑经 SSH 连接安卓手机(拉取文件 / 远程维护) | ✅ Termux + OpenSSH `sshd`(端口 8022,LAN 与 tailnet 均可),见 §5 |
| 7 | 手机按需只读阅读电脑 `~/code`(不占手机存储) | ✅ `rclone serve http --read-only` 仅监听 `127.0.0.1:8080` + SSH 隧道 `pcfiles`,见 §6 |
| 8 | 远程值守(B 状态:定时唤醒 + 远程 SSH 期间保持唤醒) | ✅ systemd timer(`WakeSystem=true`)+ 窗口守护进程 + `remote-mode on/off/status`;已实测,见 §9 |
| 9 | 手机远程桌面控制(GUI) | ✅ RustDesk 1.5.5 + 直连 IP + 仅白名单手机 Tailscale IP,见 §10.1 |

---

## 2 选型

### 2.1 为什么是 tmux 多路 attach

一个 session,多 client 同时 attach —— 家里那块屏和手机看到的**是同一个终端**,不是镜像、不是投屏。
读写权限**绑定在单个 client 上**(`#{client_readonly}`),所以"现场可写、远程只读"能同时成立。
最小复杂度,同时支持物理机 + 手机 + 笔记本三方接入。

### 2.2 为什么不用 VNC / `ssh -X`

- VNC 是**像素级共享**:手机窄屏会反过来改物理机的分辨率/布局,且带宽和延迟都差。
- `ssh -X` 只能转发单个图形程序,拿不到"同一块终端"这个语义,且本方案的 sshd 已明确 `X11Forwarding no`。

### 2.3 IPv6 备线为什么最后砍了(列全,存档)

一开始定的是「Tailscale 主 + 公网 IPv6 备」,后来**主动砍掉**,只保 Tailscale 一条路。原因是**方案内部冲突**:

| 事实 | 依据 |
|---|---|
| 本机**确有公网 IPv6** | `<本机公网 IPv6>`(电信),`tailscale netcheck` 也报 `IPv6: yes` |
| 路由器 WAN 上也**有公网 IPv4** | netcheck 的 STUN 结果 `<路由器公网 IP>:<STUN 端口>` |
| 但要走 IPv6 备线,必须同时满足 | ① 小米路由器放行 IPv6 入站 ② 本机防火墙对**全球**开 22 ③ 地址变化要 DDNS |
| 而 ② 与「防火墙只放 `tailscale0`」**直接打架** | 见 §3.5 |

**取舍**:既然 IPv6 备线要付出的代价是"22 端口全球裸开",而收益只是"Tailscale 挂了时的备用路" ——
不值。**这条路留着不关死**,哪天真需要,照着本节的三个条件补即可。

### 2.4 Tailscale 的已知代价(接受)

- **依赖 FlClash**:`tailscale netcheck` 首行实测 `tshttpproxy: using proxy "http://127.0.0.1:7890"` ——
  tailscaled **自动读取 GNOME 的 manual 代理设置**并走它。GNOME 代理当前是 `manual` / `127.0.0.1:7890`。
  → **FlClash 没跑(或核心没点「播放」)时,Tailscale 控制面可能连不上。**
- **中继延迟高**:打洞失败会退到 DERP。实测最近节点是**圣弗朗西斯科 175.5ms**,香港反而 237.9ms。
- 打洞条件尚可:`UDP: true`、`MappingVariesByDestIP: false`(端点无关映射,利好直连)。
  **真机接入已跑通**(见 §7),但**那次走的是直连还是 DERP 中继仍未知** —— 事后回溯不到(重启清了
  WireGuard 统计);下次手机在线时看 `tailscale status` 该 peer 的最后一列即知。

---

## 3 安装过程(可复现 —— 电脑端作为 SSH 服务端:手机/笔记本 → 电脑)

> 提权走 `pkexec`(本机 `sudo` 是 sudo-rs,见 [02-install-software.md](02-install-software.md) §五)。

### 3.1 密钥

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N '' -C "archer@$(hostname)"
cat ~/.ssh/id_ed25519.pub >> ~/.ssh/authorized_keys
chmod 700 ~/.ssh; chmod 600 ~/.ssh/authorized_keys ~/.ssh/id_ed25519
```

**不设口令**,理由:有口令则手机端每次连接都要敲。
代价是密钥文件本身成了单点 —— 靠"仅密钥 + `AllowUsers` + ufw 只放 `tailscale0`"来兜(见 §2.3 的取舍)。

**`~/.ssh/authorized_keys` 实际有三把(2026-10-15 实测 / 2026-12-28 补充):**

| 指纹 | 来历 | 谁在用 |
|---|---|---|
| `SHA256:Qy95pxgdwaKxG6ufsamrn+nl4CKulWy5MbdcKzQgbSQ` | 上面 `ssh-keygen` 生成的本机密钥(`~/.ssh/id_ed25519`) | 本机自连、局域网与 `tailscale0` 自测;**电脑 → 手机 Termux SSH 也用它**(见 §5.6) |
| `SHA256:BksiGU5a1PB3+PtbL9Ynu/uCFOJ6IA0bfa1qUM6irRY` | **手机 SSH 客户端(Termius)自己生成的**(文件里无 comment,10-15 追加) | 手机(内网、tailnet 两条路都用它;旧密钥仍保留在 `authorized_keys`) |
| `SHA256:S2yuMdocreTBZFO3WD51Ns5BFfDoVLxIwWRRjjB3unQ` | 手机 Termux 新生成的 `termux-cc-magic5`(12-28 追加) | 手机 Termux → 电脑(`agyhub` SSH 隧道,见 [antigravity/remote-control.md](antigravity/remote-control.md) §5.4) |

> ⚠️ **原计划的"同一把密钥装进 Android 和 Windows 两边"没有成立** —— 手机端用的是它自己那把公钥,
> **不用从本机拷私钥过去**。Windows 笔记本尚未接入(见 §8.6),那条老装法**别照抄**。
>
> **双向密钥分工(不共用私钥):**
> - **手机 → 电脑(方向一)**:手机端自生成密钥,公钥加入电脑 `~/.ssh/authorized_keys`(上表第 2、3 行)。
> - **电脑 → 手机(方向二,§5)**:电脑用本机 `~/.ssh/id_ed25519`,公钥加入手机 Termux `~/.ssh/authorized_keys`(上表第 1 行)。

### 3.2 装包

```bash
pkexec apt-get install -y openssh-server tmux
```

> Ubuntu 26.04 走的是 **`ssh.socket` 按需激活**(不是常驻 `ssh.service`)。
> 改完配置要 `systemctl restart ssh.socket`,单看 `systemctl is-active ssh.service` 会以为是 inactive。
> 装 `openssh-server` 会一并安装 `openssh-sftp-server`(SFTP 子系统开箱可用,rsync/scp 亦不受 `AllowTcpForwarding no` 影响)。

### 3.3 sshd 加固(独立片段,不碰主配置)

**新建** `/etc/ssh/sshd_config.d/99-remote.conf`:

```
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
PermitRootLogin no
AllowUsers archer
X11Forwarding no
```

> **为什么放 `sshd_config.d/`**:主配置 `/etc/ssh/sshd_config` 的**第 24 行**就是
> `Include /etc/ssh/sshd_config.d/*.conf`,在顶部 —— 而 sshd 是**先读到的值生效**,
> 所以 drop-in **优先于主配置里的默认值**。这样改主配置一行都不用动。

```bash
sshd -t                                    # 先校验,别把 sshd 改崩
pkexec systemctl restart ssh.socket
```

生效值(`sshd -T` 实测):`permitrootlogin no` · `passwordauthentication no` ·
`kbdinteractiveauthentication no` · `pubkeyauthentication yes` · `allowusers archer` · `x11forwarding no`。

### 3.4 注销后保活

```bash
pkexec loginctl enable-linger archer
```

### 3.5 ufw(只放 `tailscale0` + 局域网)

```bash
pkexec bash -c '
ufw default deny incoming
ufw default allow outgoing
ufw allow from 192.168.31.0/24 to any port 22 proto tcp comment "LAN SSH"
ufw allow in on tailscale0 comment "Tailscale"
ufw --force enable
'
```

> ⚠️ **开工前 ufw 是 `ENABLED=no`** —— 装了、系统服务显示 active(`active (exited)`,oneshot 跑过了),
> 但**规则一条没加载**,等于没有防火墙。这是个容易骗过 `systemctl is-active` 的状态,
> 判断真伪要看 **`ufw status`** 或 `/etc/ufw/ufw.conf` 的 `ENABLED`。

### 3.6 tmux 配置

`~/.tmux.conf`:

```
set -g window-size largest
```

服务端兜底,防止手机窄屏把物理机上的布局挤变形(客户端侧另用 `ignore-size`,见 §4)。

### 3.7 Tailscale

```bash
curl -fsSL https://pkgs.tailscale.com/stable/ubuntu/resolute.noarmor.gpg \
  -o /tmp/ts-keyring.gpg
curl -fsSL https://pkgs.tailscale.com/stable/ubuntu/resolute.tailscale-keyring.list \
  -o /tmp/ts.list
pkexec bash -c '
  install -m 0644 -o root -g root /tmp/ts-keyring.gpg /usr/share/keyrings/tailscale-archive-keyring.gpg
  install -m 0644 -o root -g root /tmp/ts.list /etc/apt/sources.list.d/tailscale.list
  apt-get update -qq && apt-get install -y tailscale
'
tailscale up --hostname=archer-ubuntu     # 授权只能本人在浏览器点
pkexec tailscale set --operator=archer    # 之后管理免 root
```

> **`resolute` 分支实测存在**(`dists/resolute/Release` → HTTP 200),所以**不用**退到静态 tarball。
> 签名密钥指纹 `2596 A99E AAB3 3821 893C  0A79 458C A832 957F 5868`,与 Tailscale 官方公布的一致。
> 先下到 `/tmp` 检查再交给 root 安装,不把 `curl` 直接管道给 `tee`。

---

## 4 tmux 只读机制(**原草稿三处错误更正**)

这一节是本文最重要的部分。原草稿(`8-.md`)写的解锁方式**在 tmux 3.6a 上根本跑不通**,
逐条实测结果:

| 原草稿的写法 | 实测结果 |
|---|---|
| `set-option -c /dev/pts/N client-readonly off` | ❌ **`command set-option: unknown flag -c`** —— 没有 `-c` 这个 flag |
| `Ctrl-b :` 里 `set client-readonly on` | ❌ **`invalid option: client-readonly`** —— `client-readonly` 根本不是 option |
| 「只读端不能自己 `Ctrl-b d` detach」 | ❌ **实测能退出**,会话不受影响 |

> **只读的定义是「只有绑定到 `detach-client` / `switch-client` 的按键才有效」** ——
> 也就是说**只读端永远能自己 `d` 退出**,那正是它的设计意图(能进来就一定出得去)。
> 原草稿把这条写成"不能",是理解反了。

### 4.1 只读/可写的实际状态

```bash
# 列出所有 client 及其读写状态
tmux list-clients -F '#{client_tty}  #{?client_readonly,只读,可写}  flags=[#{client_flags}]'
```

`#{client_readonly}` 是布尔格式变量(实测有 `1`/`0`),`#{client_flags}` 直接吐原始 flag 列表。
实测三种 attach 方式的差别:

| 命令 | 实测 `flags` |
|---|---|
| `tmux attach -f read-only -t work` | `attached,focused,read-only,UTF-8` |
| `tmux attach -r -t work`(旧式) | `attached,focused,ignore-size,read-only,UTF-8` |
| `tmux attach -t work` | `attached,focused,UTF-8` |

> **`-r` 会同时打开 `read-only` 和 `ignore-size`**;`-f read-only` 只开只读。
> 手机端**两个都要**(`-f read-only,ignore-size`):只读防误触,`ignore-size` 防窄屏改布局。

### 4.2 ⚠️ `refresh-client -f '!read-only'` 是**上游 bug**,别用

按 man page 的语法,`refresh-client -f '!read-only' -t <tty>` 应该能关掉只读。**实测静默无效。**

读了 tmux 3.6a 的源码 `server-client.c` / `server_client_set_flags()`,取反分支是:

```c
if (not) {
    if (c->flags & CLIENT_READONLY)
        flag &= ~CLIENT_READONLY;   /* 客户端本来就是只读 → flag 被清成 0 */
    c->flags &= ~flag;              /* 然后 &= ~0,什么也没做 */
}
```

**恰好在你需要它的时候(客户端已经是只读)变成空操作。** `!ignore-size` 没事,
因为那个 `if` 只动 `CLIENT_READONLY` 位。
**tmux master 上这段代码一模一样 —— 截至 2026-10-15 未修**,所以别等升级。

### 4.3 日常只有这 5 条

```bash
tmux ls                                          # 看有哪些会话
tmux new -A -s work                              # 建,或已有就进
tmux attach -f read-only,ignore-size -t work     # 只读进(手机围观)
tmux attach -f ignore-size -t work               # 可写进(桌面干活 / 手机接管)
tmux kill-session -t work                        # 拆台(唯一不可逆,慎用)
# 离开不用命令: Ctrl-b d / 关窗口 / 断 SSH —— 会话都还在
```

**三条要知道的:**

1. **只读那条为什么带 `ignore-size`** —— 手机竖屏窄,`ignore-size` 让 tmux **忽略手机的尺寸**,
   于是窄屏**不会把物理机上的布局挤变形**;顺带,手机怎么转屏、怎么调字号,**物理机那边都不动**。
   实测:`attach -f read-only` 只开只读;旧式 `attach -r` 会**同时**开 `read-only` + `ignore-size`(见 §4.1)。
2. **「离开」和「结束」是两回事** —— `Ctrl-b d` / 关窗口 / 断 SSH 都只是 detach,**会话还在**;
   只有 `kill-session`,或在会话里 `exit` 掉最后一个 shell,才真结束。
3. ⚠️ **「关掉终端窗口」和「在 tmux 里敲 `exit`」结果相反** ——
   前者是 detach(会话还在),后者让最后一个 shell 退出 → **会话结束**。两个动作长得像,别混。

### 4.4 只读不等于安全

只读只挡"发按键",**远程仍然能完整看到屏幕输出**。真正的安全边界是 SSH 密钥 + ufw,
不是 `client-readonly`。

---

## 5 手机 Termux SSH 服务端配置(电脑 → 手机)

> 本节记录在安卓手机安装 Termux 并启用 `sshd`,使 Ubuntu 能通过 SSH 连接手机(用于 `rsync` 拉取文件、`ffmpeg` 转换与远程维护)。
> 与 §3 相反方向:§3 是手机/笔记本连电脑(端口 22),本节是电脑连手机(端口 8022)。两个方向密钥独立(见 §3.1)。
>
> 实例记录(手机局域网 IP `192.168.31.16`、用户名 `u0_a357`、完整公钥行、m3u8 转码后续流程)见本地文档 `~/code/mgr_phone/0-termux-ssh-setup.md`。

### 5.1 安装 Termux

从 GitHub Releases 下载安装,不使用 Google Play 版本(已停止维护):

```
https://github.com/termux/termux-app/releases
```

下载 `termux-app_v0.118.x+github-debug_universal.apk`,允许安装未知来源应用后安装。不要混用 F-Droid 版本,两者签名不同,不能互相覆盖安装。

### 5.2 初始化并安装 OpenSSH

```bash
pkg update -y && pkg upgrade -y
pkg install -y openssh
```

### 5.3 授权手机存储 & Termux 保活

```bash
termux-setup-storage
```

弹窗点允许。验证:`ls ~/storage/shared` 能看到 `Download`、`DCIM` 等目录。此后手机文件路径为 `/storage/emulated/0/...` 或 `~/storage/shared/...`。

**应用启动管理**:设置 → 应用 → 应用启动管理 → 找到 Termux → 改为「手动管理」,并打开「后台活动」。

### 5.4 启动 sshd

```bash
sshd
```

默认监听 8022 端口。确认进程:`ps -A | grep sshd`。

### 5.5 获取用户名和 IP

```bash
whoami
```

输出即 SSH 用户名(本次实例为 `u0_a357`,重装 Termux 可能变化)。

获取 IP 的注意点:`ip addr` 在 Android 上报 `cannot bind netlink socket`(SELinux 不允许普通 App 使用 netlink),改用手机「设置 → WLAN → 当前网络 → IP 地址」,或:

```bash
pkg install -y net-tools && ifconfig wlan0
```

> **局域网与 Tailscale 两条路**:手机在路由器上绑定静态 IP 后,家里局域网可用 `<手机局域网 IP>`(本次 `192.168.31.16`);
> 手机开启 Tailscale 或外出时,局域网地址可能超时,可走 tailnet `<手机 tailnet IP>:8022`(需手机打开 Tailscale,见 [antigravity/remote-control.md](antigravity/remote-control.md) §5.4 已实测可达)。
> 因此 §5.9 中**不要**写死 `ListenAddress <手机局域网 IP>`。

### 5.6 配置公钥登录

在 Ubuntu 上查看公钥(如果没有公钥需要先 `ssh-keygen -t ed25519` 生成一个):

```bash
cat ~/.ssh/id_ed25519.pub
```

Termux 中执行以下一条命令(把公钥写入 `authorized_keys`):

```bash
mkdir -p ~/.ssh && chmod 700 ~/.ssh && echo '<电脑公钥,完整一行>' >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys && wc -l ~/.ssh/authorized_keys
```

公钥为 Ubuntu `~/.ssh/id_ed25519.pub` 的完整内容(本次实例注释为 `archer@archer-System-Product-Name`;完整公钥行见本地 `mgr_phone/0-termux-ssh-setup.md`)。输出 `1` 即写入成功。

### 5.7 验证连接

Termux 中重启 sshd 并观察日志:

```bash
pkill sshd
sshd -d -p 8022
```

Ubuntu 上连接:

```bash
ssh -p 8022 <手机用户名>@<手机局域网 IP>
```

不再提示密码、直接进入 Termux,且手机端日志出现 `Accepted publickey for <手机用户名>` 即成功。

注意:`sshd -d` 为调试模式,每次连接结束后会自动退出,仅用于排障;日常使用不带 `-d`。

完成 §5.8 的别名配置后,可直接用 `ssh phone` 连接。

### 5.8 日常使用

#### 5.8.1 手机端:启动与退出 alias

已写入 Termux 的 `~/.bashrc`:

```bash
alias sshd-on="sshd; echo 'sshd started'"
alias sshd-off="pkill sshd || true"
alias kill-all='history -a; setsid sh -c "termux-wake-unlock; sync; sleep 1; kill -9 -1" >/dev/null 2>&1'
```

- `sshd-on`:仅启动手机端 `sshd`(电脑反向 SSH 登录手机时用),不叠加唤醒锁。
- `sshd-off`:仅停止手机端 `sshd`,不影响后台隧道(`pcfiles`/`agyhub`/`remote-ctrl`)与唤醒锁。
- `sshd-on` / `sshd-off` 命名说明:原 `sshup`/`sshoff` 只管手机端 `sshd` 守护进程,与出站 SSH 隧道(`agyhub`/`pcfiles`)不是一回事,改用 `sshd-*` 明确对象。
- `kill-all`:彻底退出 Termux(已剥离 `sshd` 与 `termux-wake-lock` 的分离职责之外,自身按"彻底退出"语义包含 `termux-wake-unlock`):
  - `history -a`:先把当前 shell 内存中的历史追写到历史文件,避免随后的 `SIGKILL` 丢历史;
  - `setsid sh -c ...`:脱离当前会话/控制终端在独立 session 里执行后续清理,避免清理过程自身被会话退出中断;
  - `termux-wake-unlock`:释放唤醒锁(彻底退出时一并清理,避免残留);
  - `sync` + `sleep 1`:写盘并短暂等待后再强杀,降低丢数据风险;
  - `kill -9 -1`:向当前 UID 下所有 Termux 进程发 `SIGKILL`,彻底退出 Termux(也会终止后台隧道);仅影响 Termux 自身 UID,不影响其他安卓应用(QQ/微信等各自独立 UID)。
- 唤醒锁:出站隧道 `_tunnel_bg`(§6.1)在每次建立 `pcfiles`/`agyhub`(或 `remote-ctrl` 同时建立两条)前自动执行 `termux-wake-lock`;`kill-all` 彻底退出时会自动 `termux-wake-unlock`;若只想单独释放唤醒锁,手动执行 `termux-wake-unlock`。
- 已经打开的 Termux 会话需要 `source ~/.bashrc` 才能用;新开会话自动生效。

#### 5.8.2 Ubuntu 端:SSH 别名

写入 `~/.ssh/config`(权限 600):

```
Host phone
    HostName <手机局域网 IP>
    Port 8022
    User <手机用户名>
    IdentityFile ~/.ssh/id_ed25519
    ServerAliveInterval 30
    ServerAliveCountMax 3
```

本次实例配置为 `HostName 192.168.31.16`、`User u0_a357`(以 `~/.ssh/config` 实际值为准)。

之后直接 `ssh phone` 即可。手机已在路由器上绑定静态 IP(`<手机局域网 IP>`,本次 `192.168.31.16`),正常情况下无需再改 `HostName`;若路由器重置或手机换了网络,需同步修改此处及本文其他出现地址的地方。

> 外出或手机开启 Tailscale 时,可直连 `<手机 tailnet IP>` 的 8022 端口(如另建 `Host phone-ts` 别名指向该地址),见 §5.5。

### 5.9 SSH 加固(仅公钥登录)

主配置 `$PREFIX/etc/ssh/sshd_config` 首行已有 `Include .../sshd_config.d/*.conf`,因此加固配置写在独立文件里,便于维护和回滚:

`$PREFIX/etc/ssh/sshd_config.d/99-hardening.conf`

```
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AuthenticationMethods publickey
PermitRootLogin no
PermitEmptyPasswords no
AllowUsers u0_a357
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
AllowAgentForwarding no
AllowTcpForwarding no
PermitTunnel no
```

> `AllowUsers` 填手机实际用户名(本次实例为 `u0_a357`,与 `whoami` 一致;重装 Termux 后需同步替换)。

写入后校验并重启(在手机本地 Termux 执行,避免在 SSH 会话里执行 `pkill sshd` 把自己踢掉):

```bash
sshd -t && pkill sshd; sshd
```

Ubuntu 侧验证:

```bash
ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password -p 8022 <手机用户名>@<手机局域网 IP> true
# 预期:Permission denied (publickey).
```

`ssh -vv` 中应只看到 `Authentications that can continue: publickey`,说明密码入口已关闭。

说明:

- `AllowUsers <手机用户名>` 与 Termux 用户名绑定。
- 监听地址目前仍是 `0.0.0.0:8022` 和 `[::]:8022`。Android 无 root 无法用防火墙收紧;手机已在路由器绑定静态 IP(`<手机局域网 IP>`)。
- **不要写死 `ListenAddress <手机局域网 IP>`**:虽可进一步收窄纯局域网暴露面,但会同时挡掉经 Tailscale `<手机 tailnet IP>:8022` 的访问(见 §5.5),且路由器重置或手机换网络时 sshd 会启动失败、需同步修改。只有完全不用 Tailscale、仅纯局域网访问时才考虑设置。
- `AllowTcpForwarding no` 不影响 rsync/scp/sftp;将来需要 `ssh -L` 端口转发时再改回 yes。
- 回滚:删除 `99-hardening.conf` 后重启 sshd 即可恢复默认。

### 5.10 常见问题

| 现象 | 原因与处理 |
|---|---|
| `cannot bind netlink socket` | Android SELinux 限制,属正常现象;改用手机设置或 `net-tools`/Termux:API 查 IP |
| `Connection timed out` | 手机与电脑不在同一网段;手机开了 VPN(或开 Tailscale 后局域网 IP 不可达,改走 `<手机 tailnet IP>:8022`);息屏后 Termux 被系统杀掉 |
| `Permission denied`(密码) | 密码未成功设置或输入错误;本次已改用公钥认证 |
| `sshd -d` 连接一次后就退出 | 调试模式的正常行为,日常用普通 `sshd` |
| 息屏后 SSH 断开 | Termux 未加入 Doze 白名单,HONOR 省电策略会挂起 wakelock 并断网。需在系统设置中「忽略电池优化」、允许 Termux 后台活动、WLAN 休眠时保持连接;用 `dumpsys deviceidle whitelist \| grep termux` 验证 |

安全提示:sshd 仅用于局域网 / Tailscale,不要在路由器上把 8022 端口映射到公网。

---

## 6 电脑文件只读共享给手机(rclone + SSH 隧道)

需求:手机随时按需阅读电脑 `~/code` 下的文档,不把整个目录同步/拷贝到手机(不占手机存储),且共享通道本身只读;需要修改文档时走手机端 `agyhub` 网页工作台操控电脑上的 Antigravity(见 [antigravity/remote-control.md](antigravity/remote-control.md)),两条通道职责分离。

### 6.1 方案与取舍

- 电脑端:`rclone serve http --addr 127.0.0.1:8080 --read-only --dir-cache-time 1s "$HOME/code"`,由 `~/.local/bin/pc-share` 管理(tmux 会话 `pc-share`,日志 `/tmp/pc-share-8080.log`),已加入 `~/.local/bin/autostart-dev-apps.sh` 登录自启与 `~/.archer.bashrc` 的 `pc-share` 别名。
- 手机端:Termux `~/.bashrc` 定义 `_tunnel_bg` 函数与 `alias pcfiles="_tunnel_bg pcfiles 8080"`(与 `agyhub` 共用同一后台隧道机制,复用已有 `termux-cc-magic5` 密钥):

```bash
# 核心做法(实际实现以手机 ~/.bashrc 为准):
# 0) 先执行 termux-wake-lock（不启动 sshd，避免息屏后 Termux 被回收）;
# 1) 若 ~/.ssh/cm-pcfiles 控制套接字存在，先 ssh -S ... -O exit 关闭旧隧道并删除套接字;
# 2) 兜底清理仍占用 -L 8080:127.0.0.1:8080 的残留 ssh 进程;
# 3) ssh -fN -M -S ~/.ssh/cm-pcfiles -o ExitOnForwardFailure=yes -L 8080:127.0.0.1:8080 archer@<本机 tailnet IP>
#    (认证后转后台、立即返回提示符，不占用当前终端)
```

- **为什么只绑定 `127.0.0.1`**:Web 服务本身不直接暴露在局域网或 tailnet,只有经 SSH 公钥认证建立隧道后才能访问;`ufw` 不需要为 8080 开放任何入站规则。
- **为什么选 `rclone`**:系统源提供 `rclone 1.60.1`,支持目录浏览与 `Range` 分段请求(手机浏览器可拖进度条);`--read-only` 拒绝写入(实测 `PUT` 返回 `405 Method Not Allowed` 且不落盘);本机 Python 3.14 的 `http.server` 不支持 `Range`。`--dir-cache-time 1s` 让目录缓存快速反映新增/删除文件。
- **为何不选其他方案**:Syncthing/rsync 会把文件同步到手机占存储;Samba 需额外服务与 445 端口,跨 Tailscale 不易发现;SSHFS 在 Android 非 root 环境不可用。
- **修改文档的途径**:共享通道只读;在手机端 `agyhub` 浏览器里让 Antigravity 修改电脑上的文件,改的仍是电脑原文件,无需回传。当前 `agy-hub` 仅以 `--add-dir "$HOME/software/config-anti-gravity"` 启动,其他目录按对话已有工作区或目录切换处理;工作区外写入仍走现有的 `nonWorkspaceFileAccessPolicy=ASK` 确认(见 [antigravity/migration.md](antigravity/migration.md) §3.8.2)。

### 6.2 安装与配置

```bash
pkexec apt-get install -y rclone
```

| 项 | 落点 / 内容 |
|---|---|
| 电脑启动脚本 | `~/.local/bin/pc-share`(包装 `rclone serve http`;支持 `start\|status\|restart\|stop`,默认 `start`,幂等) |
| 开机自启 | `~/.local/bin/autostart-dev-apps.sh` 登录后调用 `pc-share` |
| 电脑别名 | `~/.archer.bashrc` 中 `alias pc-share='/home/archer/.local/bin/pc-share'` |
| 手机别名 | Termux `~/.bashrc` 定义 `_tunnel_bg` 函数与 `alias pcfiles="_tunnel_bg pcfiles 8080"`:先叠加 `termux-wake-lock`(不启动 `sshd`),再后台 `ssh -fN -M -S ~/.ssh/cm-pcfiles -L 8080:127.0.0.1:8080`;重复执行会先清理旧隧道再重建(改前备份 `~/.bashrc.bak.<时间戳>`);另含 `remote-ctrl`(薄壳 `agyhub && pcfiles`,一键建立两条隧道)、`pingpc`(打印电脑 tailnet IP 并 ping 3 次,连通绿色提示)、`kill-all`(彻底退出 Termux)、`sshd-on`/`sshd-off`(启停手机端 `sshd`)与分隔别名 `aa`/`ka`/`pa`/`pd`/`pr`/`sa`/`st`(值均为 `echo` 后接 30 个 `-`) |

### 6.3 日常使用

1. 电脑端正常情况下已随登录自启,无需操作;手动检查或重启:`pc-share status` / `pc-share restart`。
2. 手机端打开 Tailscale,在 Termux 输入 `rem` + Tab 补全为 `remote-ctrl` 回车即可一键同时建立两条隧道(`agyhub` 4400 + `pcfiles` 8080);也可按需分别执行 `pcfiles` 或 `agyhub`。命令立即返回、隧道在后台运行并自动叠加 `termux-wake-lock`(不启动 `sshd`),不占用终端;重复执行会先清理对应旧隧道再重建(两条隧道分属不同控制套接字,可同时运行)。
3. **审阅(8080)**:手机浏览器(实测 Firefox + Markdown Viewer 插件)打开 `http://127.0.0.1:8080`,按需阅读渲染后的 Markdown 文档,不占手机存储。
4. **修改(4400)**:另一个浏览器窗口/标签页打开 `http://127.0.0.1:4400`,在 `agy --hub` 工作台让 Antigravity 修改电脑文件;改完后刷新 `http://127.0.0.1:8080` 即可看到新内容(`--dir-cache-time 1s`)。分工:**4400 负责改,8080 负责审阅**。
5. 连通性检查:Termux 执行 `pingpc` 会打印电脑 tailnet IP 并 ping 3 次,连通时绿色提示 `Connection good! PC is reachable.`。

---

## 7 验证(做了什么、看到什么)

| 检查 | 结果 |
|---|---|
| 回环密钥登录 | ✅ `ssh archer@127.0.0.1` 成功 |
| 局域网密钥登录 | ✅ `ssh archer@192.168.31.205` 成功(走 ufw 的 LAN 规则) |
| **tailnet 登录** | ✅ `ssh archer@<本机 tailnet IP>` 成功(走 `tailscale0`) |
| 口令登录必须被拒 | ✅ `Permission denied (publickey).` |
| **只读端按键进不了 pane** | ✅ 往只读 client 的 pty 写 30 字节 `echo LEAK > …`,文件**未生成**;同一命令在可写 client 上**成功生成**(对照组) |
| 只读端能否自己 `Ctrl-b d` | ✅ **能** —— client 消失,`tmux ls` 会话仍在 |
| 解锁 / 锁回 | ✅ **`switch-client -c <tty> -r`** → 只读变可写;`refresh-client -f read-only,ignore-size -t <tty>` → 变回只读+ignore-size(重复执行幂等)。⚠️ 早期写成 `-t` 是**错的**,2026-10-15 已在两台客户端的场景下复验纠正,见 §4.3 |
| **端到端(模拟手机)** | ✅ 从 `<本机 tailnet IP>` 用 `ssh -tt` 只读 attach → 现场解锁 → 锁回,三态均正确(⚠️ **本机拨自己的 tailnet IP**,是模拟,不是真机) |
| **真机接入(Android,经 tailnet)** | ✅ `auth.log` 三次成功登录 —— 源 IP `<手机 tailnet IP>`(**手机自己的 tailnet IP**),时刻 15:23:40 / 15:23:53 / 19:19:32,均用手机那把 `BksiGU5a…`。⚠️ **"当时在外网"是你确认的,日志证明不了** —— 见下方注 |
| **真机接入(Android,经局域网)** | ✅ 同一台手机在家为 `192.168.31.14`(与上面**同一把密钥**,故可判定同一设备),`auth.log` 记到 10-15 01:28 / 03:31 / 03:37 / 03:39 / 03:42 / 19:24:15 成功登录,走的是直连 `192.168.31.205` |
| tmux 会话抗 SSH 断开 | ✅ 一条 SSH 里建的会话,该连接断开后,新开 SSH 仍能看到,内部 `bash` 进程活着 |
| Tailscale | ✅ `BackendState: Running`,`<本机 tailnet IP>`;手机 `cc-magic5` 已在同一 tailnet,**且已实测接入** |
| **电脑 → 手机(局域网)** | ✅ `ssh -p 8022 <手机用户名>@<手机局域网 IP>` 免密进入 Termux(手机日志 `Accepted publickey`);配置 `Host phone` 后 `ssh phone` 直接连接 |
| **电脑 → 手机(tailnet)** | ✅ 手机 `<手机 tailnet IP>:8022` 可达,电脑用 `~/.ssh/id_ed25519` 可登录手机 Termux(2026-12-28 实测,见 [antigravity/remote-control.md](antigravity/remote-control.md) §5.4) |
| **电脑只读共享(本机)** | ✅ `http://127.0.0.1:8080/` 返回 `200` 与目录列表;读取 `mgr_phone/0-termux-ssh-setup.md` 返回 `200`(`text/markdown`),`Range: bytes=0-19` 返回 `206 Partial Content`;`PUT /__test_write.txt` 返回 `405 Method Not Allowed` 且文件未创建 |
| **电脑只读共享(手机端隧道)** | ✅ 手机 Termux 执行 `pcfiles` 后当前终端立即返回(实测耗时约 0.3–0.4 秒),后台 `ssh -fN -M -S ~/.ssh/cm-pcfiles` 保持运行;在手机侧请求 `http://127.0.0.1:8080/` 与文档均返回 `200`,`PUT` 返回 `405`;连续执行两次 `pcfiles` 确认旧进程被清理、仅保留新 PID 且服务仍 `200`;`agyhub` 同样验证旧 PID 被替换、`http://127.0.0.1:4400/` 返回 `200`,两者可并行 |

> ⚠️ **源 IP 别读错了**(2026-10-15 澄清):**源 IP 反映的是"客户端拨了本机的哪个地址",不是"它在哪个物理网络"。**
> 手机连 `<本机 tailnet IP>` 时,无论脚下是 4G 还是家里 WiFi,sshd 看到的都是它的 **tailnet IP `<手机 tailnet IP>`**。
> 本机日志里就有反例:00:45 那几条的源 IP 是 `<本机 tailnet IP>` —— **本机拨自己的 tailnet IP,人就在家里**。
> **要判外网/内网、直连/中继**,看 `tailscale status` 里该 peer 的最后一列:
> `direct <对端IP:端口>` 或 `relay "hkg"` —— 对端是公网地址=在外网,是 `192.168.31.x`=在家。

> 只读端的测试是在**真实 pty** 上做的(用 `pty.fork()` 起真 client,再往 pty 写字节),
> 不是推理出来的 —— 对照组(可写 client 同样操作)确认了测试方法本身有效。

---

## 8 坑与已知事项

1. **Tailscale 依赖 FlClash 在跑。** tailscaled 会自动读 GNOME 的 manual 代理
   (`tshttpproxy: using proxy "http://127.0.0.1:7890"`)。
   FlClash 关了但 GNOME 代理仍指着 7890 时,控制面可能连不上 ——
   按 [记忆 `clash-proxy-setup`] 的老规矩:**先看面板上的「播放」按钮**。

2. **打洞失败会走圣弗朗西斯科(175ms)。** 香港节点实测更慢(238ms)。
   直连时延迟正常,中继时交互会有明显顿感。**手机真机接入已跑通,但走的是直连还是中继未回溯到**
   (重启清了统计)—— 判法见 §7 表下的注。

3. **挂 ufw 后 `wsdd` 会被挡**(UDP 3702,gvfs 的网络共享发现 → Nautilus 里浏览局域网 Windows 共享)。
   **已决定暂不处理** —— 真遇到"看不到共享"再排查。
   要恢复就加局域网范围的规则:
   `pkexec ufw allow from 192.168.31.0/24 to any port 3702 proto udp`。

4. **注销后保活:机制成立,但未做真实注销验证。**
   实测 tmux **server** 与 pane 都在
   `user.slice/user-1000.slice/user@1000.service/app.slice/*.scope` ——
   **不在** `session-2.scope` 里,所以 GNOME 注销回收会话时带不走它;配合 `Linger=yes` 应当存活。
   ⚠️ 但**没有真的注销一次去验**。要是哪天发现会话没了,记着这条不是"已经验过"。
   (机制依据:`systemctl show user@1000.service` 的 `ActiveEnterTimestamp` 是**开机时刻**,见 [99-TODO.md](99-TODO.md) §二。)

5. **`ufw status` 和 `systemctl is-active ufw` 会打架。** 见 §3.5 —— 判断防火墙真伪看前者。

6. **手机端已接入并实测**(`cc-magic5`,Android;tailnet 里是 `<手机 tailnet IP>`,在家局域网里是 `192.168.31.14`)。
   装法:Google Play **装不上**,去 **GitHub 侧载 APK** → 登录同一账号;密钥用**手机 SSH 客户端自己生成的**
   那把(见 §3.1),**不用从本机拷私钥**。
   > Windows 笔记本端**截至 2026-10-15 尚未接入**;真要走这条路:官网装 Tailscale 客户端 → 登录同一账号 →
   > 从本机拷 `~/.ssh/id_ed25519` 私钥过去(或**照手机的办法让客户端自己生成,再把公钥加进 `authorized_keys`**
   > —— 更省事,也不再依赖"两边共用一把"的老假设)→ `ssh archer@<本机 tailnet IP>`。

7. **`switch-client` 的 `-t` 选的是「会话」,不是「客户端」** —— 2026-10-15,这一字之差把现场锁死了。
   选客户端要用 **`-c`**。当时写成 `switch-client -r -t /dev/pts/N`:那个 `-t` 匹配不到任何会话,
   于是 `-r` 落到**「当前 client」**上 —— 也就是**敲命令的那台机器**,
   结果**两台 client 全变只读,物理机前的人自己也打不了字**。
   **急救**:只读端**能自己 `Ctrl-b d`** detach,再 attach 回来就是可写。
   **为什么当初没验出来**:场里**只有一个 client**,`-t` 的目标和"唯一的 client"重合,
   两种解释都成立、**根本没被区分开** —— 测试通过了,但**通过的原因是错的**。**多客户端在场才验得出来。**
   (别类推:`detach-client` 的 `-t` **确实是**客户端 —— 两条命令不一样。)

8. **本文档的源起草稿 `8-.md`(与 `Untitled.md` 内容相同)已删除**,编号按 [README.md](README.md) 的规矩定。

9. **手机端 `sshd` 与出站隧道（`agyhub`/`pcfiles`）的方向区分**:`pcfiles`、`agyhub`(以及合并别名 `remote-ctrl`)都是手机作 SSH **客户端**主动连接电脑（电脑作服务端），不依赖手机端 `sshd`，因此日常不需要 `sshd-on`；仅当需要电脑反向登录手机维护时才启动手机 `sshd`（§5）。为避免息屏后 Termux 被回收，手机 `_tunnel_bg` 已在每次建立隧道前自动叠加 `termux-wake-lock`（不启动 `sshd`）；如需手动释放唤醒锁，使用 `termux-wake-unlock`。两端 SSH 服务端(电脑 22 / 手机 8022)独立运行。

10. **只读共享服务与手机隧道**:本机 `rclone` 为 Ubuntu 源 `1.60.1+dfsg-4ubuntu3.2`;`pc-share` 用 `--dir-cache-time 1s` 让新增文档 1 秒内可见。手机 `pcfiles`/`agyhub` 均为 `ssh -fN -M -S` 后台隧道,执行后不占用终端;若手机 `http://127.0.0.1:8080` 打不开,先查电脑 `pc-share status`,再在手机 Termux 用 `ps -eo pid,args | grep ssh` 确认后台隧道仍在(必要时重跑一次 `pcfiles` 重建)。`pcfiles` 与 `agyhub` 使用独立控制套接字(`~/.ssh/cm-pcfiles`、`~/.ssh/cm-agyhub`),可同时运行。若未来 `rclone` 想保住配置升级,优先继续用系统源,不额外引入第三方源。

---

## 9 远程值守模式(定时唤醒)

> **状态:已实现并实测(2026-12-30)。** 源码与安装/验证脚本在 [automation/remote-mode/](automation/remote-mode/);
> 已在实机验证 RTC 唤醒、A/B 切换、守护进程挂起循环、SSH 会话保持(§9.8)。
> 完整白天+夜间真实周期与"SSH 会话超过 80 分钟"尚未实测,待日常使用观察。
> 实施中发现并已修正的关键点:`systemctl suspend` 会立即返回,真正的挂起/恢复必须等 `/sys/power/suspend_stats` 计数变化(§9.6)。

### 9.1 需求与边界

| # | 需求 | 结论/约定 |
|---|---|---|
| 1 | A 状态 = 现状不变 | ✅ 设计目标:无进程、无定时器、无残留闹钟 |
| 2 | B 状态白天每 30 分钟唤醒一次,醒 2 分钟 | 09:00–22:00,每 30 分钟;22:00 是白天最后一次 |
| 3 | B 状态夜间每 2 小时唤醒一次,醒 2 分钟 | 22:00 之后算夜间:00:00、02:00、04:00、06:00、08:00 |
| 4 | 远程 SSH 会话期间不睡 | 检测 tailscale + SSH 活跃连接;全部断开后宽限 2 分钟再挂起 |
| 5 | B 状态不跨重启保存 | 暂时不需要远程重启;相关事实见 §9.2 |
| 6 | B 状态下本地有人用电脑 | 不处理,用户自行切 A(B 下手动唤醒仍按 2 分钟窗口重新挂起) |

**非目标**(本设计不做):按需 WoL / 常开小设备、路由器改造、图形桌面远程、推送通知、远程重启、Tailscale 免登录自启。

**Anti-goals(出现即失败)**:A 状态下有任何定时唤醒/常驻进程;B 状态下活跃 SSH 会话被挂起;挂起后没有可用的下一次 RTC 闹钟。

### 9.2 环境前提与已确认事实

- 台式机(Ubuntu 26.04 GNOME Wayland),有线接 BE3600 Pro LAN;无磁盘加密;`ssh.socket` enabled(端口 22,OpenSSH);ufw 只放行 `tailscale0` 与局域网(§3.5)。
- `/sys/power/mem_sleep` 当前为 `s2idle [deep]` —— S3 可用且已选中(S3 挂起已在 [04-ubuntu-settings.md](04-ubuntu-settings.md) §1.2 实测)。
- **RTC 唤醒已实测**:直接写 `/sys/class/rtc/rtc0/wakealarm` 成功;systemd `WakeSystem=true` timer 能完成真实的 S3 挂起→唤醒(§9.8)。
- **挂起是异步的**:`systemctl suspend` 在 systemd 259 上**立即返回**,真正进入 S3 还有约 10–40 秒延迟(本机 GPU 设备挂起耗时)。守护进程必须等 `/sys/power/suspend_stats/success`(或 `fail`)变化后才算恢复,不能以 `systemctl suspend` 返回为恢复信号。
- GNOME 自动挂起:`sleep-inactive-ac-timeout = 4800`(80 分钟无本地输入 → suspend,见 [04-ubuntu-settings.md](04-ubuntu-settings.md) §1.1)。B 状态下远程连接超过 80 分钟时,必须压住 GNOME 这条自动挂起(设计见 §9.6)。
- Tailscale 依赖 FlClash / GNOME manual 代理(§8.1)。**正常挂起/唤醒不注销用户会话**,FlClash 与 `tailscaled` 都还在,恢复后自动重连(实测挂起恢复后 `BackendState=Running`、`Online=true`);**重启**不在本设计范围。
- **重启后 Tailscale 能否免登录自连(留档,2026-12-30 查证)**:
  - `tailscaled.service` enabled、`ssh.socket` enabled、无磁盘加密 → 系统层面会启动;
  - 但 `/etc/gdm3/custom.conf` 未配置 `AutomaticLogin`,重启停在 GDM 登录界面;FlClash 是 GNOME 会话自启(`~/.config/autostart/FlClash.desktop`),无人登录时不运行;
  - 加上 §8.1 的代理依赖,目前**不能保证**重启后无需登录 Tailscale 就自动连上,该路径也未实测。
  - 将来若要做远程重启:需先解决登录/Tailscale 自启(如配置自动登录或去掉 FlClash 代理依赖)并实测,再谈 B 跨重启保存。

### 9.3 方案取舍

**A. 单脚本循环 + `rtcwake -m mem`**(不选):组件少;但脚本崩溃后没人重新设定闹钟(机器可能永远不再醒),且绕过 systemd/logind 的挂起钩子与 inhibitor,难与 GNOME 配合。

**B. systemd timer(`WakeSystem=true`)+ 窗口守护进程 + 开关命令**(选):
- timer 的 `WakeSystem=true` 用 `CLOCK_REALTIME_ALARM` 事件源,内核 alarmtimer 把到期时间写入 RTC,挂起中也能定时唤醒;
- timer 触发一个 `Type=oneshot` 中转服务 `remote-wake.service`,它启动常驻守护进程后立即退出,这样 timer 每次触发后都能回到 waiting 重新设下一次 RTC 闹钟;同时守护进程崩了下次定时触发还能把它拉起(自愈);
- 挂起统一走 `systemctl suspend`,保留 logind/inhibitor 语义。

**会话检测方式**:用 `ss` 查本机 22 端口上的 ESTABLISHED TCP 连接(排除回环),不依赖 `loginctl` 的 `Remote` 字段 —— 方案只用 tailscale + OpenSSH,端口 22 有 established 连接就是有人在用。检测周期 2 秒。已打开的 SSH 连接(包括只是跑一条命令)都算活跃;关闭后进入 2 分钟宽限。

### 9.4 组件与文件

源码目录 [automation/remote-mode/](automation/remote-mode/):`remote-mode`、`remote-window.py`、`remote-window.service`、`remote-wake.service`、`remote-wake.timer`、`install.sh`、`verify.sh`、`test_remote_window.py`、`test_remote_mode.py`。

| 组件 | 路径 | 职责 |
|---|---|---|
| 开关命令 | `/usr/local/sbin/remote-mode` | `on` / `off` / `status`;提权按本仓库惯例用 `pkexec`(或 `sudo`) |
| 守护进程 | `/usr/local/lib/remote-mode/remote-window.py` | 2 分钟窗口、SSH 检测、保持/释放 GNOME inhibit、调用 `systemctl suspend` 并等 `suspend_stats`;Python 3 标准库,日志进 journald |
| systemd service | `/etc/systemd/system/remote-window.service` | 常驻窗口守护进程;`Restart=on-failure` |
| systemd service(触发中转) | `/etc/systemd/system/remote-wake.service` | `Type=oneshot`:执行 `systemctl start remote-window.service` 后立即退出,使 timer 能回到 waiting 并重新排期 |
| systemd timer | `/etc/systemd/system/remote-wake.timer` | `WakeSystem=true`、`AccuracySec=1s`、`Persistent=false`、`Unit=remote-wake.service` |

**安装**:`sudo bash automation/remote-mode/install.sh`(源码复制到上面路径 + `systemctl daemon-reload`)。
**验证**:`sudo bash automation/remote-mode/verify.sh`(会真实挂起/唤醒几次,日志写到 `tmp/remote-mode-verify.log`);单元测试在 `automation/remote-mode/` 下运行 `python3 -m unittest`。

**状态 A/B 的实现**:`remote-mode on` = `systemctl start remote-wake.timer remote-window.service`(**不 enable**);`remote-mode off` = 按 timer → `remote-wake.service` → `remote-window.service` 的顺序停 service、清 pending RTC 闹钟、释放 inhibitor。因为从不 enable,重启后这些 unit 都是 inactive = A,满足“不跨重启保存”。

### 9.5 时间表与 timer 配置

| 时段 | 唤醒时刻 | 醒多久 |
|---|---|---|
| 白天 09:00–22:00 | 09:00、09:30、…、21:30、**22:00**(白天最后一次) | 2 分钟 |
| 夜间 22:00 后–次日 09:00 前 | 00:00、02:00、04:00、06:00、08:00 | 2 分钟 |

`OnCalendar`(已用 `systemd-analyze calendar` 验证):

```ini
[Timer]
OnCalendar=*-*-* 09..21:00/30:00
OnCalendar=*-*-* 22,00,02,04,06,08:00:00
WakeSystem=true
AccuracySec=1s
Persistent=false
Unit=remote-wake.service
```

> 22:00 在第二条里,作为白天最后一次;之后夜间每 2 小时一次直到 08:00,09:00 接回白天。
> 时区跟系统本地时区(Asia/Shanghai);RTC 由 systemd 处理,不手写 `/sys/class/rtc/rtc0/wakealarm`。

### 9.6 守护进程状态机

```
进入 B(remote-mode on 或 timer 唤醒):
  window_start = 当前时间
  循环(每 2 秒):
    有活跃 SSH 连接?
      是 → 持有 GNOME suspend inhibitor;记录 last_session_seen = 当前时间
      否 → 释放 inhibitor
    距 window_start >= 120s
      且当前无活跃 SSH 连接
      且距 last_session_seen >= 120s(宽限):
        systemctl suspend        # 立即返回;轮询 /sys/power/suspend_stats 的 success/fail 计数
                                 # 直到计数变化(真实经历挂起→恢复,或失败)
        恢复后 → window_start = 当前时间, 进入下一轮
    systemctl suspend 失败 / 计数超时(默认 60s) → 记日志, 10 秒后重试
```

要点:
- **会话检测**:`ss -Htn state established '( sport = :22 )'`,过滤掉回环地址;来源不限 tailnet/LAN —— 任何活跃 SSH 都算有人用。
- **GNOME 80 分钟自动挂起**:`systemd-inhibit --what=idle` 在 GNOME 上不可靠(GNOME 的自动挂起由 `gnome-settings-daemon` 自己的空闲逻辑决定)。实现:检测到活跃 SSH 会话时,以 `archer` 身份启动 `gnome-session-inhibit --inhibit suspend --inhibit-only` 并持有;会话结束后释放;等宽限期过后再自己 `systemctl suspend`(避免 inhibitor 反过来拦住我们自己的挂起)。实测 08:26:33 持有、08:26:44 SSH 断开、08:26:45 释放、08:26:49 挂起(测试宽限 5s)。
- **自愈**:timer 触发 `remote-wake.service`(oneshot),它执行 `systemctl start remote-window.service` 后立即退出;守护进程崩了会被重新拉起(service 已在运行时 start 是 no-op,不会开第二个实例),且 timer 因触发目标已 inactive 会重新排期,不会出现“永远不醒”。**注意 timer 不能直接 `Unit=remote-window.service`**:systemd timer 触发后要等目标单元变 inactive 才重新排期,RTC 闹钟在进入 running 时已被取消,触发已 active 的常驻服务会让 timer 永久卡在 running(2026-12-31 实测过一次,睡 33 小时)。
- **B 下手动唤醒**:守护进程等 `suspend_stats` 确认恢复后开启新窗口,仍按 2 分钟/会话逻辑再挂起(本地使用请自行切 A)。
- **off 时**:必须按 **timer → `remote-wake.service` → `remote-window.service`** 的顺序停(实测过一次反序导致:挂起期间漏触发的 timer 在 service 停止后立刻把它重新拉起来,新守护进程没有 timer 又在 2 分钟后挂起了一次),随后做二次确认、释放 inhibitor、清 pending RTC 闹钟(否则切 A 后还会多醒一次)。

### 9.7 开关命令

| 命令 | 行为 |
|---|---|
| `sudo remote-mode on` | 启动 timer + service,立刻进入 B(2 分钟窗口);幂等 |
| `sudo remote-mode off` | 按 timer → `remote-wake.service` → `remote-window.service` 顺序停 unit,释放 inhibitor,清 RTC 闹钟;机器保持醒着,恢复 A 的正常行为(包括 GNOME 80 分钟自动挂起);幂等 |
| `remote-mode status` | 显示:是否 B、下一次唤醒时间(`systemctl show remote-wake.timer -p NextElapseUSecRealtime`)、当前 RTC 闹钟、活跃 SSH 连接数 |

### 9.8 验证(2026-12-30 已实测;2027-01-02 修复后重新实测通过)

验证脚本 `automation/remote-mode/verify.sh`(root 运行);单元测试 `python3 -m unittest`(2027-01-02 起 20 个,含 timer 拓扑与 `remote-mode off` 顺序)。2026-12-30 实测结果:

| 检查 | 结果 |
|---|---|
| 硬件前提 | `/sys/power/mem_sleep` = `s2idle [deep]`;直接写 `/sys/class/rtc/rtc0/wakealarm` 成功(清 0 与设置目标时间均 rc=0)。注:util-linux 2.41.3 的 `rtcwake -m mem -s 20` 报“写出错”,**未采用该路径**;生产路径是 systemd `WakeSystem=true` timer |
| A/B 切换 | `remote-mode on` → timer/service active,`NextElapseUSecRealtime=Wed 2026-12-30 09:00:00 CST`;`off` → 两者 inactive、RTC 闹钟清空、状态回到 A |
| 定时唤醒循环 | 临时 15s 窗口 + 60s `WakeSystem` timer:08:25:37 发起挂起,08:26:25 被 timer 唤醒,`suspend_stats.success 8 → 9`,守护进程日志“已恢复,开始新的 15.0 秒窗口” |
| SSH 会话保持 | 本机经 LAN 地址 `192.168.31.205:22` 建一条 12s SSH 连接(08:26:33–08:26:44):守护进程 08:26:33 持有 GNOME suspend inhibitor,08:26:45 释放,08:26:49 挂起(测试宽限 5s),08:27:45 被 timer 唤醒,`success 9 → 10` |
| 清理后状态 | 模式 A、unit inactive、RTC 闹钟无、`gnome-session-inhibit --list` 无残留 |
| 完整周期/长会话 | **尚未实测**:未跑真实一天(09:00–22:00 每 30 分钟 / 夜间每 2 小时)完整循环;未实测 SSH 会话超过 80 分钟时 GNOME 自动挂起是否被 inhibitor 拦住,待日常使用验证 |
| 生产拓扑连续两轮唤醒(2027-01-02 修复后新增) | 03:14:22–03:16:06:`timer -> oneshot 中转 -> 已 active 常驻守护进程`,timer 每 10 秒触发一次,中转服务每次 `Deactivated/Finished` 后 timer 继续排期;守护进程经历挂起→恢复→挂起→恢复,`suspend_stats.success 24 → 26`,结束时 `SubState=waiting`、`NextElapse=03:16:10`;`verify.sh` 第 5 节 PASS |

> 2027-01-02 修复与复测:2026-12-31 实测发现 timer 直接触发常驻 `remote-window.service` 时,首次触发后 timer 卡在 running(`NextElapse=infinity`)不再排期,导致 17:01 挂起后睡了 33 小时。已改为 `remote-wake.timer` 触发 oneshot `remote-wake.service`;`verify.sh` 新增第 5 节「生产拓扑连续两轮定时唤醒」用例。2027-01-02 03:11 重新 `install.sh`、03:11–03:16 运行 `verify.sh`,5 节全部 PASS(完整日志见 `tmp/remote-mode-verify.log`)。

> 实测踩到的测试坑(脚本已处理):① 挂起恢复后 NetworkManager 要几秒才拉起网卡,验证脚本发 SSH 前需等网络;② `systemd-run --on-active` 的临时 timer 默认 `AccuracySec=1min`,会漂移,测试时显式设 `AccuracySec=1s`(生产 timer 本来就带 `AccuracySec=1s`);③ 读 `suspend_stats` 要等内核写完(停掉守护进程后再等 1s)。

### 9.9 实现决定与已知事项

- 守护进程用 Python 3 标准库;`remote-mode` 为 Python CLI;测试用标准库 `unittest`。
- timer 必须触发一次性单元:systemd timer 在触发目标后进入 `running` 并取消 RTC 闹钟,只有目标单元变为 inactive 才重新排期;因此用 `Type=oneshot` 的 `remote-wake.service` 作中转,不能把 `Unit=` 直接指向常驻的 `remote-window.service`(2026-12-31 事故,详见 `tmp/auto-wake-fail/analysis.md`)。
- 守护进程等待 `suspend_stats` 确认恢复(§9.6),`REMOTE_MODE_WINDOW_SECONDS`/`GRACE_SECONDS`/`POLL_SECONDS`/`SUSPEND_RETRY_SECONDS`/`SUSPEND_WAIT_SECONDS` 环境变量仅用于验证脚本缩短周期,生产服务不设。
- `gnome-session-inhibit` 按会话持有/释放;超过 80 分钟的长会话尚未专门实测。
- 远程重启/Tailscale 免登录自启(§9.2)是后续独立需求,不在本次实现范围。

---

## 10 日常工作流

> **电脑端 tmux 命令只有 §4.3 那 5 条。这里只讲"什么时候用哪条"。**
> 地址:在家走局域网(电脑 `192.168.31.205`,手机 `<手机局域网 IP>` / 本次 `192.168.31.16`),外出走 tailnet(电脑 `<本机 tailnet IP>`,手机 `<手机 tailnet IP>`)。

| 场景 | 敲什么 |
|---|---|
| **家里,开工** | 物理机终端里 `tmux new -A -s work` —— 建好并直接进去,现场就看这块屏 |
| **外出,只围观** | `ssh archer@<本机 tailnet IP>` → `tmux attach -f read-only,ignore-size -t work` |
| **外出,要接管** | 同上,但用 `tmux attach -f ignore-size -t work`(可写) |
| **走开** | `Ctrl-b d` / 关窗口 / 断 SSH —— **不用命令**,会话都还在 |
| **不干了** | 物理机前 `tmux kill-session -t work`(⚠️ 会把里面跑的进程一起杀掉) |

**接不上时先看一眼**:`tmux ls` —— 分清是"名字打错了"还是"会话真没了"。

**电脑 → 手机取文件/维护**:在家 `ssh phone`(局域网 `192.168.31.16:8022`);外出或手机开启 Tailscale 时 `ssh -p 8022 <手机用户名>@<手机 tailnet IP>`(或另配 `Host phone-ts` 别名)。进入 Termux 后可直接 `rsync`/`tar`/文件操作,配置见 §5。

**手机按需访问电脑**:Termux 输入 `rem` + Tab 补全 `remote-ctrl` 一键建立两条隧道;**4400 负责改,8080 负责审阅**——4400(`agy --hub` 工作台)用于让 Antigravity 改文档;8080 用浏览器(实测 Firefox + Markdown Viewer)只读渲染审阅,不占手机存储。也可按需单独执行 `pcfiles` 或 `agyhub`,配置见 §6。

**远程值守(B 状态)**:离家前/需要它定时在线时 `sudo remote-mode on`(需 root 的 `on/off` 一律用 `sudo`;`pkexec` 在 polkit 认证可用时等价,但本机实测认证代理不可靠,不要用),回到日常 `sudo remote-mode off`;随时 `remote-mode status` 看是否 B、下次唤醒、RTC 闹钟、活跃 SSH 数。B 下远程连法不变(`ssh archer@<本机 tailnet IP>`),检测到活跃 SSH 连接期间不会挂起;本机 `.bashrc` 里的 `never-sleep`/`normal-sleep` 与它互不影响(详见 §9)。

### 10.1 RustDesk 桌面远程(备用)

- **安装**:下载官方 GitHub Release `rustdesk-1.5.5-x86_64.deb`,执行 `sudo apt-get install -y ./rustdesk-1.5.5-x86_64.deb`(自动补 `libxdo3`,装后 `rustdesk.service` enabled/active)。
- **配置**:RustDesk 设置 → 安全,勾选「允许 IP 直接访问」(TCP 21118),Wayland 下开启 DRM 捕获(否则连接会回退 X11 黑屏),IP 白名单只填手机 Tailscale IP(如 `<手机 tailnet IP>`);`ufw` 已只放行 `tailscale0`,无需额外开放局域网。
- **使用**:手机开 Tailscale 后,在 RustDesk 输入电脑 `<本机 tailnet IP>` + 固定密码即可;出门前确保 `never-sleep` 或 `remote-mode on`。

---

## 11 回滚

```bash
# 1. 防火墙:回到"装了但没开"的原状
pkexec ufw --force disable

# 2. sshd 加固:删掉 drop-in,恢复 Ubuntu 默认(口令登录会重新可用)
pkexec rm /etc/ssh/sshd_config.d/99-remote.conf
pkexec systemctl restart ssh.socket

# 3. 注销保活
pkexec loginctl disable-linger archer

# 4. Tailscale
pkexec tailscale down
pkexec apt-get remove --purge tailscale tailscale-archive-keyring
pkexec rm /etc/apt/sources.list.d/tailscale.list \
          /usr/share/keyrings/tailscale-archive-keyring.gpg

# 5. 彻底不要 SSH / tmux(注意:sshd 卸掉后远程就再也进不来了)
pkexec apt-get remove --purge openssh-server          # 保留 openssh-client
pkexec apt-get remove --purge tmux                    # ~/.tmux.conf 留着无害

# 6. 密钥
rm ~/.ssh/id_ed25519 ~/.ssh/id_ed25519.pub
# ~/.ssh/authorized_keys 里对应那一行也要删
```

**手机端(§5)回滚**:

- 仅撤加固:在手机本地 Termux 删除 `$PREFIX/etc/ssh/sshd_config.d/99-hardening.conf`,执行 `pkill sshd; sshd`(或 `sshd-on`)。
- 彻底停用:`kill-all` 一键保存历史、释放唤醒锁、`sync` 并结束当前 UID 下全部 Termux 进程;或直接卸载 Termux 应用。

**只读共享(§6)回滚**:

- 停止服务:`pc-share stop`;并从 `~/.local/bin/autostart-dev-apps.sh`、`~/.archer.bashrc` 移除 `pc-share` 相关行(若不用可删除 `~/.local/bin/pc-share`)。
- 手机端删除 Termux `~/.bashrc` 中的 `pcfiles` 别名。
- 不再需要 `rclone`: `pkexec apt-get remove --purge rclone`。

**远程值守(§9)回滚**:

```bash
sudo remote-mode off 2>/dev/null || true
sudo systemctl stop remote-window.service remote-wake.service remote-wake.timer
sudo rm -f /etc/systemd/system/remote-window.service /etc/systemd/system/remote-wake.service \
           /etc/systemd/system/remote-wake.timer \
           /usr/local/sbin/remote-mode /usr/local/lib/remote-mode/remote-window.py
sudo rmdir /usr/local/lib/remote-mode 2>/dev/null || true
sudo systemctl daemon-reload
```

- 源码目录 `automation/remote-mode/` 留着无害;如彻底不要再删除。
- 回滚后 A 状态的行为完全恢复原样(原本就没有 enable 任何 unit)。
