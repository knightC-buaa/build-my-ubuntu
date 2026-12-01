#!/usr/bin/env bash
# Claude Code 自动更新脚本 —— Linux 版
# 移植自 Windows 的 scripts/crontab/update-claude-code.sh
# 触发: SessionStart hook(每次启动会话后台执行一次)
# 日志: ~/.claude/logs/update-claude-code.log
#
# 与 Windows 版的差异:
#   - 安装布局是 npm 全局(--prefix /usr/local),不是 Windows 的 ~/.local/bin + AppData
#   - 删除「先重命名再复制」的处理 —— 那是 Windows 文件锁的产物,Linux 不需要
#   - 更新需要写 /usr/local,故走 `sudo -n`(免密);未配置免密时静默跳过

set -u

LOG_DIR="$HOME/.claude/logs"
LOG_FILE="$LOG_DIR/update-claude-code.log"
LOCK_FILE="$LOG_DIR/update-claude-code.lock"
PKG="@anthropic-ai/claude-code"

mkdir -p "$LOG_DIR"

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE"
}

# ---- 防并发:上次还在跑就跳过 ----
if [ -f "$LOCK_FILE" ]; then
    LOCK_PID=$(cat "$LOCK_FILE" 2>/dev/null || echo "")
    if [ -n "$LOCK_PID" ] && kill -0 "$LOCK_PID" 2>/dev/null; then
        log "WARN: 上次更新进程 (PID $LOCK_PID) 仍在运行,跳过本次"
        exit 0
    fi
    rm -f "$LOCK_FILE"
fi
echo $$ > "$LOCK_FILE"
trap 'rm -f "$LOCK_FILE"' EXIT

log "=== Claude Code 自动更新开始 ==="

command -v npm >/dev/null 2>&1 || { log "ERROR: npm 不可用,跳过"; exit 0; }
command -v claude >/dev/null 2>&1 || { log "ERROR: claude 不可用,跳过"; exit 0; }

# 当前版本: "2.1.296 (Claude Code)" → "2.1.296"
CURRENT=$(claude --version 2>/dev/null | head -1 | sed 's/ .*//')
LATEST=$(npm view "$PKG" version 2>/dev/null || echo "")
[ -n "$LATEST" ] || { log "ERROR: 无法获取最新版本(网络问题?),跳过"; exit 0; }
log "当前版本: ${CURRENT:-unknown} / 最新版本: $LATEST"

if [ "$CURRENT" = "$LATEST" ]; then
    log "已是最新版本,无需更新"
    exit 0
fi

log "开始更新 $CURRENT → $LATEST ..."
if sudo -n npm install -g "$PKG" >>"$LOG_FILE" 2>&1; then
    log "更新成功: $LATEST"
else
    log "WARN: 更新失败(免密 sudo 未配置,或网络/权限问题),跳过"
fi
log "=== Claude Code 自动更新结束 ==="
exit 0
