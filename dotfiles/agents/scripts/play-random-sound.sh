#!/usr/bin/env bash
# Claude Code 随机语音提示音 —— Linux 版
# 移植自 Windows 的 play-random-sound.ps1(System.Media.SoundPlayer → pw-play/aplay)
# 用法: play-random-sound.sh {notification|stop}
#
# 音频目录: ~/.claude/sounds/<type>/*.wav(可用 CLAUDE_SOUND_DIR 覆盖)
# 总开关与音量: ai-notify off 或 volume=mute 时静默退出；low/mid/high 对应流音量 20%/50%/100%

set -u

AI_NOTIFY_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/ai-notify"
AI_NOTIFY_STATE_FILE="$AI_NOTIFY_DIR/state"
AI_NOTIFY_VOLUME_FILE="$AI_NOTIFY_DIR/volume"
if [ -r "$AI_NOTIFY_STATE_FILE" ] && [ "$(tr -d '[:space:]' < "$AI_NOTIFY_STATE_FILE" 2>/dev/null)" = "off" ]; then
    exit 0
fi

volume_level=high
if [ -r "$AI_NOTIFY_VOLUME_FILE" ]; then
    volume_level="$(tr -d '[:space:]' < "$AI_NOTIFY_VOLUME_FILE" 2>/dev/null)"
fi
case "$volume_level" in
    mute) exit 0 ;;
    low) volume=0.20 ;;
    mid) volume=0.50 ;;
    high) volume=1.00 ;;
    *) volume=1.00 ;;
esac

SOUND_DIR="${CLAUDE_SOUND_DIR:-$HOME/.claude/sounds}"
TYPE="${1:-notification}"
DIR="$SOUND_DIR/$TYPE"

# 目录不存在或无 wav → 静默退出,不打扰会话(ps1 也是静默失败)
[ -d "$DIR" ] || exit 0

shopt -s nullglob
files=("$DIR"/*.wav)
[ "${#files[@]}" -gt 0 ] || exit 0

file="${files[RANDOM % ${#files[@]}]}"

# 优先 PipeWire,回退 ALSA；音量仅作用于本次播放流，不改系统音量
if command -v pw-play >/dev/null 2>&1; then
    # 后台播放后立即返回,避免阻塞 hook
    pw-play --volume "$volume" "$file" >/dev/null 2>&1 &
    exit 0
elif command -v aplay >/dev/null 2>&1; then
    aplay -q "$file" >/dev/null 2>&1 &
    exit 0
fi

exit 0
