#!/usr/bin/env bash
# 跨工具共享 Stop hook：
# 1. 过滤 terminationReason == USER_CANCELED（如宿主提供该字段）
# 2. 播放随机提示音（stop 音频目录）
# 3. 启动缓存倒计时，PID 文件按 client 隔离
#
# 用法: agent-stop-hook.sh <client-id> [--json]

set -u

client="${1:-claude}"
json_out=false
for arg in "$@"; do
    case "$arg" in
        --json) json_out=true ;;
    esac
done

payload=$(cat 2>/dev/null || true)
reason=$(printf '%s' "$payload" | /usr/bin/jq -r '.terminationReason // empty' 2>/dev/null || true)

if [ "$reason" != "USER_CANCELED" ]; then
    scripts_dir=$(cd "$(dirname "$0")" && pwd)
    if [ -x "$scripts_dir/play-random-sound.sh" ]; then
        /usr/bin/bash "$scripts_dir/play-random-sound.sh" stop >/dev/null 2>&1 || true
    fi
    if [ -f "$scripts_dir/cache-ttl-reminder.py" ]; then
        CACHE_TTL_REMINDER_PID_FILE="${XDG_RUNTIME_DIR:-/tmp}/${client}-cache-ttl-reminder.pid" \
            /usr/bin/python3 "$scripts_dir/cache-ttl-reminder.py" start >/dev/null 2>&1 || true
    fi
fi

if [ "$json_out" = true ]; then
    printf '{}\n'
fi
exit 0
