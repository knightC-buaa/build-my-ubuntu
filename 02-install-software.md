# 软件清单(SSOT)

> **本文件是「这台 Ubuntu 装什么软件」的唯一权威来源。**
> 装完一项就把状态改成 `✅` 并记下实际版本;渠道有变动也改这里,别在别处另记一份。

---

## 一、原始需求(用户原话,留档)

> 需求原貌。**实际采用的完整清单见 §四**,下面的注记只说明原话后来是否被覆盖。

1. 安装 chrome,并且试图去 windows 挂载的那些盘那边 找到 windows 下的 chrome 书签,插件,同步过来
   → ✅ **已完成** → [01-chrome-settings.md](01-chrome-settings.md)
2. 其余的先放着 主要有这么几个: vscode,代理软件,markdown阅读/编辑器
   → ✅ **已扩展成 §四 的完整清单**(VS Code ✓、Markdown 用 MarkText ✓;"代理软件"即已装的 FlClash)
3. (追加)输入法增强:fcitx5-rime + 雾凇拼音;**微信**
   → 微信 ✅ 已装;**输入法 ✅ 已配**(当前实现见 [11-voice-input.md](11-voice-input.md))

## 二、取向(已与你确认)

| 维度 | 决定 |
|---|---|
| 定位 | **开发 + 轻度办公** |
| 开发方向 | **C/C++/Go/Rust 系统层** + **Python/AI 训练推理** |
| 办公套件 | **WPS Office** |
| Markdown | **VS Code(必装,读代码/开 shell 都从这出发)** + **MarkText** |
| 安装渠道 | **优先 apt + 官方 deb**;实在没有才退而求其次(flatpak / AppImage / 源码编译) |
| 桌面 | GNOME + **Wayland**(老软件的托盘图标、全局快捷键在 Wayland 下行为不同,装完要实测) |

## 三、机器基线(**装任何软件之前**的快照)

> 这是 2026-10-12 开工时测的。**现状看 §四** —— 下面的「缺失」栏现在大多已补齐。

| 项 | 开工时状态 |
|---|---|
| 系统 | Ubuntu **26.04.1 LTS**(`resolute`) |
| CPU / 内存 | i5-12490F 6C12T / **30 GB** |
| 显卡 | **RTX 3060 Ti 8G,驱动 595.99.02 已装** → CUDA 直接就绪 |
| 磁盘 | `/` 201G(剩 172G) + `/home` 94G(剩 87G,**独立分区,偏小**) |
| 输入法 | `fcitx5` 包已装**但从未运行**;实际生效的框架是 **ibus**(当时误判,详见 §四) |
| 已有 | node 22.22 / npm 9.2 / git / gcc / make / python3 / jq / rg / wget / Chrome / Firefox / FlClash |
| **当时缺** | **`curl`**(装软件的地基)、flatpak、docker、全部办公软件 |
| apt 源 | `cn.archive.ubuntu.com`(国内源,无重复源)+ Chrome 官方源;当时 71 包待升级 |

> ⚠️ 两个坑先记下:
> 1. Ubuntu 把 `fd` 装成 **`fdfind`**、`bat` 装成 **`batcat`**(包名与命令名不一致,别以为没装上)。
> 2. `/home` 只有 94G。**Docker 镜像目录和 AI 模型权重建议指到 `/` 上**(`/var/lib/docker` 默认就在 `/`,但 `~/.cache/huggingface` 在 `/home`,需要单独挪或软链)。

---

## 四、清单

状态标记:`✅ 已装` · `待装` · `○ 可选`(你说不要就划掉)

### 进度(2026-10-12)

| 批次 | 状态 |
|---|---|
| **0 地基** | ✅ **完成**(36 个包) |
| **1 开发** | ✅ **完成** —— VS Code / Go / Python / uv / Rust |
| **2 办公** | ✅ **完成** —— WPS 12.1.2.28080 / MarkText 0.23.0（2026-11-13）/ 微信 4.1.13.23 / PDF · 截图 · 剪贴板 · 播放器 |
| **2 输入法** | ✅ **完成**(2026-10-13)—— ibus-rime + 雾凇拼音;**2026-10-27 已切到 fcitx5-rime**,见 §四「语音输入」 |
| **输入法(当前)** | ✅ **完成**(2026-12-03)—— 默认改为**微信拼音**(vtype-linux),fcitx5-rime 保留备用,见 §四「微信拼音」 |
| **语音输入** | ✅ **完成**(2026-10-27)—— fcitx5-rime + fcitx5-vinput,见 §四「语音输入」 |
| **远程接入** | ✅ **完成**(2026-10-15)—— Tailscale 1.104.1 + OpenSSH + tmux,见 §四 |
| **3 暂缓** | 按你要求搁置(DBeaver / Bruno / KVM) |
| **语音助手** | **已移除**(2026-11-16)—— 原 Newelle 1.6.0 + Ollama 0.40.6 + Qwen3.5 4B 连同依赖已清理;原记录 `10-newelle.md` 已删除(git 历史可查),卸载清单见该文 §九 |
| **AI 框架** | 待装 —— 环境已备好,PyTorch 见 §七 |

**已装清单(实测版本):**

```
curl 8.18.0   cmake 4.2.3   clang/clangd/clang-tidy 21.1.8   ninja 1.13.2
ccache 4.12.3   bear 3.1.6   gdb 17.1   valgrind 3.26.0   cppcheck 2.19.0
strace 6.19   ltrace 0.7.91   perf 7.0.14
fdfind 10.3.0   batcat 0.25.0   fzf 0.67.0   eza 0.23.4   btop 1.4.6
tree 2.3.1   ncdu 1.22   duf 0.9.1   7zip 26.00   unrar 7.2.4
git-lfs 3.7.1   gh 2.46.0   timeshift 25.12.4
gnome-tweaks 49.0   gnome-shell-extension-manager 0.6.5
docker 29.1.3   docker-compose-v2 2.40.3
code 1.141.0   go 1.26.0   python3 3.14.4   pip 25.1.1   httpie 3.2.4
uv 0.13.0   rustc / cargo 1.99.0   rustup 1.29.1
marktext 0.23.0   wechat 4.1.13.23   wps-office 12.1.2.28080
okular 25.12.3   pdfarranger 1.13.0   xournalpp 1.3.3   flameshot 13.3.0
copyq 13.0.0   vlc 3.0.23   mpv 0.41.0   fcitx5 5.1.19(在用)   fcitx5-vinput 2.4.2(在用)   fcitx5-rime 5.1.13(在用)
p-monitor 1.0.0(性能监控;上游无 release,自己编的 deb —— 见 §四「性能监控(p-monitor)」)
tailscale 1.104.1   openssh-server 1:10.2p1-2ubuntu3.7   tmux 3.6a-2ubuntu0.1(远程接入 —— 见 §四)
sarasa-mono-sc 1.0.43(用户级字体,中英 2:1 —— 见 §四「字体」)
wetype-ime (vtype-linux c1cb167,微信拼音引擎;用户级安装 —— 见 §四「微信拼音」)
```

**踩到的坑:**

- `fd` / `bat` 在 Ubuntu 里叫 **`fdfind` / `batcat`**。已在 `~/.local/bin/` 建同名软链(`fd` / `bat`),新开终端即可用(`~/.profile` 本就把 `~/.local/bin` 加进 PATH)。
- **`p7zip-full` 在 26.04 已被移除**(候选版本为空),改用 **`7zip`**。
- docker 服务已 `enabled` + `active`;`archer` 已加入 docker 组,**已生效**(2026-10-13 重启后 `docker ps` 实测通过,无需 sudo)。
- VS Code 走官方源 `packages.microsoft.com`(**直连可用,无需代理**)。**升级已交给 `unattended-upgrades` 每日自动执行**(2026-10-17 起,不必再手动 `apt upgrade`)—— 见 §四「VS Code 自动更新」。
- **Rust 官方源极慢**(`static.rust-lang.org` 是 Fastly,3.5 分钟连 `rustup-init` 都没下完)。改用 **USTC 镜像** `RUSTUP_DIST_SERVER=https://mirrors.ustc.edu.cn/rust-static` 才装上。
- 同时写了 **`~/.cargo/config.toml`** 指向 **rsproxy.cn** sparse 索引(已实测能拉包),否则国内 `cargo build` 会卡死。回滚:删掉该文件。
- **腾讯系 `dldir1v6.qq.com` 直连不通**(微信/QQ 的下载域),必须挂代理。
- **`thunderbird` 在 26.04 的 apt 包是 snap 壳**(`2:1snap1-0ubuntu5`),装了会拉起 snap,与你"优先 apt/deb"的取向不符 → 暂缓。
- **WPS 的 `libcups2` / `libglib2.0-0` 不是真缺失,是 t64 改名**(Ubuntu 24.04 起:`libglib2.0-0` → `libglib2.0-0t64`,`libcups2` → `libcups2t64`)。这两个包**声明了 `Provides` 旧名字**,所以 apt 能自动满足 —— 直接 `apt-get install -y ./wps.deb` 就装上了,**不需要改包、也不需要 `--force-depends`**。
  WPS sha256:`2fa999f60a71e21093ab49ef6d7f61d7668c844bfebf30907d2c290e460f9be0`
- **WPS 的直链只对浏览器放行**(整站按客户端指纹拦 wget/curl),所以这个 deb **重下不易** —— 建议留着当备份。
- **WPS 首启会报「系统缺失字体」** —— 它要 6 个专有字体(Symbol / Wingdings / Webdings / MT Extra / Wingdings 2 / Wingdings 3),Linux 上一个都没有。
  已从**你自己的 Windows C 盘**(只读挂载,未改动)拷出找得到的 **4 个**到 `~/.local/share/fonts/wps-compat/`,`fc-cache` 已验证识别。
  **Wingdings 2 / 3 你 Windows 上也没有**,真遇到再说。
  - 回滚:`rm -rf ~/.local/share/fonts/wps-compat && fc-cache -f`
  - 注:这几个是微软字体,仅供本机自用,别外传。

### 性能监控(p-monitor)—— 源码编译(2026-10-13)

你最初点名 **CoreX HW Monitor**。查证后它**只有 Flatpak 一条渠道**(`io.github.edewin.corex`,已核实 flatpakref 与 Flathub 签名),而本机没装 flatpak —— 为它铺 flatpak + Flathub 源 + Qt6 runtime 要 **1.5–2 GB**。你据此改点名 **p-monitor**,体量小得多,代价是**得自己编**。

| | CoreX HW Monitor(弃) | **p-monitor(采用)** |
|---|---|---|
| 渠道 | 仅 Flatpak(Flathub) | GitHub 源码,自己编出 `.deb` |
| 体积 | 约 1.5–2 GB(含 Qt6 runtime) | 源码 46 MB;运行期零新增依赖 |
| 形态 | 悬浮窗 + HWiNFO 式传感器树 + 历史曲线 | **纯托盘文字**:`HDD / RAM / CPU / GPU` 四行 |
| GPU 数据源 | 支持 AMD/NVIDIA | `nvidia-smi`(本机 RTX 3060 Ti 实测可用) |

**结果**:`p-monitor 1.0.0` → `/usr/bin/p-monitor`。托盘显示磁盘、内存、CPU(含温度)、GPU(含温度),5 秒刷新,开机自启(`systemctl --user`,已 `enabled`)。

**上游有 6 处缺陷,逐个绕开:**

| # | 缺陷 | 现象 | 处理 |
|---|---|---|---|
| 1 | README 的「From GitHub Releases (Recommended)」是**空头支票** | 仓库 **0 个 release**,`/releases/latest` 直接跳 `/releases`,页面写 "There aren't any releases here" | 改走**源码编译** |
| 2 | 仓库**根本没提交 `go.sum`** | `go build` 报 `missing go.sum entry` ×7 | `go mod tidy` 生成 |
| 3 | `debian/…/assets/` 是**空目录** | Git 存不了空目录 → `cp: 目标…没有那个文件或目录` | `mkdir -p` 补上 |
| 4 | unit 缺 `WorkingDirectory=`,而代码用**相对路径**读图标(`filepath.Join("assets", …)`) | 图标全量加载失败,**连托盘图标都出不来**(`open /home/archer/assets/icon.png`) | unit 里加 `WorkingDirectory=/usr/share/p-monitor` |
| 5 | unit 的 `XDG_RUNTIME_DIR=/run/user/%i` **写错** | `%i` 在非实例化用户 unit 里展开为空 → 覆盖成 `/run/user/` | 删掉该行,交由用户管理器给正确值 |
| 6 | `postinst`/`prerm` 以 `systemctl --user …` **结尾且不吞退出码** | root 身份连不上用户总线 → 退出码 1 → **dpkg 直接中止安装** | 两条命令加 `\|\| true`;服务改由用户手动 `systemctl --user enable --now` |

> 另外两处顺手修正:
> - **`Depends` 原本写的是 8 个 `-dev` 包**(编译期头文件!)—— 改成实际运行库 `libc6, libgl1, libx11-6`(由 `readelf -d` 取直接依赖)。否则卸掉编译包会让 p-monitor 变「依赖破损」。
> - `dpkg-deb` 非 root 构建会把包内文件记成 `1000:1000`,用 **`--root-owner-group`** 重打,避免 `/usr/bin/p-monitor` 可被非 root 覆写。

**修掉的 bug:托盘多出一行 `iGPU 1: n/a`**

`pkg/gpu/gpu.go` 判定核显用的是**对整份 `lspci -v` 输出**做全局 `Contains("VGA") && (Contains("Intel") || Contains("AMD"))`。本机 `VGA` 来自 3060 Ti、`Intel` 来自**主板芯片组(19 处)** → 两条件同时成立,**凭空生成一条核显记录**,`Error` 被填成 "not fully implemented" → 渲染成带错误图标的 `iGPU 1: n/a`。
改成**逐行**判断(只认含 `VGA compatible controller` / `Display controller` 的行)后,实测采集层由 **2 条降为 1 条**,只剩 `NVIDIA GPU 0 (2.0% 43.0°C)`,不再报错;**托盘上该行确已消失(2026-10-13 肉眼确认)**。

**产物位置**(你已说明不再升级,故留档备查):

| 路径 | 内容 |
|---|---|
| `~/code/p-monitor/` | 源码 clone + 上述补丁(**未提交**,`git diff` 可见全部改动);另含一次编译产物(`debian/usr/bin/p-monitor`,31 MB)。**编好的 `.deb` 已于 2026-10-13 按你要求删除** —— 要重装须先按下方命令重编 |
| `/etc/systemd/user/p-monitor.service` | 由包安装,已含 `WorkingDirectory` |
| `~/.p-monitor/` | 配置(`config.json`:5 秒 / 摄氏度)与日志 |

- **回滚**:`pkexec dpkg -r p-monitor && rm -rf ~/.p-monitor`
- **重编**(若哪天要):`cd ~/code/p-monitor && go mod tidy && mkdir -p debian/usr/share/p-monitor/assets && ./build-deb.sh && dpkg-deb --root-owner-group --build debian p-monitor_1.0.0_amd64.deb`

> ⚠️ **风扇转速读不到,与 p-monitor 无关** —— 本机 hwmon 里**风扇与 PWM 通道为 0**(ASUS 用 ACPI OpRegion 占住 Super I/O 风扇口),详见 [04-ubuntu-settings.md](04-ubuntu-settings.md) §四。
> **编译期那 30 个 apt 包已全部卸净**(`-dev` 及 X11/GL/EGL/Vulkan 依赖链),`autoremove` 复核归零,卸后重启 p-monitor 实测 0 报错。

### 输入法说明(与最初预期有出入)

你机器上的输入法框架是 **ibus**,不是 fcitx5:`QT_IM_MODULE=ibus`、`XMODIFIERS=@im=ibus`,而 `fcitx5` 虽然装了却**没运行、没有任何用户配置**。
所以「fcitx5-rime + 雾凇拼音」实际是**框架迁移**,不是"增强"。

| 路线 | 当时的评估 | 结局 |
|---|---|---|
| **ibus-rime** | 保留现有 ibus,只加 Rime 引擎 + 雾凇词库。**不用注销、零框架风险**。`ibus-rime 1.6.0-1` 可用 | ✅ 当时采用;**2026-12-03 已卸载** |
| **fcitx5-rime** | 换框架。功能更全(自定义短语/皮肤/更多方案),但要改 GTK/QT/`XMODIFIERS` 环境变量 + `im-config -n fcitx5` + **注销重登** | ❌ 未采 |

> **2026-10-13** 曾配 `ibus-rime 1.6.0-1` + `iDvel/rime-ice`;相关安装记录已删除,ibus 整套(含引擎)与旧配置也于 2026-12-03 卸载清理。
> ⚠️ **2026-10-27 起主输入法切到 fcitx5-rime + fcitx5-vinput**;2026-12-03 又改为**微信拼音**(vtype-linux),rime 保留安装、vinput 已停用。当前状态见 **[11-voice-input.md](11-voice-input.md)**。

### 语音输入(fcitx5-rime + fcitx5-vinput)—— 2026-10-27(已停用)

> 2026-12-03 起微信拼音自带语音接管,`vinput-daemon` 已停用;本节保留为历史与备用配置。

| 包/组件 | 版本 | 来源 | 说明 |
|---|---|---|---|
| `fcitx5` | `5.1.19-1` | apt(原有) | 现在作为主输入法框架运行;自带 `ibusfrontend`,接管 GNOME Wayland 的 `org.freedesktop.IBus` |
| `fcitx5-vinput` | `2.4.2-1` | GitHub Release `fcitx5-vinput_2.4.2-1_ubuntu24.04_amd64.deb` | 语音输入插件;sha256 与 GitHub Release API 的 `digest` 一致;依赖仅 `fcitx5`,包内无 maintainer script。**2026-12-03 已停用服务**,由微信拼音自带语音替代(包未卸载) |
| `fcitx5-rime` | `5.1.13-1` | apt(原有) | 仍安装,**2026-12-03 起不在输入法组**(默认改为微信拼音);复用 rime-ice/THUOCL,用户数据在 `~/.local/share/fcitx5/rime/` |
| `fcitx5-chinese-addons` | `5.1.12-1` | apt(原有) | pinyin 回退方案,当前不启用 |
| Vinput provider | `wetype-stream` 1.0.0 | vinput-registry | 微信输入法流式(非官方协议,无需 key);语音输出已本地转半角标点;长期建议换 `xfyun-stream` 等正式 API |
| GNOME 扩展 `kimpanel@kde.org` | 92 | extensions.gnome.org | 输入法面板;已安装并启用(`ACTIVE`),重登录后已复验 |

vinput 的历史配置见本节;当前输入法与回退 → **[11-voice-input.md](11-voice-input.md)**(本节只记"装了什么")。

### 微信拼音(vtype-linux)—— 2026-12-03

Fcitx5 里跑微信输入法官方 Android 引擎的第三方移植;不是 apt 包,装在用户目录。

| 项 | 内容 |
|---|---|
| 来源 | GitHub `zhl-HFUT/vtype-linux`,commit `c1cb167`(非腾讯官方) |
| 组成 | 微信输入法 3.5.4 APK(官方服务器下载、SHA-256 校验)+ 本机打补丁的 ARM64 引擎,经 `qemu-aarch64` 跑在 x86_64 |
| 安装 | `./WeTypeIME-Engine-x86_64.AppImage install --user`;源码与 AppImage 在 `~/src/vtype-linux` |
| 落点 | 引擎 `~/.local/lib/wetype-ime/arm64/`(190 MB);Fcitx5 插件 `~/.local/lib/fcitx5/libfcitx5-wetype.so`;输入法项 `wetype-im` |
| 当前状态 | **唯一输入法**(`DefaultIM=wetype-im`,组内只有 `wetype-im`);rime 仍装但不在组里,vinput 服务已停用 |
| 云服务 | 2026-12-03 已关联手机:`paired/cloud_enabled/native_sync/snapshot_download` 均为 true |
| 语音键 | 长按 **右 Alt**,松开上屏;`Esc` 放弃 |
| 语音标点 | 本地补丁 `cloud/语音识别.py` 把服务器返回的全角标点转半角(补丁存于备份目录) |
| 回退 | `~/backup/wetype-migration-2026-12-03/rollback.sh`;恢复 vinput:`systemctl --user enable --now vinput-daemon.service` |

自检 `test_bionic_daemon.py` PASS;2026-12-03 已关联手机,云候选/词库同步/语音均已启用。安装注意、个性化配置与回退见 [11-voice-input.md](11-voice-input.md)。

### 远程接入(Tailscale + OpenSSH + tmux)—— 2026-10-14/15

需求:家里物理显示器前有人看着,本地 tmux 干活;**外出用手机 / 笔记本只读围观同一个 tmux**,必要时解锁。
选型、安装步骤、只读机制、回滚 → **[09-remote-access.md](09-remote-access.md)**(本节只记"装了什么")。

| 包 | 版本 | 来源 | 说明 |
|---|---|---|---|
| **`tailscale`** | `1.104.1` | **官方源** `pkgs.tailscale.com/stable/ubuntu resolute main` | Ubuntu 官方源里**没有**。`resolute` 分支实测存在,**不用**退到静态 tarball。签名指纹 `2596A99EAAB33821893C0A79458CA832957F5868`(与官方公布一致) |
| `tailscale-archive-keyring` | `1.35.181` | 同上 | 随源一起装 |
| `openssh-server` | `1:10.2p1-2ubuntu3.7` | apt | 走 **`ssh.socket` 按需激活**,不是常驻 `ssh.service` —— 改完配置要 `systemctl restart ssh.socket` |
| `tmux` | `3.6a-2ubuntu0.1` | apt | 只读 / 可写靠**客户端 flag**,机制与原文更正见 09 号文档 §四 |

**改动的系统配置**(SSOT 在 09 号文档,这里只列落点):

- `/etc/ssh/sshd_config.d/99-remote.conf` —— 新建的加固片段(纯密钥登录,不碰主配置)
- `~/.tmux.conf` —— `window-size largest`
- `ufw` 由 `ENABLED=no` 改为**启用**,只放 `tailscale0` + 局域网 22
- `loginctl enable-linger archer`
- `/etc/apt/sources.list.d/tailscale.list` + `/usr/share/keyrings/tailscale-archive-keyring.gpg`

> ⚠️ **两个容易踩的**:
> ① **`tailscale` 不在 Ubuntu 源里** —— `apt-cache policy tailscale` 返回空**不是故障**,要加官方源。
> ② **`ufw` 装了、`systemctl is-active ufw` 也报 active,但 `ENABLED=no` 时规则一条没加载** ——
> oneshot 单元跑过了就显示 active,**会骗人**。判断防火墙真伪要看 `ufw status` 或 `/etc/ufw/ufw.conf`。

### MarkText(开源 Markdown 编辑器)—— 2026-11-13

| 项 | 内容 |
|---|---|
| 版本 | `0.23.0`(Electron 42.1.0 / Chromium 148 / Node 24.15.0) |
| 来源 | GitHub Release `marktext/marktext` 官方 `marktext-linux-0.23.0.deb`(126,657,272 字节) |
| 完整性 | 与同 Release 的 `SHA256SUMS.txt` 一致:`08ca17b684668b0c5ef927b81ace69b2ba420e2e89a3fd7a9f192bab7443807d` |
| 安装 | `pkexec apt-get install -y ./marktext-linux-0.23.0.deb` —— 依赖全部满足,不需要额外 apt 源 |
| 安装位置 | `/opt/MarkText/`;`/usr/bin/marktext` 由 `update-alternatives` 指向 `/opt/MarkText/marktext` |
| 本地备份 | `~/下载/marktext/marktext-linux-0.23.0.deb`(可随时删) |

> **实测非致命提示**:
> - postinst 的 `chmod ... /opt/MarkText/chrome-sandbox` 报“没有那个文件” —— 该版本 Electron 未随包提供 `chrome-sandbox`,不影响启动。
> - Wayland 首启日志有 `vaInitialize failed` / “`--ozone-platform=wayland` is not compatible with Vulkan” —— 硬件解码/Vulkan 回退提示,窗口正常。
>
> 回滚:`pkexec apt-get remove marktext`(postrm 会移除 alternatives 与 `/etc/apparmor.d/marktext`;配置在 `~/.config/marktext`,按需另删)。

### VS Code 自动更新(交给 apt / `unattended-upgrades`)—— 2026-10-17

起因:VS Code 一直停在 **1.141.0**,而源里已有 **1.141.2** —— 它根本没在自动更新。查下来**两条路都是断的**:

| 机制 | 实测状态 |
|---|---|
| **系统包管理器** | `unattended-upgrades` 的 `Allowed-Origins` **只放行 Ubuntu 自己的源**(共 4 条:`Ubuntu:resolute` / `-security` 与 ESM 两条),**第三方源一律不碰** → 微软源一直不在名单里(仅"仓库挂着源",升级仍是等你手动 `apt upgrade`) |
| **VS Code 内置更新器** | `settings.json` 里 `update.mode: "start"`。它自己的日志写得最直白:`update#ctor - startup checks only; automatic updates are disabled by user preference` —— 每次启动查一次,停在 `available for download`,**等你手点** |

选型:**走 apt**。依据是微软官方 FAQ 对 Linux 的原话 —— 「仓库装对了的话,**由系统包管理器负责自动更新**」;
且这条路以 **root 身份由 systemd timer 执行**,不经过本机不可靠的 `sudo-askpass`(见 §五)。
内置更新器在 Linux 上装 `.deb` 要走 `@vscode/sudo-prompt` 提权,正好踩在本机最不稳的那条路上。

**落点**(只加一个文件,**不动** Ubuntu 自带的 `50unattended-upgrades`):

| 文件 | 内容 |
|---|---|
| `/etc/apt/apt.conf.d/52unattended-upgrades-vscode` | 新建,0644 root:root。一条 `Unattended-Upgrade::Origins-Pattern`:`origin=code stable,label=code stable,site=packages.microsoft.com`(原文件注释里写了依据) |

> 该源 `Release` 的元数据是 `Origin`/`Label` = `code stable`、`Suite`/`Codename` = `stable`、站点 `packages.microsoft.com`;
> 三项都写上是把它**钉死**在这个源上(该站点本机只配了 `code` 一个仓库)。
> 用 `Origins-Pattern` 而不改 `Allowed-Origins`:两者在 `get_allowed_origins()` 里取**并集**,
> 另开文件就**不会**跟 Ubuntu 的 conffile 打架 —— 将来 dpkg 升级 `unattended-upgrades` 时不会弹「配置文件被本地改过」。

**验证**(不问"应该能行",直接调 `unattended-upgrade` 自己的白名单解析与匹配函数,得到的就是它真实会做的判断):

| 时刻 | `ver_in_allowed_origin(code, …)` |
|---|---|
| 改前 | `1.141.0` —— 不升(候选的 origin 被判 `False`) |
| 改后 | **`1.141.2`** ✅(该 origin 命中 `True`) |

`apt-config dump | grep -A2 Origins-Pattern` 确认第 5 条白名单已出现、且带空格的取值被原样解析;`apt-get -s upgrade` 里 `code` 已在待升列表。

**生效时间**:由 `/usr/lib/apt/apt.systemd.daily` 驱动两个 timer —— `apt-daily.timer` 刷新包表(`06:00` + 随机 ≤1h)、
`apt-daily-upgrade.timer` 执行安装(`06:00` / `18:00` + 随机 **≤12h**)。两者都带 `Persistent=true`,
**开机时若已错过会补跑**,所以不必让机器整夜开着;代价是最坏滞后约半天到一天。

之后这样确认它真的自己升了(`archer` 在 `adm` 组,日志可直接读):

```bash
apt-cache policy code                                              # 「候选」是否已追平「已安装」
grep 允许的源 /var/log/unattended-upgrades/unattended-upgrades.log  # 下一次跑完,白名单里应多出第 5 条
```

**回滚**:`pkexec rm /etc/apt/apt.conf.d/52unattended-upgrades-vscode` —— 只撤这一条白名单,Ubuntu 自己的源不受影响。

> ⚠️ **本次没有立刻升级**,机器上仍是 `1.141.0`,等 timer 自然升。
> 想马上到位:`pkexec apt-get install --only-upgrade -y code`(会弹 polkit 密码框)。
> VS Code 那边的 `update.mode` 也一并调了(见 [05-vscode-settings.md](05-vscode-settings.md) §四),免得它每次启动自查、弹一个"等你手点"的更新提示 —— 而那条路正好是本机不稳的提权路径。

### 字体(Sarasa Mono SC)—— 2026-11-16

为了让编辑器和网页里的**中英混排严格 2:1**(中文宽 = 2 × 拉丁宽),装了等距更纱黑体。

- 版本:**Sarasa Mono SC 1.0.43**;来源 GitHub release `SarasaMonoSC-TTF-1.0.43.7z`。
- 完整性:65,871,604 字节,与 GitHub API 记录的 65.9 MB 一致;`7z t` 通过。
- **网络坑**:`release-assets.githubusercontent.com` 在本机被解析成 `127.0.0.1`(直连必失败),
  改走 `ghproxy.net` 镜像;`api.github.com` / `raw.githubusercontent.com` 正常。
- **用户级安装,不需要 root**:解压出 4 个字重(Regular / Bold / Italic / BoldItalic)放到
  `~/.local/share/fonts/sarasa-mono-sc/`,约 100 MB;同包的 ExtraLight / Light / SemiBold 及斜体**未装**。
- 验证:`fc-list | grep "Sarasa Mono SC"` 认出 4 个;32px 下实测 ASCII 16px / 中文 32px。
- **回滚**:`rm -rf ~/.local/share/fonts/sarasa-mono-sc && fc-cache -f`

用途与取舍见 [05-vscode-settings.md](05-vscode-settings.md) §十二、[01-chrome-settings.md](01-chrome-settings.md) §7。

### 批次 0 —— 地基(先装,后面全靠它)

| 项目 | 来源 | 说明 |
|---|---|---|
| **curl** | apt | **当前缺失**。无数官方安装脚本的第一行依赖 |
| 构建链补全 | apt: `cmake` `clang` `lld` `clangd` `clang-tidy` `ninja-build` `pkg-config` `ccache` `bear` | 你已有 gcc/make;`bear` 生成 `compile_commands.json`,喂给 VS Code 的 clangd |
| 调试剖析 | apt: `gdb` `valgrind` `cppcheck` `strace` `ltrace` `linux-tools-common`(perf) | **系统层方向的核心工具**,别漏 |
| 现代 CLI | apt: `fd-find` `bat` `fzf` `eza` `btop` `tree` `ncdu` `duf` `p7zip-full` `unrar` `ripgrep`(有) `jq`(有) | 注意 `fdfind`/`batcat` 改名问题 |
| 归档 | apt: `p7zip-full` `unrar` `zip`(有) `unzip`(有) | `unrar` 在 multiverse,已启用 |
| 版本管理 | apt: `git-lfs` `gh`;官方脚本: `fnm`(Node 多版本) ;pip/官方: `uv`(Python 环境) | `uv` 比 conda 快得多,推荐 |
| 系统工具 | apt: **`timeshift`** `gnome-tweaks` `gnome-shell-extension-manager` | timeshift 做系统快照 —— 你刚被 FlClash 折腾过,这个能把"搞坏了"变成"回滚" |
| 容器 | apt: `docker.io` `docker-compose-v2` **或** 官方源 `docker-ce` | 先试 apt(符合你的渠道偏好),装完 `usermod -aG docker archer` |

### 批次 1 —— 开发链路

| 项目 | 来源 | 说明 |
|---|---|---|
| **VS Code** | 官方 apt 源 `packages.microsoft.com/repos/code` | **必装**。官方 .deb 装完自动挂源;自动升级由 `unattended-upgrades` 负责 → §四「VS Code 自动更新」 |
| Go | apt: `golang-go`(版本偏旧)→ 不够新再换官方 tarball | 系统层常用 |
| Rust | **官方 `rustup`**(不走 apt,apt 的 rustc 太旧) | `sh.rustup.rs` |
| Python / AI | apt: `python3-dev` `python3-venv` `python3-full`;`uv` 管环境;`pip install torch`(cu12x wheel) | 驱动已就绪,**PyTorch 直接用官方 wheel,不需要单独装 CUDA Toolkit** |
| CUDA 工具链 | ○ apt: `nvidia-cuda-toolkit`(体积 ~2G) | 只在**要自己编译 CUDA 程序 / nvcc** 时才需要 |
| API 调试(命令行) | apt: `httpie` | ○ 图形化的 Bruno 见批次 3(暂缓) |
| 抓包 | apt: `wireshark` | ○ |
| 远程桌面 | apt: `remmina` | ○ |
| 嵌入式(若涉及) | apt: `minicom` `picocom` `openocd` | ○ |

### 批次 2 —— 办公 / 输入法 / 日常

| 项目 | 来源 | 说明 |
|---|---|---|
| **WPS Office** | 官方 deb —— ⚠️ **必须用 Chrome 点官网下载按钮** | 版本 **12.1.2.28080**。直链对 wget/curl 一律 **403**(整站按客户端指纹拦截,换 UA/Referer/加不加代理都无效),只有真浏览器能过。细节见 §六 |
| **MarkText** | GitHub Release 官方 deb | **2026-11-13 已装 0.23.0**。开源 Markdown 编辑器,详见 §四「MarkText」 |
| **雾凇拼音** | 方案: GitHub `iDvel/rime-ice`;**引擎 `fcitx5-rime`** | 中期曾用 `ibus-rime`(2026-10-13),2026-10-27 配置迁到 `~/.local/share/fcitx5/rime/`,由 fcitx5-rime 作为中文输入法使用(2026-12-03 起默认改为微信拼音,rime 保留备用);ibus 整套(含 `ibus-rime`)及旧配置已于 2026-12-03 删除 → [11-voice-input.md](11-voice-input.md) |
| **fcitx5-vinput** | GitHub Release `ubuntu24.04_amd64.deb` | 2026-10-27 装;主输入法最终为 fcitx5-rime(复用 rime-ice),语音走微信输入法流式 → [11-voice-input.md](11-voice-input.md) |
| **微信** | 官方 deb(`weixin.qq.com` Linux 版) | 官方原生版,非 Wine |
| QQ | 官方 deb(`im.qq.com`) | ○ |
| PDF | apt: `okular` `pdfarranger` `xournalpp` | xournalpp 用于手写批注 |
| 截图 | apt: `flameshot` | Wayland 下可用;GNOME 自带截图偏弱 |
| 剪贴板历史 | apt: `copyq` | Wayland 下需实测托盘是否正常 |
| 播放器 | apt: `vlc` `mpv` | |
| 音乐 | ○ YesPlayMusic(第三方,项目已归档) | 网易云官方 Linux 版年久失修 |
| 邮件 | apt: `thunderbird` | ○ |
| 云盘 | 官方 deb: 坚果云 | ○;也可以只用 Syncthing 自建 |
| 图片 | apt: `gimp` `inkscape` | ○ |
| 录屏 | apt: `obs-studio` / `kooha` | ○;kooha 对 Wayland 更友好 |
| 密码管理 | 官方 deb: `keepassxc`(apt 也有) | ○ |
| 备份 | apt: `restic` `rclone` | ○ |

### 批次 3 —— 暂缓(需要时再装,先记在这里)

> 2026-10-12 你的决定:下面这几个**本次不装**,等你真用到了再回头装。作用标注如下,免得以后再查。

| 项目 | 来源 | 作用是干什么的 |
|---|---|---|
| **DBeaver CE** | 官方 deb(`dbeaver.io`) | **图形化数据库客户端** —— 连 MySQL/PostgreSQL/SQLite 等,像 Navicat 那样点着看表、写 SQL、导数据。纯命令行党有 `psql`/`mysql` 就够用,所以不急 |
| **Bruno** | 官方 deb(GitHub) | **API 调试工具** —— Postman/Insomnia 的开源离线替代:存接口集合、发 HTTP 请求、看响应。有 `curl`/`httpie` 顶着也能先不装 |
| **KVM + virt-manager** | apt:`qemu-kvm` `libvirt-daemon-system` `virt-manager` | **虚拟机** —— 在 Linux 里跑完整的 Windows/其他 Linux,带图形管理界面。不用 VirtualBox 是因为 26.04 新内核下它的模块要自己编译。**但**:你本来就是双系统,"跑 Windows"直接重启切过去也行,所以优先级低 |
| JetBrains Toolbox | 官方(若要走 IDEA) | 装 Java/Kotlin 全家桶 IDE |
| Steam | 官方 deb / apt | 游戏 |
| 打印机 | apt:`cups` `system-config-printer` | 接打印机 |

---

### 语音助手(已移除)

2026-11-16 已卸载 Newelle、Ollama、Vosk 模型及 Flatpak 运行时。原安装与配置记录 `10-newelle.md` 已删除(git 历史可查),卸载清单见该文 §九。

---

## 五、执行方式(root 提权)

⚠️ **本机 sudo 是 `sudo-rs`(Rust 重写版 0.2.13)**,对 `-A` / `SUDO_ASKPASS` 支持不完整,GUI 密码框时灵时不灵。

| 通道 | 可用性 | 说明 |
|---|---|---|
| **`pkexec bash -c '...'`** | ✅ **推荐** | polkit 图形密码框,**实测稳定**。装软件统一走这条 |
| `SUDO_ASKPASS=… sudo -A …` | ❌ 不可靠 | zenity 方案时好时坏;**已弃用,脚本已删** |
| 会话里 `! sudo ...` | ❌ | 无 TTY,报 "A terminal is required to authenticate" |
| 免密 sudo | 仅限一条 | 只对 `npm install -g @anthropic-ai/claude-code` 生效 |

**网络取向**(2026-10-12 实测):普通 apt 包走国内源**直连即可**;`packages.microsoft.com`、`dl.google.com`、`sh.rustup.rs`、`static.rust-lang.org`、`astral.sh` 也都**直连可用**;只有 **`web.archive.org` 必须挂代理**。

> 装完一波就回来更新 §四 的进度 —— 别让清单和实际脱节(SSOT 原则第 5 条)。

---

## 六、来源核实结果(2026-10-12 实测)

装之前先把"能不能拿到"探清楚了,免得清单写完发现装不上。

### 可用 ✓

| 源 | 用途 | 实测 |
|---|---|---|
| `cn.archive.ubuntu.com` | 批次 0/1/2 的所有 apt 包 | ✓ **直连可用**(不走代理) |
| `packages.microsoft.com/repos/code` | VS Code 官方 apt 源 | ✓ Release 文件正常(日期 2026-10-09) |
| `download.docker.com` | docker-ce 官方源 | ✓ |
| `sh.rustup.rs` | Rust 工具链 | ✓ |
| `astral.sh/uv/install.sh` | uv(Python 环境管理) | ✓ |
| `raw.githubusercontent.com` | 雾凇拼音方案(`iDvel/rime-ice`) | ✓ **已通**(代理生效,之前是被污染的) |
| `github.com` / `dbeaver.io` | Bruno / DBeaver | ✓ |

### 要绕一下 ⚠️

**WPS Office —— 只有浏览器能下**

- 官网 `linux.wps.cn` 可达,页面里挖出真实直链:
  `https://wps-linux-personal.wpscdn.cn/wps/download/ep/Linux2023/28080/wps-office_12.1.2.28080.AK.preread.sw.Personal_765474_amd64.deb`
- 域名解析正常(金山云 CDN `119.96.37.9`),但**整站返回 403**:
  - 根路径 403、.deb 403、.rpm 也 403 → 不是路径问题
  - 加 Chrome UA + Referer → 仍 403;走不走代理都一样 → 不是地域问题
  - **判断:CDN 按客户端指纹(TLS/JA3)拦截非浏览器请求**
- **解法:在 Chrome 里打开 `https://linux.wps.cn/` 点「立即下载」**,文件落到 `~/下载`。之后我再接手装。
- ✅ **2026-10-12 已完成**:你下到 `~/下载/wps-office_12.1.2.28080.AK.preread.sw.Personal_765474_amd64.deb`(572 MB),
  我用 `apt-get install -y ./xxx.deb` 装好。依赖里的 `libcups2`/`libglib2.0-0` 是 t64 改名问题,apt 靠 `Provides` 自动解决(见 §四 踩坑)。

### 走不通 ✗

| 源 | 情况 |
|---|---|
| `go.dev/dl` | 不通 → **Go 走 apt 的 `golang-go`**(符合你"优先 apt"的取向) |
| Windows 盘上找安装包 | ✗ 落空 —— C 盘 Downloads **是空的**;两盘都无 `.deb`/`.AppImage`(Windows 上装的是 exe,Linux 用不了) |

---

## 七、AI 框架(PyTorch)装法 —— 尚未安装

硬件已就绪(RTX 3060 Ti + 驱动 595.99.02),**不需要单独装 CUDA Toolkit** —— PyTorch 的 wheel 自带 CUDA 运行时。环境管理用 `uv`。

```bash
uv venv ~/code/ai/.venv --python 3.14
source ~/code/ai/.venv/bin/activate
uv pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu128
```

**三个注意点:**

1. **`download.pytorch.org` 连通性未实测**,可能需要挂代理;下载量约 **2.5–3 GB**。
2. CUDA 版本要匹配驱动 **595.99.02**(支持到 CUDA 13.x),`cu128` / `cu126` 都安全。
3. **模型权重缓存会撑爆 `/home`** —— `~/.cache/huggingface` 在 94G 的 `/home` 分区上,而 `/` 有 172G 空闲。装之前建议先挪:
   ```bash
   sudo mkdir -p /var/lib/hf-cache && sudo chown $USER /var/lib/hf-cache
   ln -s /var/lib/hf-cache ~/.cache/huggingface
   ```

> 2026-10-12 未安装 —— 约 3 GB 下载量,等你确认再装。

