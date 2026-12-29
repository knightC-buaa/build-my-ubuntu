#!/usr/bin/env bash
# Claude Code 随机语音提示音 —— Linux 版
# 移植自 Windows 的 play-random-sound.ps1(System.Media.SoundPlayer → pw-play/aplay)
# 用法: play-random-sound.sh {notification|stop}
#
# 音频目录: ~/.claude/sounds/<type>/*.wav(可用 CLAUDE_SOUND_DIR 覆盖)
# 总开关: ai-notify off 时静默退出

set -u

AI_NOTIFY_STATE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/ai-notify/state"
if [ -r "$AI_NOTIFY_STATE_FILE" ] && [ "$(tr -d '[:space:]' < "$AI_NOTIFY_STATE_FILE" 2>/dev/null)" = "off" ]; then
    exit 0
fi

SOUND_DIR="${CLAUDE_SOUND_DIR:-$HOME/.claude/sounds}"
TYPE="${1:-notification}"
DIR="$SOUND_DIR/$TYPE"

# 目录不存在或无 wav → 静默退出,不打扰会话(ps1 也是静默失败)
[ -d "$DIR" ] || exit 0

shopt -s nullglob
files=("$DIR"/*.wav)
[ "${#files[@]}" -gt 0 ] || exit 0

file="${files[RANDOM % ${#files[@]}]}"

# 优先 PipeWire,回退 ALSA
if command -v pw-play >/dev/null 2>&1; then
    player=pw-play
elif command -v aplay >/dev/null 2>&1; then
    player=aplay
else
    exit 0
fi

# 后台播放后立即返回,避免阻塞 hook
"$player" "$file" >/dev/null 2>&1 &
exit 0
