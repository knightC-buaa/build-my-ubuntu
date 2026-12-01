# 远程接入:Tailscale + tmux 只读围观

> **状态:已配置,关键路径全部实测(2026-10-15);真机(Android)已实际接入 —— 经 tailnet 与经局域网两条路都通。**
> 本文是**执行记录** —— 为什么这么选、怎么装的、
> 只读机制到底怎么用,以及**对起草稿三处错误的更正**。
> **装了哪些包、版本号、来源**归 [02-install-software.md](02-install-software.md) §四(SSOT);
> **配置现状以 `~/.tmux.conf`、`/etc/ssh/sshd_config.d/99-remote.conf`、`ufw status` 的实际值为准。**

---

## 一、需求与结论

场景:家里 Linux 挂着**物理显示器、现场有人**。本地用 tmux 干活,屏幕实时可见;
外出用**手机 / 笔记本经 Tailscale + SSH 接入同一个 tmux**,**默认只读**围观,必要时切读写。

| # | 需求 | 结论 |
|---|---|---|
| 1 | 外出能看家里这块屏 | ✅ Tailscale 虚拟网 + OpenSSH + tmux 多路 attach |
| 2 | 默认只读,现场可解锁 | ✅ 机制见 §四 —— **原草稿的三条命令是错的** |
| 3 | 语音 | 走微信 / 会议,**不绑 Linux**(不在本文范围) |
| 4 | 不用 VNC / `ssh -X` | ✅ 见 §二.2 |
| 5 | 公网 IPv6 备份通道 | ❌ **主动放弃** —— 理由见 §二.3 |

---

## 二、选型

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
| 而 ② 与「防火墙只放 `tailscale0`」**直接打架** | 见 §三.5 |

**取舍**:既然 IPv6 备线要付出的代价是"22 端口全球裸开",而收益只是"Tailscale 挂了时的备用路" ——
不值。**这条路留着不关死**,哪天真需要,照着本节的三个条件补即可。

### 2.4 Tailscale 的已知代价(接受)

- **依赖 FlClash**:`tailscale netcheck` 首行实测 `tshttpproxy: using proxy "http://127.0.0.1:7890"` ——
  tailscaled **自动读取 GNOME 的 manual 代理设置**并走它。GNOME 代理当前是 `manual` / `127.0.0.1:7890`。
  → **FlClash 没跑(或核心没点「播放」)时,Tailscale 控制面可能连不上。**
- **中继延迟高**:打洞失败会退到 DERP。实测最近节点是**圣弗朗西斯科 175.5ms**,香港反而 237.9ms。
- 打洞条件尚可:`UDP: true`、`MappingVariesByDestIP: false`(端点无关映射,利好直连)。
  **真机接入已跑通**(见 §五),但**那次走的是直连还是 DERP 中继仍未知** —— 事后回溯不到(重启清了
  WireGuard 统计);下次手机在线时看 `tailscale status` 该 peer 的最后一列即知。

---

## 三、安装过程(可复现)

> 提权走 `pkexec`(本机 `sudo` 是 sudo-rs,见 [02-install-software.md](02-install-software.md) §五)。

### 3.1 密钥

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N '' -C "archer@$(hostname)"
cat ~/.ssh/id_ed25519.pub >> ~/.ssh/authorized_keys
chmod 700 ~/.ssh; chmod 600 ~/.ssh/authorized_keys ~/.ssh/id_ed25519
```

**不设口令**,理由:有口令则手机端每次连接都要敲。
代价是密钥文件本身成了单点 —— 靠"仅密钥 + `AllowUsers` + ufw 只放 `tailscale0`"来兜(见 §二.3 的取舍)。

**`~/.ssh/authorized_keys` 实际是两把**(2026-10-15 实测):

| 指纹 | 来历 | 谁在用 |
|---|---|---|
| `SHA256:Qy95pxgdwaKxG6ufsamrn+nl4CKulWy5MbdcKzQgbSQ` | 上面 `ssh-keygen` 生成的本机密钥(`~/.ssh/id_ed25519`) | 本机自连、局域网与 `tailscale0` 自测 |
| `SHA256:BksiGU5a1PB3+PtbL9Ynu/uCFOJ6IA0bfa1qUM6irRY` | **手机 SSH 客户端自己生成的**(文件里无 comment,10-15 追加) | **手机**(内网、tailnet 两条路都用它) |

> ⚠️ **原计划的"同一把密钥装进 Android 和 Windows 两边"没有成立** —— 手机端用的是它自己那把公钥,
> **不用从本机拷私钥过去**。Windows 笔记本尚未接入(见 §六.6),那条老装法**别照抄**。

### 3.2 装包

```bash
pkexec apt-get install -y openssh-server tmux
```

> Ubuntu 26.04 走的是 **`ssh.socket` 按需激活**(不是常驻 `ssh.service`)。
> 改完配置要 `systemctl restart ssh.socket`,单看 `systemctl is-active ssh.service` 会以为是 inactive。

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

服务端兜底,防止手机窄屏把物理机上的布局挤变形(客户端侧另用 `ignore-size`,见 §四)。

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

## 四、tmux 只读机制(**原草稿三处错误更正**)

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

## 五、验证(做了什么、看到什么)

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

> ⚠️ **源 IP 别读错了**(2026-10-15 澄清):**源 IP 反映的是"客户端拨了本机的哪个地址",不是"它在哪个物理网络"。**
> 手机连 `<本机 tailnet IP>` 时,无论脚下是 4G 还是家里 WiFi,sshd 看到的都是它的 **tailnet IP `<手机 tailnet IP>`**。
> 本机日志里就有反例:00:45 那几条的源 IP 是 `<本机 tailnet IP>` —— **本机拨自己的 tailnet IP,人就在家里**。
> **要判外网/内网、直连/中继**,看 `tailscale status` 里该 peer 的最后一列:
> `direct <对端IP:端口>` 或 `relay "hkg"` —— 对端是公网地址=在外网,是 `192.168.31.x`=在家。

> 只读端的测试是在**真实 pty** 上做的(用 `pty.fork()` 起真 client,再往 pty 写字节),
> 不是推理出来的 —— 对照组(可写 client 同样操作)确认了测试方法本身有效。

---

## 六、坑与已知事项

1. **Tailscale 依赖 FlClash 在跑。** tailscaled 会自动读 GNOME 的 manual 代理
   (`tshttpproxy: using proxy "http://127.0.0.1:7890"`)。
   FlClash 关了但 GNOME 代理仍指着 7890 时,控制面可能连不上 ——
   按 [记忆 `clash-proxy-setup`] 的老规矩:**先看面板上的「播放」按钮**。

2. **打洞失败会走圣弗朗西斯科(175ms)。** 香港节点实测更慢(238ms)。
   直连时延迟正常,中继时交互会有明显顿感。**手机真机接入已跑通,但走的是直连还是中继未回溯到**
   (重启清了统计)—— 判法见 §五表下的注。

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

5. **`ufw status` 和 `systemctl is-active ufw` 会打架。** 见 §三.5 —— 判断防火墙真伪看前者。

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

---

## 七、日常工作流

> **命令只有 §4.3 那 5 条。这里只讲"什么时候用哪条"。**
> 地址:在家走局域网 `192.168.31.205`,外出走 tailnet `<本机 tailnet IP>`。

| 场景 | 敲什么 |
|---|---|
| **家里,开工** | 物理机终端里 `tmux new -A -s work` —— 建好并直接进去,现场就看这块屏 |
| **外出,只围观** | `ssh archer@<本机 tailnet IP>` → `tmux attach -f read-only,ignore-size -t work` |
| **外出,要接管** | 同上,但用 `tmux attach -f ignore-size -t work`(可写) |
| **走开** | `Ctrl-b d` / 关窗口 / 断 SSH —— **不用命令**,会话都还在 |
| **不干了** | 物理机前 `tmux kill-session -t work`(⚠️ 会把里面跑的进程一起杀掉) |

**接不上时先看一眼**:`tmux ls` —— 分清是"名字打错了"还是"会话真没了"。

---

## 八、回滚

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
