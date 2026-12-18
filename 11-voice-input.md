# 输入法:rime ⇄ 微信拼音(vtype-linux)

> **当前状态(2026-12-09):** **rime(原输入法)与微信拼音并存**,各占一个 fcitx5 输入法组(`org` / `wechat`);用 `input-switch` 的 `org` / `wechat` 模式一键切换,语音键随模式互换。当前位于 `org`(rime)。装了什么见 [02-install-software.md](02-install-software.md) §四。
>
> **源码状态(2026-12-09):** `~/src/vtype-linux` 已删除;已安装的微信引擎(`~/.local/lib/wetype-ime/`,190 MB)不受影响。需要重建时重新 clone;AppImage 与半角补丁备份在 `~/backup/wetype-migration-2026-12-03/`。
>
> 本文保留五块:**切换、安装注意、个性化配置、手动输入优化、跟 main 记录**。

## 一、rime ⇄ 微信输入法一键切换

两个输入法**各占一个 fcitx5 输入法组**,微信输入法不卸载:

| 命令 | 输入法组 | 当前输入法 | 微信语音键 | vinput 触发键 |
|---|---|---|---|---|
| `input-switch org` | `org` | `rime` | `Ctrl+Alt+Shift+V` | `Alt_R`(右 Alt) |
| `input-switch wechat` | `wechat` | `wetype-im` | `Alt_R`(右 Alt) | `Ctrl+Alt+Shift+V` |

- 脚本在 `~/.local/bin/input-switch`;改完两处语音键后调用 fcitx5 的 `ReloadAddonConfig`,再用 `fcitx5-remote -g` 切组,立即生效。
- 输入法组定义在 `~/.config/fcitx5/profile`;`org` 是第 1 组,所以登录后默认是 rime。
- 校验:`fcitx5-remote -q` 看组名,`fcitx5-remote -n` 看输入法;没有输入焦点时 `-n` 为空是正常的。
- 语音键随模式互换,避免 vinput 与微信语音同时抢右 Alt。

### 彻底移除微信输入法(不可逆)

以下操作会卸载微信输入法,并恢复「只含 rime」的单组配置;日常切换**不要**用它:

```bash
bash ~/backup/wetype-migration-2026-12-03/rollback.sh
```

手动等效:

```bash
fcitx5-remote -e
cp ~/backup/wetype-migration-2026-12-03/fcitx5-config/profile ~/.config/fcitx5/profile
~/backup/wetype-migration-2026-12-03/WeTypeIME-Engine-x86_64.AppImage uninstall --user
setsid -f fcitx5 -d
fcitx5-remote -n        # 应输出 rime
```

- 恢复旧语音插件 vinput:`systemctl --user enable --now vinput-daemon.service`(会占用右 Alt;卸载微信后不冲突)。
- 彻底清理(不可恢复):`rm -rf ~/.local/{lib,share,state}/wetype-ime ~/.config/wetype-ime ~/.config/fcitx5/conf/wetype.conf`。
- rime 的数据 `~/.local/share/fcitx5/rime/` 全程未动。

## 二、安装注意事项

- **来源**:GitHub [`zhl-HFUT/vtype-linux`](https://github.com/zhl-HFUT/vtype-linux),第三方移植,**非腾讯官方**;源码目录已于 2026-12-09 删除,需要时重新 clone 并检出 commit `c1cb167`;AppImage 备份在 `~/backup/wetype-migration-2026-12-03/`。
- **组成**:微信输入法 3.5.4 APK(官方服务器下载、SHA-256 校验)+ 本机打补丁的 ARM64 引擎,经 `qemu-aarch64` 跑在 x86_64;`install --user` 落到 `~/.local/lib/wetype-ime/arm64/`(190 MB)。
- **依赖**:`build-essential cmake libfcitx5core-dev file qemu-user-binfmt-hwe e2fsprogs unzip python3 python3-cryptography libsnappy1v5 openssl curl`;语音另需 `libopus0` + `pipewire-bin`(或 `pulseaudio-utils` / `alsa-utils`)。
  - Ubuntu 26.04 的 `qemu-user-static` 是虚包,实际装 `qemu-user-binfmt-hwe`;只有 `/usr/bin/qemu-aarch64`(没有 `-static` 文件名),构建时设 `QEMU_AARCH64=/usr/bin/qemu-aarch64`。
- **构建**:

  ```bash
  git clone https://github.com/zhl-HFUT/vtype-linux.git ~/src/vtype-linux
  cd ~/src/vtype-linux
  git checkout c1cb167
  bash scripts/prepare_ndk.sh
  export ANDROID_NDK_HOME="$PWD/.deps/tools/android-ndk-r27c"
  QEMU_AARCH64=/usr/bin/qemu-aarch64 APPIMAGE_EXTRACT_AND_RUN=1 bash scripts/e2_img.sh
  ./WeTypeIME-Engine-x86_64.AppImage install --user
  ```

  NDK 从 `dl.google.com` **直连**最快;appimagetool 的 runtime 从 GitHub 下需代理。
- **云候选/词库同步/语音**:需手机微信输入法关联(六位码)。先装配对工具,再 pair、enable:

  ```bash
  npm install --prefix ~/.local/share/wetype-ime/tools @mkdir700/wxc@0.1.0
  python3 ~/.local/lib/wetype-ime/arm64/wetype-cloud.py pair --name "Linux 输入法"
  python3 ~/.local/lib/wetype-ime/arm64/wetype-cloud.py enable --timer
  python3 ~/.local/lib/wetype-ime/arm64/wetype-cloud.py status   # paired/cloud_enabled 应为 true
  ```

  云请求要求**直连** `wetype.weixin.qq.com`,不读 `http_proxy`。
- **本地补丁**:微信服务器返回全角标点,已在 `cloud/语音识别.py` 的 `parse_response` 加半角转换;补丁 `~/backup/wetype-migration-2026-12-03/voice-halfwidth.patch`。**更新 vtype 会覆盖此文件**,需重新应用并重建 AppImage。
- **自检**:`python3 scripts/test_bionic_daemon.py --engine-dir ~/.local/lib/wetype-ime/arm64 --idle-seconds 85`。
- 卸载会保留词库和身份;重新 `install` 也不会覆盖已有个人词库。

## 三、个性化配置

| 文件/服务 | 当前设置 |
|---|---|
| `~/.config/fcitx5/profile` | 两个组:`org`(只有 `rime`)/ `wechat`(只有 `wetype-im`);`org` 是第 1 组 |
| `~/.config/fcitx5/conf/wetype.conf` | `AlwaysEnglishPunctuation=True`;`ArrowKeysMoveCursor=True`;`[VoiceInputKey]` 随模式切换(见 §一) |
| `~/.config/fcitx5/conf/vinput.conf` | `[TriggerKey]` 随模式切换(见 §一);`TriggerMode=Both` |
| `vinput-daemon.service` | 未 enable;`input-switch` 会确保它已启动,未启动时由 D-Bus 按需拉起 |
| `~/.local/share/fcitx5/rime/default.custom.yaml` | `Shift_L` / `Shift_R` = `commit_code`;方案选单 = `Control+Alt+space` |
| `~/.local/share/fcitx5/rime/rime_ice.custom.yaml` | 中文默认半角标点(`switches/@1/reset: 1`);万象语法模型参数(见 §四) |
| `~/.local/share/fcitx5/rime/custom_phrase.txt` | 仍是上游示例,未添加个人短语 |
| 云服务 | 已关联手机;`wetype-sync.timer` 每 5 分钟续期 |

微信输入法(`wechat` 组)的按键:

| 功能 | 键 |
|---|---|
| 中英切换 | 轻敲左/右 `Shift`(微信引擎内部切换) |
| 拼音原样上屏 | `Enter` |
| 选词/上屏 | 数字键、空格 |
| 翻页 | `-` / `=`(也支持方向键、PgUp/PgDn) |
| 语音 | 长按右 `Alt`(切到 `wechat` 时),松开上屏;`Esc` 放弃 |
| 标点 | 默认英文标点,无临时切换热键 |

`org` 组使用 rime 自身键位(雾凇拼音),不在上表;其语音走 vinput,长按右 `Alt`(切到 `org` 时)。

与旧 rime/vinput 的差异:

- `Shift` 只切中英,不会把已输入的拼音原样上屏;要原样上屏请按 `Enter`。
- 没有 `Ctrl+Shift+3` 那样的临时标点切换;微信只有 `AlwaysEnglishPunctuation` 开关。
- 语音只支持**长按**,不支持 vinput 的短按开/关、命令面板、语音改选中文本。

## 四、手动输入优化:万象语法模型(2026-12-09)

- **模型**:`~/.local/share/fcitx5/rime/wanxiang-lts-zh-hans.gram`(383,928,364 字节,SHA-256 `9dee9f9135e46dd953cfd4d233d566d839f2447738503d6047211b2313ef8bf6`),来自 GitHub [`amzxyz/RIME-LMDG`](https://github.com/amzxyz/RIME-LMDG) 的 `LTS` 滚动 tag。
- **配置**:`rime_ice.custom.yaml` 里的 `grammar:` 和 `translator/contextual_suggestions` / `translator/max_homophones`;参数取自 rime-ice main 的 `others/recipes/grammar.recipe.yaml`。
- **依赖**:apt 的 `librime-plugin-octagram`(已装);模型**懒加载**,首次长句输入会稍慢。
- **效果**:改善长句候选排序(2026-12-09 实测体感变好);不改任何按键。
- **回滚**:删掉 `grammar:` / `translator/...` 配置和 `.gram` 文件,重新部署;备份在 `~/backup/rime-grammar-2026-12-09/rime_ice.custom.yaml`。
- **跟 main**:`.custom.yaml` 和 `.gram` 不会被上游覆盖;若上游 grammar recipe 参数变化,手动同步。

## 五、跟 main 的更新记录(2026-12-09)

- 本机装的是 2026-10-13 的 main 快照;2026-12-09 一次性对齐到 main `31ab2d1`(2026-12-08)。
- 实际有差异并被覆盖的只有 7 个文件:`cn_dicts/base.dict.yaml`、`cn_dicts/ext.dict.yaml`、`cn_dicts/tencent.dict.yaml`、`en_dicts/en.dict.yaml`、`en_dicts/en_ext.dict.yaml`、`lua/number_translator.lua`、`lua/select_character.lua`。
- `default.yaml`、`rime_ice.schema.yaml`、`melt_eng.*`、`radical_pinyin.*`、`symbols_*`、`t9`、各双拼 schema 与 main 一致,未动。
- 本地保留:`rime_ice.dict.yaml`(THUOCL 导入)、`custom_phrase.txt`、所有 `*.custom.yaml`、`wanxiang-lts-zh-hans.gram`、`rime_ice.userdb/`、`installation.yaml`、`user.yaml`。
- 同时把 `Shift_L: commit_code` 显式写进 `default.custom.yaml`,和 `Shift_R` 一起锁定;这是跟 main 后唯一需要防上游默认值变化的键。
- 冻结边界:只锁你特意改过的键——左右 `Shift`、`Control+Alt+space`、语音键(当前输入法右 `Alt`,非当前侧 `Ctrl+Alt+Shift+V`)、中文默认半角标点;其他上游默认键随 main,不做快照或冒烟检查。
- 更新触发了词库重建;`cn_dicts/41448` 大字表未启用,约 2007 条生僻字地名/人名条目被跳过(`Encode failure`),不影响日常输入。需要这些词时再启用大字表。
- 本次为一次性手动更新,未建自动脚本;下次跟 main 时只覆盖上游文件,保留上面列出的本地文件。备份在 `~/backup/rime-main-2026-12-09/`(不含 `build/` 与 `sync/`)。

## 六、问题记录

### 2026-12-19:vinput 语音松开右 Alt 后延迟约 8 秒上屏

- **现象**:`org` 组下长按右 `Alt` 语音输入,识别文字已实时出现,但松开后约 8 秒才上屏。
- **根因**:vinput 的 WeType provider(`~/.local/share/vinput/providers/wetype/streaming`)结束轮询时等响应 `field 14`(润色文本)非空;2026-12-19 00:15 起微信 4548 接口不再返回 `field 14`,只用 `field 5 = 1` 标记结束,导致每次耗满 `VINPUT_ASR_FINISH_GRACE_SECS=5`(加 VAD 等体感约 8 秒)。
- **排除本地更新**:`vinput-daemon` 二进制(2026-10-14)、provider、配置与设备身份(2026-10-27)均未变;日志显示 12-01~12-18 正常(0.3~1.2s),12-19 00:15 起突变 5001~5003ms。
- **修复**:`voice()` 改为返回 `(text, int(reply.get(5, 0)) == 1)`;结束判定改为 `if end and ended: polished = raw or text`。实测 `final` 从 5002ms 降到 168~247ms。原文件备份为同目录 `streaming.bak-20261219-before-final-fix`。
- **排查入口**:`journalctl --user -u vinput-daemon | grep 'command streaming stderr'`,看 `[wetype] ... polls=77 final=5002ms` 即命中。
- **注意**:provider 升级或重装会覆盖此修复,需复查。
