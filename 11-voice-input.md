# 输入法与语音输入:微信拼音(vtype-linux) + fcitx5-rime/vinput

> **状态:已配置并实测通过(2026-10-27)。** 本文是当前输入法与语音输入的**执行记录**。
> 装了哪些包、版本号归 [02-install-software.md](02-install-software.md) §四(SSOT);配置现状以 `~/.config/fcitx5/`、`~/.local/share/fcitx5/rime/`、`~/.config/vinput/config.json` 和 `gsettings` 实际值为准。
>
> **2026-12-03 起输入法组只保留「微信拼音」(vtype-linux);fcitx5-rime 与 fcitx5-vinput 仍安装但不启用。** 当前按键、云服务与回退见 §十一;下文 rime/vinput 内容作为历史/备用保留。

## 一、需求与结论

要微信输入法那种体验:按住某键持续语音转文字,点按进入/退出;中文要云端级准确率和延迟。最终采用:

- **fcitx5** 作为输入法框架(GNOME Wayland 下接管 `org.freedesktop.IBus`)
- **fcitx5-rime** 作为当时唯一中文输入法,复用原有 rime-ice/THUOCL 配置(2026-12-03 起默认改为「微信拼音」,Rime 保留备用)
- **fcitx5-vinput** 提供语音输入,ASR 走**微信输入法(WeType)流式**
- 微信单独注入 fcitx5 环境,解决旧进程连不上输入法的问题

| 需求 | 实现 |
|---|---|
| 按住说话 | 长按右 Alt 录音,松开识别上屏 |
| 点按切换 | 短按右 Alt 开始,再短按结束 |
| 中英切换 | 左/右 Shift(Rime `commit_code`) |
| 拼音原样上屏 | Enter;或轻敲 Shift(上屏当前编码并切英文) |
| 标点 | Rime 中文状态半角;语音输出也转半角 |
| 精度/延迟 | 微信输入法云端流式;5.55s 样例 final 约 0.6–0.8s |

> 历史:先在 fcitx5-pinyin 上完成语音、微信和热键验证;为了让输入法栏只保留一个「中州韵/Rime」并恢复 Shift 原样上屏/中英切换,最终换成 fcitx5-rime。pinyin 没有内部英文模式,单输入法下 Shift 不生效。

## 二、为什么是 fcitx5-vinput

对比过的方案:

- **水杉输入法(MSIME)**:完整中文 IME,IBus/Fcitx5 双前端,长按右 Alt / Ctrl+F9;但 Linux 客户端仍是 beta,且语音 provider 以豆包为主。
- **whisrs / WayType**:独立听写守护进程,保留原输入法;中文上屏靠剪贴板兜底,国内流式 ASR 要自己接。
- **讯飞输入法 Linux**:fcitx4 插件,Wayland 下不可用。
- **WeTypeX / vtype-linux**:微信输入法内核的非官方移植,早期/灰色地带。
- **fcitx5-vinput**:Fcitx5 插件,原生支持右 Alt 短按/长按,provider 可选豆包、阿里百炼 Qwen3-ASR、讯飞、ElevenLabs、OpenAI 兼容;fcitx5 本身成熟。

关键机制:GNOME Wayland 的应用侧走 `text-input-v3`,合成器侧仍用 IBus D-Bus;fcitx5 自带 `ibusfrontend`,启动后接管 `org.freedesktop.IBus`,所以不需要改 GNOME 的输入法协议。

## 三、安装与切换(可复现)

1. 安装 `fcitx5-vinput` 的 Ubuntu 24.04 amd64 deb(版本与 sha256 见 [02-install-software.md](02-install-software.md) §四;下载后与 GitHub Release API 的 `digest` 核对):
   ```bash
   pkexec dpkg -i fcitx5-vinput_2.4.2-1_ubuntu24.04_amd64.deb
   ```
   包依赖只有 `fcitx5`,包内无 maintainer script。
2. 启用 Vinput 守护进程:
   ```bash
   systemctl --user enable --now vinput-daemon.service
   ```
3. 启动 fcitx5(不要用前台 `fcitx5 -r`,它会占住终端):
   ```bash
   setsid -f fcitx5 -d
   ```
   登录时由 `~/.config/autostart/fcitx5.desktop` 自动启动。
4. 写入会话环境(`~/.config/environment.d/90-fcitx5.conf`):
   ```ini
   XMODIFIERS=@im=fcitx
   QT_IM_MODULE=fcitx
   QT_IM_MODULES=wayland;fcitx;ibus
   SDL_IM_MODULE=fcitx
   ```
   不设 `GTK_IM_MODULE`:GTK3/4 原生 Wayland 走 text-input-v3;VS Code 等 XWayland GTK3 应用由 XSettings 覆盖 `Gtk/IMModule=fcitx`。
5. 迁移 Rime 数据:
   ```bash
   mkdir -p ~/.local/share/fcitx5
   cp -a ~/.config/ibus/rime ~/.local/share/fcitx5/rime
   ```
   fcitx5-rime 的用户目录固定为 `~/.local/share/fcitx5/rime`。复制的是原 `~/.config/ibus/rime`(rime-ice + THUOCL + 自定义短语 + `*.custom.yaml`;该目录已于 2026-12-03 随 ibus 整套卸载而删除,此步仅作历史记录)。复制后确认:
   - `build/default.yaml` 里有 `Shift_R: commit_code`、`Control+Alt+space`
   - `build/rime_ice.schema.yaml` 里有 `ascii_punct reset: 1`
6. 输入法组 `~/.config/fcitx5/profile` 只保留 `rime`:
   ```ini
   [Groups/0]
   Name=默认
   Default Layout=us
   DefaultIM=rime

   [Groups/0/Items/0]
   Name=rime
   Layout=

   [GroupOrder]
   0=默认
   ```
7. 配置 provider(见 §六)。

> ⚠️ 改 fcitx5 配置时先停 fcitx5。运行中的实例退出时会把内存配置写回,覆盖手改的文件(2026-10-27 踩过)。
> pinyin 阶段的配置(`ActiveByDefault`、`QuickPhraseKey`、标点插件 `Enabled=False`)已不再使用;pinyin 备份见 §八。

## 四、当前按键(rime/vinput,历史)

> ⚠️ 2026-12-03 起输入法组只留微信拼音,下表是 rime/vinput 时代的按键;当前按键见 §十一。

| 功能 | 键 |
|---|---|
| 语音:按住说话 / 短按切换 | **右 Alt** |
| Vinput 命令面板(`/asr`、`/scene` 等) | `Ctrl+Alt+p` |
| 中英切换 + 原样上屏 | **轻敲左/右 Shift**(Rime `commit_code`) |
| 拼音原样上屏(只上屏不切模式) | **Enter** |
| 全/半角标点切换 | `Ctrl+Shift+3`(Rime `ascii_punct`) |
| 语音指令修改选中文本 | 右 Ctrl |
| 输入法开关 | `Ctrl+Space` 是 fcitx5 触发键;组里只有 `rime` 时不生效(`canTrigger` 要求 >1),日常用 Shift |

## 五、半角标点

- **打字**:`~/.local/share/fcitx5/rime/rime_ice.custom.yaml` 的 `switches/@1/reset: 1` 让中文状态默认半角;`Ctrl+Shift+3` 临时切回中文标点。
- **语音**:`wetype-stream` provider 在输出前把中文标点转 ASCII(见 §六)。
- pinyin 阶段的 `punctuation.conf Enabled=False` 只对 pinyin 生效,现在不用。

## 六、ASR provider

当前:`wetype-stream`(微信输入法流式,非官方客户端协议,**无需 API key**)。

已验证:5.55 秒中文样例 → 「欢迎大家来体验达摩院推出的语音识别模型.」;`finish` 后约 0.6–0.8s 出 final;流式 partial 正常。

语音标点半角:provider 脚本 `~/.local/share/vinput/providers/wetype/streaming` 的 `emit()` 对 `partial`/`final` 文本调用 `halfwidth_punctuation()`,把 `，。？！：；、（）【】《》“”‘’…—` 等转成 ASCII。原脚本备份为 `streaming.orig`;provider 更新会覆盖这个补丁。

长期建议换正式 API(协议稳定、有 SLA):

| provider | 需要的环境变量 | 说明 |
|---|---|---|
| `xfyun-stream` | `VINPUT_ASR_APP_ID`、`VINPUT_ASR_API_KEY`、`VINPUT_ASR_API_SECRET` | 讯飞星火语音听写,中文准确率第一梯队 |
| `bailian-stream` | `VINPUT_ASR_API_KEY` | 阿里百炼 Qwen3-ASR 流式 |
| `doubao-stream` | `VINPUT_ASR_APP_ID`、`VINPUT_ASR_ACCESS_TOKEN` | 火山引擎豆包流式 |

切换:

```bash
vinput provider add <id>
vinput provider use <id>
vinput provider edit <id>   # 填环境变量
systemctl --user restart vinput-daemon.service
```

`wetype-stream` 的协议可能随腾讯客户端变化;不建议作为唯一长期依赖。

## 七、配置落点

| 内容 | 路径 |
|---|---|
| fcitx5 输入法组(只含 rime) | `~/.config/fcitx5/profile` |
| fcitx5 全局/热键 | `~/.config/fcitx5/config` |
| Vinput 触发键/命令面板键 | `~/.config/fcitx5/conf/vinput.conf` |
| Rime 用户数据(rime-ice/THUOCL/build) | `~/.local/share/fcitx5/rime/` |
| Rime 本地覆盖 | `~/.local/share/fcitx5/rime/default.custom.yaml`、`rime_ice.custom.yaml` |
| Vinput 核心配置 | `~/.config/vinput/config.json` |
| provider 脚本 | `~/.local/share/vinput/providers/` |
| 微信专用启动环境 | `~/.local/share/applications/wechat.desktop` |
| 开机自启 | `~/.config/autostart/fcitx5.desktop` |
| 会话环境 | `~/.config/environment.d/90-fcitx5.conf` |
| GTK IM 覆盖 | `gsettings get org.gnome.settings-daemon.plugins.xsettings overrides` |
| Kimpanel 扩展 | `~/.local/share/gnome-shell/extensions/kimpanel@kde.org`;`org.gnome.shell enabled-extensions` |

## 八、备份与一键回滚

### 8.1 回到 fcitx5-pinyin

```bash
~/backup/fcitx5-pinyin-before-rime/rollback.sh
```

只恢复 fcitx5 的 pinyin profile/config/conf;不删除 rime 数据。

> 该 pinyin profile 只有 `pinyin` 一个输入法;若回滚后要用 Shift 切英文,还需要把 `keyboard-us` 加回 profile(或在 fcitx5 配置里加)。

## 九、验证与已知事项

- 2026-10-27 全部实测通过:fcitx5-rime 唯一输入法、Shift 原样上屏+中英切换、Enter 原样上屏、Rime 半角标点、语音半角、微信输入。
- **微信**:旧进程(07:26 启动)带着 `XMODIFIERS=@im=ibus`/`QT_IM_MODULE=ibus`,切换后连不上 fcitx5;用 `~/.local/share/applications/wechat.desktop` 注入 `XMODIFIERS=@im=fcitx`、`QT_IM_MODULE=fcitx`、`QT_IM_MODULES=fcitx`、`GTK_IM_MODULE=fcitx` 后正常;`fcitx5-diagnose` 可见 `program:wechat frontend:dbus`。
- **Kimpanel**:已安装 `kimpanel@kde.org` 并加入 `org.gnome.shell enabled-extensions`;2026-10-27 注销重登录后复验为 `ACTIVE`,GNOME Shell(Activities / Alt+F2)的输入法面板已接管。
- `Ctrl+Space` 触发键在只有 `rime` 一个输入法时不生效;中英切换用 Shift。`Fn+F6` 的 ibus 结论已过时(见 [04-ubuntu-settings.md](04-ubuntu-settings.md) §六)。
- VS Code/Electron:已设 XSettings `Gtk/IMModule=fcitx`;若仍不能上屏,再给 VS Code 单独设 `GTK_IM_MODULE=fcitx` 或调整 Wayland 启动参数。
- `environment.d` 要重新登录后才彻底生效;当前会话因为 fcitx5 已接管 IBus,可以先用。

## 十、参考

- fcitx5-vinput 文档:<https://xifan2333.github.io/fcitx5-vinput/zh-cn/>
- fcitx5 Wayland 指南:<https://fcitx-im.org/wiki/Using_Fcitx_5_on_Wayland/zh-cn>
- 水杉输入法 Linux 文档:<https://msime.app/docs/linux/>
- whisrs:<https://github.com/y0sif/whisrs>
- WayType:<https://www.nuget.org/packages/waytype>
- 微信输入法流式 provider README:<https://github.com/xifan2333/vinput-registry/tree/main/resources/providers/wetype/streaming>
- Kimpanel 扩展:<https://extensions.gnome.org/extension/261/kimpanel/>

---

## 十一、微信拼音(vtype-linux)—— 2026-12-03

默认且唯一输入法是 **微信拼音**:Fcitx5 插件里跑微信输入法官方 Android 3.5.4 引擎(第三方移植 [zhl-HFUT/vtype-linux](https://github.com/zhl-HFUT/vtype-linux),commit `c1cb167`)。rime 与 vinput 仍安装,但已不在输入法组/已停用。

- 落点:引擎 `~/.local/lib/wetype-ime/arm64/`(190 MB);插件 `~/.local/lib/fcitx5/libfcitx5-wetype.so`;输入法项 `wetype-im`;`~/.config/fcitx5/profile` 只含 `wetype-im`。
- 自检:`test_bionic_daemon.py` → PASS;`wetype-demo` 抽查 `nihao`→你好、`nihaoma`→你好吗、`jintiantianqi`→今天天气、`wobuzhidao`→我不知道。
- 2026-12-03 已关联手机并启用云服务:`status` 的 `paired` / `cloud_enabled` / `native_sync` / `snapshot_download` 均为 true。云候选/词库同步/语音会把拼音或录音发到腾讯服务器。
- 语音:长按 **右 Alt** 说话,松开上屏;`Esc` 放弃。旧 vinput 的「短按开/关」「命令面板」「语音改选中文本」在微信引擎里没有。
- 标点:微信拼音默认**英文标点**(`AlwaysEnglishPunctuation=True`,对齐旧 rime 的 `ascii_punct=1`);**没有** `Ctrl+Shift+3` 那样的临时切换热键。
- 语音标点:服务器返回的是全角标点,已在 `cloud/语音识别.py` 的 `parse_response` 里加半角转换(映射同旧 vinput);补丁备份 `~/backup/wetype-migration-2026-12-03/voice-halfwidth.patch`。`AlwaysEnglishPunctuation` 只管键盘输入,语音靠这个补丁;更新 vtype 后需重新应用并重建 AppImage。
- 回退:`~/backup/wetype-migration-2026-12-03/rollback.sh`(恢复只含 rime 的 profile,再 `AppImage uninstall --user`)。完整备份与手动步骤见该目录 `README.md`。vinput 若要恢复:`systemctl --user enable --now vinput-daemon.service`。
- 安装/卸载:`~/src/vtype-linux/WeTypeIME-Engine-x86_64.AppImage install|uninstall --user`;卸载会保留词库和身份,彻底清理见备份目录。

### 当前按键(微信拼音)

| 功能 | 键 |
|---|---|
| 中英切换 | 轻敲左/右 `Shift`(微信引擎内部切换) |
| 拼音原样上屏 | `Enter` |
| 选词/上屏 | 数字键、空格 |
| 翻页 | `-` / `=`(也支持方向键、PgUp/PgDn) |
| 语音 | 长按右 `Alt`,松开上屏;`Esc` 放弃 |
| 标点 | 默认英文标点,无临时切换热键 |
| 输入法开关 | 组内只有微信拼音,`Ctrl+Space` 不再切换 |
