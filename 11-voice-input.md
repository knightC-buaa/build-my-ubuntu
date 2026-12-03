# 输入法:微信拼音(vtype-linux)

> **当前状态(2026-12-03):** 唯一输入法是 **微信拼音**(Fcitx5 + vtype-linux 第三方移植);rime 仍安装但不在输入法组;fcitx5-vinput 已停用。装了什么见 [02-install-software.md](02-install-software.md) §四。
>
> 本文只保留三块:**回退、安装注意、个性化配置**。

## 一、回退到原输入法(rime)

一键回退:

```bash
bash ~/backup/wetype-migration-2026-12-03/rollback.sh
```

脚本会:退出 fcitx5 → 恢复只含 rime 的 profile → `AppImage uninstall --user` → 启动 fcitx5。

手动等效:

```bash
fcitx5-remote -e
cp ~/backup/wetype-migration-2026-12-03/fcitx5-config/profile ~/.config/fcitx5/profile
cd ~/src/vtype-linux
./WeTypeIME-Engine-x86_64.AppImage uninstall --user
setsid -f fcitx5 -d
fcitx5-remote -n        # 应输出 rime
```

- 恢复旧语音插件 vinput:`systemctl --user enable --now vinput-daemon.service`(会占用右 Alt;回退后微信拼音已卸载,不冲突)。
- 彻底清理(不可恢复):`rm -rf ~/.local/{lib,share,state}/wetype-ime ~/.config/wetype-ime ~/.config/fcitx5/conf/wetype.conf`。
- rime 的数据 `~/.local/share/fcitx5/rime/` 全程未动。

## 二、安装注意事项

- **来源**:GitHub [`zhl-HFUT/vtype-linux`](https://github.com/zhl-HFUT/vtype-linux),第三方移植,**非腾讯官方**;本机源码与 AppImage 在 `~/src/vtype-linux`,commit `c1cb167`。
- **组成**:微信输入法 3.5.4 APK(官方服务器下载、SHA-256 校验)+ 本机打补丁的 ARM64 引擎,经 `qemu-aarch64` 跑在 x86_64;`install --user` 落到 `~/.local/lib/wetype-ime/arm64/`(190 MB)。
- **依赖**:`build-essential cmake libfcitx5core-dev file qemu-user-binfmt-hwe e2fsprogs unzip python3 python3-cryptography libsnappy1v5 openssl curl`;语音另需 `libopus0` + `pipewire-bin`(或 `pulseaudio-utils` / `alsa-utils`)。
  - Ubuntu 26.04 的 `qemu-user-static` 是虚包,实际装 `qemu-user-binfmt-hwe`;只有 `/usr/bin/qemu-aarch64`(没有 `-static` 文件名),构建时设 `QEMU_AARCH64=/usr/bin/qemu-aarch64`。
- **构建**:

  ```bash
  cd ~/src/vtype-linux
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
| `~/.config/fcitx5/profile` | 组内只有 `wetype-im`;`DefaultIM=wetype-im`。rime 安装但不在组里 |
| `~/.config/fcitx5/conf/wetype.conf` | `AlwaysEnglishPunctuation=True`;`ArrowKeysMoveCursor=True`;`[VoiceInputKey] 0=Alt_R` |
| `vinput-daemon.service` | 已 `disable --now`(避免和微信语音抢右 Alt) |
| 云服务 | 已关联手机;`wetype-sync.timer` 每 5 分钟续期 |

当前按键:

| 功能 | 键 |
|---|---|
| 中英切换 | 轻敲左/右 `Shift`(微信引擎内部切换) |
| 拼音原样上屏 | `Enter` |
| 选词/上屏 | 数字键、空格 |
| 翻页 | `-` / `=`(也支持方向键、PgUp/PgDn) |
| 语音 | 长按右 `Alt`,松开上屏;`Esc` 放弃 |
| 标点 | 默认英文标点,无临时切换热键 |

与旧 rime/vinput 的差异:

- `Shift` 只切中英,不会把已输入的拼音原样上屏;要原样上屏请按 `Enter`。
- 没有 `Ctrl+Shift+3` 那样的临时标点切换;微信只有 `AlwaysEnglishPunctuation` 开关。
- 语音只支持**长按**,不支持 vinput 的短按开/关、命令面板、语音改选中文本。
