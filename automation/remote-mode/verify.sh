#!/usr/bin/env bash
# 远程值守模式(09-remote-access.md §9)验证脚本。会短暂挂起/唤醒系统,需 root 运行。
# 用法: sudo bash verify.sh
set -uo pipefail

REPO=/home/archer/build-my-ubuntu
LOG="$REPO/tmp/remote-mode-verify.log"
DAEMON=/usr/local/lib/remote-mode/remote-window.py
WAKEALARM=/sys/class/rtc/rtc0/wakealarm

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*" | tee -a "$LOG"; }

if [[ $EUID -ne 0 ]]; then
    echo "请用 sudo 运行: sudo bash $0" >&2
    exit 1
fi

: > "$LOG"

cleanup() {
    systemctl stop remote-window.service remote-wake.timer 2>/dev/null || true
    systemctl stop rt-daemon.service rt-wake.timer rt-daemon2.service rt-wake2.timer 2>/dev/null || true
    systemctl reset-failed rt-daemon.service rt-wake.timer rt-daemon2.service rt-wake2.timer 2>/dev/null || true
    echo 0 > "$WAKEALARM" 2>/dev/null || true
    log "cleanup: 已停掉所有 remote-mode/测试 unit, 清除 RTC 闹钟"
}

wait_until_epoch() {
    local target=$1
    while (( $(date +%s) < target )); do
        sleep 0.2
    done
}

wait_for_network() {
    local deadline=$(( $(date +%s) + 20 ))
    while (( $(date +%s) < deadline )); do
        if ip -4 addr show dev enp5s0 2>/dev/null | grep -q 'inet 192\.168\.31\.205' \
            && runuser -u archer -- ssh -o BatchMode=yes -o ConnectTimeout=2 \
                -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
                archer@192.168.31.205 true >/dev/null 2>&1; then
            return 0
        fi
        sleep 0.5
    done
    return 1
}

trap cleanup EXIT

log "=== 0. 重新安装最新代码 ==="
bash "$REPO/automation/remote-mode/install.sh" >>"$LOG" 2>&1 || { log "FAIL: install.sh"; exit 1; }

log "mem_sleep=$(cat /sys/power/mem_sleep)"
log "install 后 status:"
/usr/local/sbin/remote-mode status >>"$LOG" 2>&1

log "=== 1. RTC wakealarm 写入测试(不挂起) ==="
echo 0 > "$WAKEALARM" 2>/tmp/rtc-err
log "clear rc=$? err=$(cat /tmp/rtc-err 2>/dev/null)"
alarm=$(( $(date +%s) + 60 ))
echo "$alarm" > "$WAKEALARM" 2>/tmp/rtc-err
rc=$?
log "set $alarm rc=$rc err=$(cat /tmp/rtc-err 2>/dev/null) wakealarm=$(cat "$WAKEALARM" 2>/dev/null)"
echo 0 > "$WAKEALARM" 2>/dev/null || true
if (( rc != 0 )); then
    log "FAIL: 无法写入 RTC wakealarm"
    exit 1
fi

log "=== 2. remote-mode on/off 切换 ==="
/usr/local/sbin/remote-mode on >>"$LOG" 2>&1
sleep 1
/usr/local/sbin/remote-mode status >>"$LOG" 2>&1
systemctl show remote-wake.timer -p ActiveState -p NextElapseUSecRealtime >>"$LOG" 2>&1
log "on 后 wakealarm=$(cat "$WAKEALARM" 2>/dev/null)"
/usr/local/sbin/remote-mode off >>"$LOG" 2>&1
sleep 1
/usr/local/sbin/remote-mode status >>"$LOG" 2>&1
log "off 后 wakealarm=$(cat "$WAKEALARM" 2>/dev/null)"
if systemctl is-active --quiet remote-wake.timer || systemctl is-active --quiet remote-window.service; then
    log "FAIL: off 后 unit 仍 active"
    exit 1
fi
log "PASS: on/off 切换"

log "=== 3. WakeSystem 定时唤醒 + 守护进程一轮循环(窗口 15s, 60s 后由 timer 唤醒) ==="
before=$(cat /sys/power/suspend_stats/success)
systemd-run --unit=rt-wake --on-active=60s \
    --timer-property=WakeSystem=true --timer-property=AccuracySec=1s \
    /bin/true >>"$LOG" 2>&1
systemctl show rt-wake.timer -p ActiveState -p WakeSystem -p NextElapseUSecRealtime >>"$LOG" 2>&1
systemd-run --unit=rt-daemon --collect \
    -E REMOTE_MODE_WINDOW_SECONDS=15 \
    -E REMOTE_MODE_GRACE_SECONDS=15 \
    -E REMOTE_MODE_POLL_SECONDS=1 \
    /usr/bin/python3 "$DAEMON" >>"$LOG" 2>&1
start=$(date +%s)
wait_until_epoch $((start + 62))
systemctl stop rt-daemon 2>/dev/null || true
systemctl stop rt-wake.timer 2>/dev/null || true
sleep 1
after=$(cat /sys/power/suspend_stats/success)
log "suspend_success: $before -> $after; 此刻 $(date '+%T'); wakealarm=$(cat "$WAKEALARM" 2>/dev/null)"
journalctl -u rt-daemon --no-pager -o short-iso >>"$LOG" 2>&1
journalctl -u rt-wake.timer --no-pager -o short-iso >>"$LOG" 2>&1
if (( after <= before )); then
    log "FAIL: 定时唤醒循环未发生挂起"
    exit 1
fi
log "PASS: WakeSystem 定时唤醒 + 守护进程循环"

log "=== 4. SSH 活跃会话保持 + 断开后宽限(窗口 15s, 宽限 5s, 70s 后 timer 唤醒) ==="
log "等待网络恢复(上一次挂起后 NetworkManager 需要重新拉起网卡)..."
if ! wait_for_network; then
    log "FAIL: 挂起恢复后 20s 内网络/SSH 未恢复"
    exit 1
fi
before=$(cat /sys/power/suspend_stats/success)
systemd-run --unit=rt-wake2 --on-active=70s \
    --timer-property=WakeSystem=true --timer-property=AccuracySec=1s \
    /bin/true >>"$LOG" 2>&1
timer_start=$(date +%s)
(
    runuser -u archer -- ssh -o BatchMode=yes -o ConnectTimeout=5 \
        -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
        archer@192.168.31.205 'sleep 12' >>"$LOG" 2>&1
    log "SSH 测试连接已断开"
) &
ssh_job=$!
sleep 0.5
systemd-run --unit=rt-daemon2 --collect \
    -E REMOTE_MODE_WINDOW_SECONDS=15 \
    -E REMOTE_MODE_GRACE_SECONDS=5 \
    -E REMOTE_MODE_POLL_SECONDS=1 \
    /usr/bin/python3 "$DAEMON" >>"$LOG" 2>&1
wait_until_epoch $((timer_start + 72))
systemctl stop rt-daemon2 2>/dev/null || true
systemctl stop rt-wake2.timer 2>/dev/null || true
wait "$ssh_job" 2>/dev/null || true
sleep 1
after=$(cat /sys/power/suspend_stats/success)
log "suspend_success: $before -> $after; 此刻 $(date '+%T')"
journalctl -u rt-daemon2 --no-pager -o short-iso >>"$LOG" 2>&1
journalctl -u rt-wake2.timer --no-pager -o short-iso >>"$LOG" 2>&1
if ! journalctl -u rt-daemon2 --no-pager 2>/dev/null | grep -q "已持有 GNOME suspend inhibitor"; then
    log "FAIL: 未检测到 SSH 活跃会话/未持有 GNOME suspend inhibitor"
    exit 1
fi
if (( after <= before )); then
    log "FAIL: SSH 断开后未挂起"
    exit 1
fi
log "PASS: SSH 会话保持 + 断开宽限 + 定时唤醒"

log "=== 全部验证通过 ==="
