#!/usr/bin/env bash
# 跨工具共享新一轮提问 hook：取消当前 client 的缓存倒计时。
# - Claude UserPromptSubmit：无 invocationNum 字段，直接取消
# - Antigravity PreInvocation：仅在 invocationNum == 0 时取消
#
# 用法: agent-prompt-hook.sh <client-id> [--json]

set -u

client="${1:-claude}"
json_out=false
for arg in "$@"; do
    case "$arg" in
        --json) json_out=true ;;
    esac
done

payload=$(cat 2>/dev/null || true)
invocation=$(printf '%s' "$payload" | /usr/bin/jq -r 'if has("invocationNum") then (.invocationNum | tostring) else "" end' 2>/dev/null || true)

if [ -z "$invocation" ] || [ "$invocation" = "0" ]; then
    scripts_dir=$(cd "$(dirname "$0")" && pwd)
    if [ -f "$scripts_dir/cache-ttl-reminder.py" ]; then
        CACHE_TTL_REMINDER_PID_FILE="${XDG_RUNTIME_DIR:-/tmp}/${client}-cache-ttl-reminder.pid" \
            /usr/bin/python3 "$scripts_dir/cache-ttl-reminder.py" cancel >/dev/null 2>&1 || true
    fi
fi

if [ "$json_out" = true ]; then
    printf '{}\n'
fi
exit 0
