# Chrome 安装与 Windows 数据迁移(2026-10-12)

> 权威范围:Chrome 的**迁移细节与网络现状**。
> 软件清单见 [2-install-software.md](2-install-software.md);待办见 [99-TODO.md](99-TODO.md)。

## 1. 安装

- 来源:官方 deb `https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb`
- 版本:**Google Chrome 155.0.8059.39**
- 装法:root 提权走 **`pkexec bash -c '...'`**(polkit 图形密码框)
  > 当时用的是 `SUDO_ASKPASS=… sudo -A`(zenity 密码框),但后来查明本机 `sudo` 是 **`sudo-rs`**,该通道**不可靠**。
  > 脚本已删。提权现状见 [99-TODO.md](99-TODO.md) 与 [2-install-software.md](2-install-software.md) §五。
- deb 装完即删(临时文件已随 `downloads/` 一起清理,见 [99-TODO.md](99-TODO.md))

## 2. 数据来源

`/run/media/archer/74EEAF42EEAEFC0C/Users/Administrator/AppData/Local/Google/Chrome/User Data`
(只读挂载,全程未改动)。单 profile `Default`,账号 陈澈 / ichenche@qq.com。

## 3. 迁移内容与结果

| 项目 | 结果 |
|---|---|
| **书签** | ✅ 全部迁移 —— **326 条**(279 链接 + 47 文件夹),书签栏 10 个顶层文件夹原样保留 |
| **扩展** | ⚠️ **7/8 注册成功**(见下) |
| 扩展的存储/状态 | ✅ `Local Extension Settings/`、`Extension State/` 一并搬入 |

### 扩展明细

| 扩展 | 结果 |
|---|---|
| QR Code Generator | ✅ 启用 |
| Infinity 新标签页 | ✅ 启用 |
| Dark Reader | ✅ 启用 |
| AdBlock | ✅ 启用 |
| 彩云小译 | ✅ 启用 |
| 豆包 AI 助手 | ✅ 已注册,**禁用** —— Windows 侧本就是禁用(`disable_reasons=[1]`),忠实保留 |
| Stream Recorder | ✅ 已注册,**禁用** —— 同上 |
| 迅雷下载支持 | ❌ **Chrome 拒绝注册** |

**迅雷为什么不行**:扩展目录结构完整(MV3、`manifest.json`、`_metadata/verified_contents.json` 齐全),
但 Chrome 启动后不为其建立记录。最可能是 Chrome 从 `update.googleapis.com`(该域名可达)拉取的
**扩展黑名单**将其标记。属 Chrome 侧判断,非拷贝损坏。

> 想救的话:把 `User Data/Default/Extensions/ncennffkjdiamlpmcbajkmaiiiddgioo/3.53.3_1/`
> 拷到任意目录,在 `chrome://extensions` 开**开发者模式 → 加载已解压的扩展程序**。
> 代价是每次启动有"停用开发者模式扩展"的提示。

## 4. 迁移手法(为什么这么搬)

Chrome 的扩展注册信息全在 `Default/Secure Preferences`(而非 `Preferences`),且本次的
`Local State` 里 **`protection.macs` 为空** —— 意味着 `Secure Preferences` 没有 HMAC 保护,
跨机器拷贝不会失效。因此可以整体移植,不必从 Web Store 重下。

实际动作:
1. Chrome 首次启动**之前**就位(此时 `~/.config/google-chrome` 还不存在)
2. 拷 `Bookmarks`、`Bookmarks.bak`
3. 拷 `Extensions/`(442 MB)、`Local Extension Settings/`、`Extension State/`
4. 拷 `Secure Preferences`,并把其中扩展 `path` 的反斜杠 `\` 改成 `/`(15 条)
5. 启动 Chrome → 它把扩展记录从 `Secure Preferences` 迁移到 `Preferences` 并加载

**未迁移**(有意):`Login Data`(密码,Windows DPAPI 加密,Linux 解不开)、`Cookies`、
`History`、`Preferences`(含 Windows 下载路径等)、`Local State`(含 Windows 的 os_crypt 密钥)。

## 5. 网络现状

> ⚠️ **本节的初版结论是错的,已订正(2026-10-12 晚)。** 初版是在 **FlClash 尚未真正启动** 的状态下测的,
> 于是把「代理没开」误判成了「这些域名不可达」。真正的病根是仪表盘上的**「播放」按钮**,不在域名本身。

2026-10-12 复测(HTTP 状态码;`超时` = 连不上):

| 域名 | 直连 | 走代理 7890 |
|---|---|---|
| `dl.google.com`(Chrome 本体) | **200** | 200 |
| `update.googleapis.com`(组件更新) | **400**(通;400 是缺参数) | 400 |
| **`clients2.google.com`**(扩展下载/更新) | 超时 | **200** |
| **`chromewebstore.google.com`**(商店页) | 超时 | **200** |
| `www.google.com` | 超时 | **200** |
| `accounts.google.com`(登录/同步) | 超时 | **302** |
| `github.com` | **200** | 200 |
| `raw.githubusercontent.com` | 超时 | **301** |

**结论(订正后):只要 FlClash 真在跑,Chrome 走系统代理就全都通** —— 商店能开、扩展能更新、Google 账号能登录同步。
直连只有 Google 系不通(`raw.githubusercontent.com` 另有 DNS 污染),属正常现象。

> 所以「Chrome 功能不正常」这个症状,**先查 FlClash 的播放按钮,别怀疑域名**。详见记忆 `clash-proxy-setup`。

## 6. 备份

书签已直接落在 Chrome 的 profile 里(`~/.config/google-chrome/Default/Bookmarks`),未另存导出文件。
源文件仍在只读挂载的 Windows 盘上(见 §2),随时可重新取。
