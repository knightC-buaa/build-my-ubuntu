# 语音助手:Newelle + 本地 Ollama

> **状态:已卸载(2026-11-16)。** 本文是 Newelle 语音助手主题的**执行记录** —— 选型、安装、权限、配置、唤醒词变体与回滚。
> 原状态:已配置并实测(2026-10-19)。因使用体验差、长期闲置,已连同 Ollama、Vosk 模型与 Flatpak 运行时全部清理,见 §九。
> **装了哪些包、版本号、来源**归 [2-install-software.md](2-install-software.md)(SSOT);本文只记录 Newelle 主题的细节。
> **配置现状**以 `flatpak run --command=gsettings io.github.qwersyk.Newelle ...` 的实际值为准。

---

## 一、选型与结论

| 项 | 决定 | 原因 |
|---|---|---|
| 应用 | **Newelle 1.6.0**(Flathub `io.github.qwersyk.Newelle`) | 官方主渠道是 Flatpak;自带语音对话、命令执行、文件权限、MCP |
| 模型后端 | **Ollama 0.40.6** + **Qwen3.5 4B Q4_K_M** | 3.3 GB,100% 驻留 RTX 3060 Ti 8G;9B 为 6.55 GB(含 0.92 GB 视觉模块),8G 显存下会挤 |
| 主语音识别 | **Vosk 大模型** `vosk-model-cn-0.22`(解压 2.0 GB) | 中文识别明显好于 small 版;同一测试音频「开会」识别正确 |
| 唤醒词识别 | **Vosk 小模型** `vosk-model-small-cn-0.22`(66 MB) | 常驻监听,CPU 占用低;但准确率有限,需按实测误识别补充变体(见 §五) |
| 语音合成 | **Edge TTS** `zh-CN-XiaoxiaoNeural` | 中文自然;需联网(经 FlClash 代理) |
| 唤醒词 | `沙师弟,沙 师弟,沙师 弟,沙 师 弟,啥师弟,啥 师弟` | 说唤醒词后弹出语音条;`Ctrl+G` 仍可手动录音 |

## 二、安装步骤(可复现)

1. **flatpak**:`pkexec apt-get install -y flatpak`(1.16.6-1,Ubuntu 源)。
2. **Flathub(用户级)**:`flatpak remote-add --if-not-exists --user flathub https://dl.flathub.org/repo/flathub.flatpakrepo`。
3. **Newelle**:
   ```
   flatpak install --user -y --no-static-deltas flathub io.github.qwersyk.Newelle
   ```
   - 应用下载 337 MB,加 GNOME 50 运行时约 3 GB 安装体积。
   - **坑**:默认的静态增量直连 Fastly 时只有约 27 KB/s、预计近 1 小时;`--no-static-deltas` 改走单对象后约 400 KB/s 完成。
4. **Ollama(官方 tarball,非 apt)**:
   - GitHub Releases 直连走不通;用 `gh-proxy.com` 加速下载 `ollama-linux-amd64.tar.zst`(1.44 GB),SHA-256 与官方 `sha256sum.txt` 核对一致。
   - 解压到 `/usr/local`,建系统用户 `ollama`(加入 `render`/`video`),systemd 服务 `ollama.service`(`ExecStart=/usr/local/bin/ollama serve`,用户 `ollama`)。
   - 模型:`ollama pull qwen3.5:4b-q4_K_M`(3.3 GB,registry.ollama.ai 直连约 5–30 MB/s)。
5. **Vosk 模型**:官方 `alphacephei.com` 下载。小模型 42 MB 直连/代理均可;大模型 1.36 GB 单连接仅 20–130 KB/s,用 `aria2c -x16 -s16` 多连接约 2 MB/s,解压后 2.0 GB。
   位置:`~/文档/Newelle/models/vosk-model-{small-,}cn-0.22/`。

## 三、Flatpak 权限(必须)

```bash
flatpak override --user \
  --filesystem=home \
  --socket=x11 \
  --talk-name=org.freedesktop.Flatpak \
  --env=HTTP_PROXY=http://127.0.0.1:7890 \
  --env=HTTPS_PROXY=http://127.0.0.1:7890 \
  --env=NO_PROXY=localhost,127.0.0.1,::1 \
  io.github.qwersyk.Newelle
```

| 权限 | 作用 | 风险 |
|---|---|---|
| `--filesystem=home` | 让 Newelle 的文件工具读写 `/home/archer`(笔记、模型) | 可读全部家目录 |
| `--socket=x11` | 语音条(Voice Mode)定位所需;GNOME Wayland 不支持 layer-shell,应用只有 `fallback-x11` 时无法定位并弹「X11 access needed」对话框 | 应用可访问 X11;主窗口仍优先走 Wayland |
| `--talk-name=org.freedesktop.Flatpak` | 允许 `flatpak-spawn --host` 在宿主机执行命令 | **高**:等价于给应用宿主命令执行能力;Newelle 自己的权限层默认仍为「询问」,危险命令内置阻断 |
| 代理环境变量 | Edge TTS、pip 需要;`NO_PROXY` 保护 localhost 的 Ollama | 仅本机回环代理 |

> **坑**:Flatpak 会继承/转发 `ALL_PROXY=socks://127.0.0.1:7890`,而 Ollama 的 Python 客户端(httpx)**不认 `socks://`**,导致模型客户端初始化失败。必须:
> ```bash
> flatpak override --user --unset-env=ALL_PROXY --unset-env=all_proxy io.github.qwersyk.Newelle
> ```

## 四、Newelle 配置(用 gsettings 直接写入)

配置都在应用的 dconf 里,用 `flatpak run --command=gsettings io.github.qwersyk.Newelle ...` 读写:

| 键 | 值 |
|---|---|
| `language-model` | `ollama` |
| `llm-settings` | `{"ollama":{"endpoint":"http://127.0.0.1:11434","model":"qwen3.5:4b-q4_K_M","thinking":false,"native_tool_calling":true,"serve":false,"streaming":true}}` |
| `stt-engine` / `stt-settings` | `vosk` / 大模型路径 |
| `secondary-stt-on` / `secondary-stt-engine` / `stt-secondary-settings` | `true` / `vosk` / 小模型路径 |
| `wakeword-on` / `wakeword-mode` / `wakeword` | `true` / `secondary-stt` / `沙师弟,沙 师弟,沙师 弟,沙 师 弟,啥师弟,啥 师弟` |
| `tts-on` / `tts` / `tts-voice` | `true` / `edge_tts` / `{"edge_tts":{"voice":"zh-CN-XiaoxiaoNeural","pitch":0.0}}` |
| `path` | `/home/archer/文档/Newelle/notes` |
| `file-permissions` | 笔记目录 `read/write=allow`;其余 `read=allow, write=ask` |
| `default-risk-level` | `ask`(未知命令询问;`ls/cat/grep` 等内置安全命令自动放行;`rm -rf`/`mkfs`/`dd` 等直接阻断) |

运行时依赖装在应用的私有 pip 目录(`~/.var/app/io.github.qwersyk.Newelle/config/pip`):`vosk`、`edge-tts`、`ollama`。安装方式与应用内「下载依赖」一致:
```bash
flatpak run --command=sh io.github.qwersyk.Newelle -c '
  python3 -c "import urllib.request; urllib.request.urlretrieve(\"https://bootstrap.pypa.io/get-pip.py\",\"get-pip.py\")"
  python3 get-pip.py --user && rm get-pip.py
  python3 -m pip install --target "$XDG_CONFIG_HOME/pip" vosk edge-tts ollama'
```

## 五、唤醒词变体(小模型的准确率问题)

小模型对同一句话的转写会随音色/口音变化。合成音色实测「沙师弟」被转成:

| 音色 | 转写 |
|---|---|
| 晓晓 / 晓伊 | `沙 师弟` |
| 云希 | `啥 点` |
| 云健 | `上 点` |
| 云扬 | `沙石 的` |
| 东北小北 | `杀 实地` |
| 陕西小妮 | `傻事 的` |

Newelle 的匹配规则是 **`配置词 in 转写结果`(子串匹配)**,所以要把实际转写到的写法加进 `wakeword`。

采集你自己的变体:

1. 先配一个词并重启 Newelle;
2. 说几遍唤醒词;
3. 在启动日志里找 `WakewordDetector: secondary transcription = '...'`(**每条语音都会打印,无论是否命中**);
4. 把实际出现的写法加入 `wakeword`(逗号分隔),重启后再测。

> 短而宽泛的误识别(如 `上 点`、`啥 点`)不要加入——它们会作为子串在日常说话中误触发。只加入足够接近完整唤醒词的变体。

## 六、坑:唤醒词必须用**小模型**

Vosk 处理器每次 `recognize_file()` 都会重新 `Model(path)`(上游 1.6.0 行为)。实测:

| 模型 | 单次加载 | 内存峰值 |
|---|---|---|
| 小模型 66 MB | 0.19 s | 149 MB |
| 大模型 2.0 GB | 4.57 s | 5021 MB |

`stt-secondary-settings` 若误指向大模型,每句唤醒词都要 4.5 s 加载;而语音条打开后只等 **3 秒**要求唤醒监听释放麦克风,会报 `Microphone is still busy`。所以大模型只用于 `stt-settings`(主识别),唤醒词用 `stt-secondary-settings` 指向小模型。

> 外部用 gsettings 改完 `wakeword` 等设置后,应用不会立即重载监听器;需重启 Newelle。

## 七、实测

| 项 | 结果 |
|---|---|
| Ollama GPU | `ollama ps` 显示 **100% GPU**;模型 3.1 GB,上下文 4096;占用显存约 4.8 GB(含桌面) |
| 生成速度 | 9 token / 0.09 s ≈ **100 tok/s**;中文回答正常 |
| 功耗(GPU) | 模型卸载后约 **22 W**;驻留空闲约 **53 W**(+31 W);推理瞬间更高 |
| Vosk 小模型 | 唤醒词「沙师弟」实测转写为 `沙 师弟`(加入变体后命中);「记」→「系」、「开会」→「才会」 |
| Vosk 大模型 | 同一音频:「你好 助手 请 帮 我 寄 一 条 笔记 明天 上午 十点 开会」,仅「记→寄」同音错;「沙师弟」可正确转写 |
| Edge TTS | 4.85 s 中文音频正常生成;语音条问答端到端有语音播报(`ffplay -i pipe:0` 实际播放) |
| 语音条(Voice Mode) | 加 `--socket=x11` 后正常定位,不再弹「X11 access needed」;唤醒后能接管麦克风,无 `Microphone is still busy` |
| 沙盒宿主命令 | `flatpak-spawn --host echo` 返回 `HOST_OK` |
| 沙盒访问 Ollama | `127.0.0.1:11434` 返回 `{"version":"0.40.6"}` |
| 端到端延迟(2026-10-19 主观评价) | 唤醒约 **2 s**;语音转写 + 思考约 **5 s**。主因:Vosk 每次识别都重新加载 2 GB 大模型(实测 4.57 s),不是网络或 LLM 慢 |
| 总体评价 | 用户认为「拉完了」:非用户友好型,需要大量自行配置调试;已移除登录自启 |

> 启动日志里的 `LlamaCPPHandler.get_models() takes from 1 to 2 positional arguments but 3 were given` 是上游 1.6.0 遍历本地模型时的无害 bug,不影响 Ollama。

## 八、使用与回滚

- 启动:`flatpak run io.github.qwersyk.Newelle`(或从应用菜单打开)。唤醒词仅在应用运行时生效。
- 手动录音:`Ctrl+G`;语音模式:`Ctrl+I`。
- 笔记默认目录:`~/文档/Newelle/notes/`。
- Ollama 默认 5 分钟无请求后卸载模型(你选的默认值),下次请求会有约 1–2 s 加载。
- **登录自启已移除**(2026-10-19,按你的评价:配置调试成本高、唤醒约 2 s、转写+思考约 5 s)。原文件:`~/.config/autostart/io.github.qwersyk.Newelle.desktop`,命令 `flatpak run io.github.qwersyk.Newelle --mini`,延迟 5 秒。需要恢复时按原内容重建即可。
- **未做**:GNOME 全局快捷键。需要的话可以再加(`--voice` 参数已确认存在)。
- 只撤销 x11 权限:`flatpak override --user --nosocket=x11 io.github.qwersyk.Newelle`(语音条会重新弹「X11 access needed」)。
- 回滚:
  ```bash
  rm -f ~/.config/autostart/io.github.qwersyk.Newelle.desktop
  flatpak uninstall --user io.github.qwersyk.Newelle
  pkexec systemctl disable --now ollama
  pkexec rm /etc/systemd/system/ollama.service
  pkexec rm -rf /usr/local/lib/ollama /usr/local/bin/ollama
  # 注意:最后一行会删掉笔记和模型;执行前先备份 ~/文档/Newelle/notes
  rm -rf ~/.var/app/io.github.qwersyk.Newelle ~/文档/Newelle
  ```

## 九、卸载(2026-11-16)

按「应用 + 依赖全部清理」执行,共释放约 **11 GB**:

| 清理项 | 内容 | 位置 |
|---|---|---|
| Newelle | Flatpak 应用 + Locale + 应用数据/私有 pip | `~/.var/app/io.github.qwersyk.Newelle` |
| Flatpak 运行时 | GNOME 50、Mesa、NVIDIA VAAPI、codecs、Yaru(均为 Newelle 独占) | `~/.local/share/flatpak` |
| Flatpak 覆盖 | `flatpak override` 权限配置 | `~/.local/share/flatpak/overrides/` |
| Vosk 模型 | 大/小中文模型 + 测试音频 | `~/文档/Newelle` |
| Ollama | systemd 服务、二进制、CUDA 库、模型、`ollama` 用户/组 | `/etc/systemd/system/ollama.service`、`/usr/local/{bin,lib}/ollama`、`/usr/share/ollama` |

执行命令(留档):

```bash
flatpak uninstall --user -y io.github.qwersyk.Newelle
flatpak uninstall --user --unused -y
rm -rf ~/.var/app/io.github.qwersyk.Newelle ~/文档/Newelle
pkexec bash -c 'systemctl disable --now ollama
  rm -f /etc/systemd/system/ollama.service && systemctl daemon-reload
  rm -rf /usr/local/lib/ollama /usr/local/bin/ollama /usr/share/ollama
  userdel ollama; groupdel ollama'
```

- **保留**:Flatpak 本体 + flathub 源(系统已无其他 Flatpak 应用,按用户选择保留,便于日后使用)。
- 语音输入改用 [11-voice-input.md](11-voice-input.md) 的 fcitx5-vinput,不受影响。
