#!/usr/bin/env python3
# Claude Code Stop/UserPromptSubmit hook：每次回复结束后重新开始倒计时，
# 倒计时结束仍未收到新提问时，随机播放一条语音提醒，提示尽快提问以续上 prompt cache。
# 用法: cache-ttl-reminder.py [start|cancel|prepare]   (默认 start)
#
# 语音由 DeepSeek TTS 合成（https://api-docs.deepseek.com/zh-cn/guides/tts/），
# 合成结果缓存在 SOUND_DIR（每条文本只合成一次）；只有文件缺失时才会重新调用 TTS。
# 修改 PHRASES 后执行一次 `cache-ttl-reminder.py prepare` 预生成新语音。
# 总开关：ai-notify off 或 volume=mute 时不再启动倒计时，到点也不会播放；
# volume=low/mid/high 分别以 20%/50%/100% 流音量播放（不改系统音量）。
#
# 可调参数：
#   CACHE_TTL_REMINDER_DELAY_SECS  倒计时秒数，默认 420（7 分钟）
#   CACHE_TTL_REMINDER_PID_FILE    倒计时 PID 文件路径，默认
#                                  ${XDG_RUNTIME_DIR:-/tmp}/claude-cache-ttl-reminder.pid；
#                                  多客户端共用本脚本时各自设置独立路径，避免 start/cancel 互相取消

import hashlib
import json
import os
import random
import shutil
import signal
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

DELAY_SECS = int(os.environ.get("CACHE_TTL_REMINDER_DELAY_SECS", "420"))
SOUND_DIR = Path.home() / ".claude" / "sounds" / "cache-expire"
PID_FILE = Path(
    os.environ.get(
        "CACHE_TTL_REMINDER_PID_FILE",
        str(Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "claude-cache-ttl-reminder.pid"),
    )
)
TTS_URL = "https://api.deepseek.com/v1/tools/tts"
DEEPSEEK_KEY_HELPER = Path.home() / ".claude" / "scripts" / "deepseek-key"
AI_NOTIFY_STATE_FILE = (
    Path(os.environ.get("XDG_STATE_HOME", str(Path.home() / ".local" / "state")))
    / "ai-notify"
    / "state"
)
AI_NOTIFY_VOLUME_FILE = AI_NOTIFY_STATE_FILE.with_name("volume")
VOLUME_LEVELS = {"mute": 0.0, "low": 0.2, "mid": 0.5, "high": 1.0}

# 每项为 (音色, 播报文本)；音色可选 stella（女声）或 tide（男声）
PHRASES = [
    ("stella", "主人,已经七分钟了,快把缓存续上吧"),
    ("stella", "生产队的驴都不敢这么歇,缓存过期啦"),
    ("stella", "宝宝,七分钟了哟"),
    ("stella", "七分钟到,缓存快要失效咯,抛个问题留住他"),
]


def sound_file_for(voice_id: str, text: str) -> Path:
    """按「音色 + 文本」哈希命名：任一变化都会得到新文件名并重新合成，没变则复用缓存。"""
    digest = hashlib.md5(f"{voice_id}\t{text}".encode()).hexdigest()[:8]
    return SOUND_DIR / f"reminder-{digest}.wav"


def synthesize(voice_id: str, text: str, file: Path) -> bool:
    """调用 DeepSeek TTS 合成一条语音，原子写入 file；失败返回 False。"""
    try:
        api_key = subprocess.run(
            [str(DEEPSEEK_KEY_HELPER)], capture_output=True, text=True, check=True
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return False
    if not api_key:
        return False
    body = json.dumps({"text": text, "voice_id": voice_id, "format": "wav"}).encode()
    request = urllib.request.Request(
        TTS_URL,
        data=body,
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
        },
        method="POST",
    )
    tmp = file.with_name(file.name + ".tmp")
    try:
        SOUND_DIR.mkdir(parents=True, exist_ok=True)
        with urllib.request.urlopen(request, timeout=20) as response:
            tmp.write_bytes(response.read())
        tmp.replace(file)
    except (OSError, urllib.error.URLError):
        tmp.unlink(missing_ok=True)
        return False
    return True


def ensure_sounds() -> None:
    """只补生成缺失的语音，并清理已不在 PHRASES 中的旧缓存文件。"""
    SOUND_DIR.mkdir(parents=True, exist_ok=True)
    expected_names = set()
    for voice_id, text in PHRASES:
        file = sound_file_for(voice_id, text)
        expected_names.add(file.name)
        if not file.is_file() or file.stat().st_size == 0:
            synthesize(voice_id, text, file)
    for file in SOUND_DIR.glob("reminder-*.wav"):
        if file.name not in expected_names:
            file.unlink(missing_ok=True)


def notify_volume_level() -> str:
    """读取 ai-notify 音量档位；文件缺失或非法值按 high 处理。"""
    try:
        level = AI_NOTIFY_VOLUME_FILE.read_text().strip().lower()
    except OSError:
        return "high"
    return level if level in VOLUME_LEVELS else "high"


def play_audio(file: Path) -> None:
    volume = VOLUME_LEVELS[notify_volume_level()]
    if volume <= 0:
        return
    if shutil.which("pw-play"):
        command = ["pw-play", "--volume", f"{volume:.2f}", str(file)]
    elif shutil.which("aplay"):
        command = ["aplay", "-q", str(file)]
    else:
        return
    subprocess.run(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


def notifications_disabled() -> bool:
    """总开关 ai-notify off 或音量档位为 mute 时返回 True（状态文件缺失视为开启）。"""
    try:
        if AI_NOTIFY_STATE_FILE.read_text().strip() == "off":
            return True
    except OSError:
        pass
    return notify_volume_level() == "mute"


def fire() -> None:
    """倒计时到点：从缓存中随机挑一条语音播放。"""
    try:
        if notifications_disabled():
            return
        ensure_sounds()
        files = [sound_file_for(voice_id, text) for voice_id, text in PHRASES]
        files = [f for f in files if f.is_file() and f.stat().st_size > 0]
        if files:
            play_audio(random.choice(files))
    finally:
        PID_FILE.unlink(missing_ok=True)


def cancel_timer() -> None:
    """取消上一次留下的倒计时（杀整个进程组，连同其中的 sleep）。"""
    try:
        old_pid = int(PID_FILE.read_text().strip())
    except (OSError, ValueError):
        PID_FILE.unlink(missing_ok=True)
        return
    for kill in (os.killpg, os.kill):
        try:
            kill(old_pid, signal.SIGTERM)
            break
        except OSError:
            continue
    PID_FILE.unlink(missing_ok=True)


def start_timer() -> None:
    cancel_timer()
    if notifications_disabled():
        return
    # 在独立会话里跑倒计时，hook 进程返回后仍在后台存活
    process = subprocess.Popen(
        [sys.executable, str(Path(__file__).resolve()), "--wait", str(DELAY_SECS)],
        start_new_session=True,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    PID_FILE.write_text(str(process.pid))


def main() -> int:
    action = sys.argv[1] if len(sys.argv) > 1 else "start"
    if action == "prepare":
        ensure_sounds()
    elif action == "cancel":
        cancel_timer()
    elif action == "start":
        start_timer()
    elif action == "--wait":
        time.sleep(float(sys.argv[2]))
        fire()
    return 0


if __name__ == "__main__":
    sys.exit(main())
