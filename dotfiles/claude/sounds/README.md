# Claude Code 随机语音提示音

给 Claude Code 的 Notification / Stop 事件加上俏皮女声随机语音提示，不用死盯屏幕等它停下来。

## 目录结构

```
custom-claude-sounds/
├── play-random-sound.ps1    # 随机播放脚本（PowerShell）
├── notification/            # 8 条"请求指示"语音（Claude 需要你输入时触发）
│   ├── 01.wav ~ 08.wav
└── stop/                    # 8 条"任务完成"语音（Claude 干完活停下来时触发）
    └── 01.wav ~ 08.wav
```

├── notification\               8 条"请求指示"语音
│   ├── 01.wav  主人，请求下一步指示~
│   ├── 02.wav  咚咚咚，下一步我们干什么呀？
│   ├── 03.wav  主人主人，这里需要你拍板！
│   ├── 04.wav  主人在吗？需要你确认一下~
│   ├── 05.wav  卡壳啦卡壳啦，快来帮帮我！
│   ├── 06.wav  这里有个选择，主人你来定~
│   ├── 07.wav  报告主人，前方需要你的指示！
│   └── 08.wav  主人主人，听得到吗？需要你~
└── stop\                       8 条"任务完成"语音
    ├── 01.wav  主人，我活儿干完啦~
    ├── 02.wav  任务完成！等你发新指令哦~
    ├── 03.wav  搞定啦！接下来做什么？
    ├── 04.wav  全部搞定啦主人，快来验收~
    ├── 05.wav  任务圆满完成！等你吩咐~
    ├── 06.wav  干完啦干完啦！主人快夸夸我~
    ├── 07.wav  报告，任务已完成，请指示下一步~
    └── 08.wav  收工！接下来做什么呀主人？


## 两个事件的区别

| 事件 | 触发时机 | 对应目录 |
|------|----------|----------|
| `Notification` | 执行中途需要你确认、授权、回答问题时 | `notification/` |
| `Stop` | 整个任务完成，进入空闲等下一条指令时 | `stop/` |

## 配置方法

在 `~/.claude/settings.json` 的 `hooks` 中添加：

```json
{
  "hooks": {
    "Notification": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "powershell -ExecutionPolicy Bypass -File \"D:\\Users-Administrator\\Documents\\00---code\\doubao\\custom-claude-sounds\\play-random-sound.ps1\" -Type notification",
            "async": true
          }
        ]
      }
    ],
    "Stop": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "powershell -ExecutionPolicy Bypass -File \"D:\\Users-Administrator\\Documents\\00---code\\doubao\\custom-claude-sounds\\play-random-sound.ps1\" -Type stop",
            "async": true
          }
        ]
      }
    ]
  }
}
```

> `async: true` 表示后台播放，不会阻塞 Claude 的输入提示符。

改完配置后**重启 Claude Code 会话**生效。

## 手动测试

```powershell
# 测试请求指示语音
powershell -ExecutionPolicy Bypass -File "play-random-sound.ps1" -Type notification

# 测试任务完成语音
powershell -ExecutionPolicy Bypass -File "play-random-sound.ps1" -Type stop
```

## 添加/替换自定义语音

1. 把 wav 文件（PCM 编码）放进对应目录，文件名随意（只要是 `.wav` 后缀）
2. 脚本会自动扫描目录下所有 wav，随机选一条播放
3. 注意：必须是标准 PCM 编码的 wav，否则 `SoundPlayer` 播不了

## 播放原理

- 使用 Windows 内置的 `System.Media.SoundPlayer`
- 零额外依赖、纯后台、无窗口弹出
- 启动快，hook 触发几乎无延迟

## 故障排查

**没声音？**
1. 先手动跑脚本测试，看是否报错
2. 确认系统音量没静音
3. 用系统自带 wav 测试播放器是否正常：
   ```powershell
   powershell -c "(New-Object System.Media.SoundPlayer 'C:\Windows\Media\Windows Notify System Generic.wav').PlaySync()"
   ```
4. 如果系统的有声但我们的没声，说明 wav 文件格式有问题，需重新转成标准 PCM 编码
