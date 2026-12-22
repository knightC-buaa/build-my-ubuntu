#!/usr/bin/env bash
# Claude Code 自动更新脚本 —— Linux 版
# 触发: SessionStart hook(每次启动会话后台执行一次)
# 日志: ~/.claude/logs/update-claude-code.log
#
# 安装布局: 用户级前缀 ~/.local(不需要 sudo)
#   - 可执行文件: $CLAUDE_BIN -> $DEST_PKG_DIR/bin/claude.exe
#   - ~/.local/bin 在 PATH 中排在 /usr/local/bin 之前
#
# 健壮性设计:
#   1. 先安装到临时 staging 目录,校验新版本可执行且版本号正确后才替换正式安装;
#      下载失败时旧版本和 CLAUDE_BIN 链接完全不受影响。
#   2. 正式替换完成后再次校验版本;校验失败或替换失败自动回滚到 BACKUP_PKG_DIR。
#   3. REGISTRIES 优先用国内镜像,失败再回退官方 npm 源;并开启 npm 自带网络重试。
#   4. CLAUDE_BIN 缺失或损坏时不再直接跳过,仍尝试安装 LATEST 实现自愈。
#   5. 用 flock 加锁防止并发;日志超过 1MB 自动轮转。

set -u

LOG_DIR="$HOME/.claude/logs"
LOG_FILE="$LOG_DIR/update-claude-code.log"
LOCK_FILE="$LOG_DIR/update-claude-code.lock"
PKG="@anthropic-ai/claude-code"

INSTALL_PREFIX="$HOME/.local"
CLAUDE_BIN="$INSTALL_PREFIX/bin/claude"
DEST_PKG_DIR="$INSTALL_PREFIX/lib/node_modules/@anthropic-ai/claude-code"
BACKUP_PKG_DIR="$INSTALL_PREFIX/lib/node_modules/@anthropic-ai/.claude-code-backup"
CLAUDE_LINK_TARGET="../lib/node_modules/@anthropic-ai/claude-code/bin/claude.exe"

REGISTRIES=(
    "https://registry.npmmirror.com"
    "https://registry.npmjs.org"
)

mkdir -p "$LOG_DIR"

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE"
}

# ---- 日志轮转:超过 1MB 就换文件 ----
if [ -f "$LOG_FILE" ] && [ "$(stat -c %s "$LOG_FILE" 2>/dev/null || echo 0)" -gt 1048576 ]; then
    mv -f "$LOG_FILE" "$LOG_FILE.1"
fi

# ---- 防并发:用 flock 持有 LOCK_FILE,进程退出自动释放 ----
exec 9>"$LOCK_FILE" || exit 0
if ! flock -n 9; then
    log "WARN: 上次更新进程仍在运行,跳过本次"
    exit 0
fi

STAGING_DIR=""
cleanup() {
    if [ -n "$STAGING_DIR" ] && [ -d "$STAGING_DIR" ]; then
        rm -rf "$STAGING_DIR" 2>/dev/null || true
    fi
}
trap cleanup EXIT

# 从可执行文件的 `--version` 输出提取形如 2.1.355 的版本号;失败返回空字符串
get_version() {
    local binary="$1"
    "$binary" --version 2>/dev/null \
        | head -1 \
        | sed 's/ .*//' \
        | tr -d '\r' \
        | grep -E '^[0-9]+\.[0-9]+\.[0-9]+' || true
}

log "=== Claude Code 自动更新开始 ==="

command -v npm >/dev/null 2>&1 || { log "ERROR: npm 不可用,跳过"; exit 0; }

CURRENT=""
if [ -x "$CLAUDE_BIN" ]; then
    CURRENT=$(get_version "$CLAUDE_BIN")
fi
if [ -z "$CURRENT" ]; then
    log "WARN: claude 不可用或版本无法识别,将尝试重新安装"
fi

LATEST=""
REGISTRY_USED=""
for REGISTRY in "${REGISTRIES[@]}"; do
    LATEST=$(npm view "$PKG" version --registry="$REGISTRY" 2>/dev/null | tail -1 | tr -d '\r' || true)
    if printf '%s' "$LATEST" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
        REGISTRY_USED="$REGISTRY"
        break
    fi
    LATEST=""
done
[ -n "$LATEST" ] || { log "ERROR: 无法获取最新版本(网络问题?),跳过"; exit 0; }
log "当前版本: ${CURRENT:-unknown} / 最新版本: $LATEST (registry: $REGISTRY_USED)"

if [ "$CURRENT" = "$LATEST" ]; then
    if [ ! -e "$CLAUDE_BIN" ] && [ -x "$DEST_PKG_DIR/bin/claude.exe" ]; then
        mkdir -p "$INSTALL_PREFIX/bin"
        if ln -sfn "$CLAUDE_LINK_TARGET" "$CLAUDE_BIN"; then
            log "已修复缺失的 $CLAUDE_BIN"
        else
            log "WARN: 无法修复缺失的 $CLAUDE_BIN"
        fi
    fi
    log "已是最新版本,无需更新"
    exit 0
fi

# ---- 阶段 1:装到临时 staging 目录,不碰正式安装 ----
INSTALL_OK=0
for REGISTRY in "${REGISTRIES[@]}"; do
    STAGING_DIR=$(mktemp -d "${TMPDIR:-/tmp}/claude-code-update.XXXXXX") || { STAGING_DIR=""; break; }
    log "尝试从 $REGISTRY 安装 $PKG@$LATEST (staging: $STAGING_DIR) ..."
    if npm install -g --prefix "$STAGING_DIR" \
        --registry="$REGISTRY" \
        --fetch-retries=5 \
        --fetch-retry-mintimeout=20000 \
        --fetch-retry-maxtimeout=120000 \
        --no-audit --no-fund \
        "$PKG@$LATEST" >>"$LOG_FILE" 2>&1; then
        STAGED_BIN="$STAGING_DIR/bin/claude"
        STAGED_VERSION=""
        if [ -x "$STAGED_BIN" ]; then
            STAGED_VERSION=$(get_version "$STAGED_BIN")
        fi
        if [ "$STAGED_VERSION" = "$LATEST" ]; then
            INSTALL_OK=1
            break
        fi
        log "WARN: staging 校验失败(期望 $LATEST,实际 ${STAGED_VERSION:-unknown})"
    else
        log "WARN: 从 $REGISTRY 安装失败"
    fi
    rm -rf "$STAGING_DIR"
    STAGING_DIR=""
done

if [ "$INSTALL_OK" != "1" ]; then
    log "ERROR: 所有 registry 均安装失败,旧版本保持不变"
    log "=== Claude Code 自动更新结束 ==="
    exit 0
fi

# ---- 阶段 2:原子替换正式安装,失败自动回滚 ----
STAGED_PKG_DIR="$STAGING_DIR/lib/node_modules/@anthropic-ai/claude-code"
mkdir -p "$INSTALL_PREFIX/bin" "$INSTALL_PREFIX/lib/node_modules/@anthropic-ai"
log "staging 校验通过,开始替换正式安装 ..."
if ! bash -c '
set -euo pipefail
dest="$1"; backup="$2"; staged_pkg="$3"; link="$4"; target="$5"
rm -rf "$backup"
if [ -e "$dest" ]; then mv "$dest" "$backup"; fi
if ! mv "$staged_pkg" "$dest"; then
    if [ -e "$backup" ]; then mv "$backup" "$dest"; fi
    exit 1
fi
if ! ln -sfn "$target" "$link"; then
    rm -rf "$dest"
    if [ -e "$backup" ]; then mv "$backup" "$dest"; fi
    ln -sfn "$target" "$link" || true
    exit 1
fi
' _ "$DEST_PKG_DIR" "$BACKUP_PKG_DIR" "$STAGED_PKG_DIR" "$CLAUDE_BIN" "$CLAUDE_LINK_TARGET"; then
    log "ERROR: 替换正式安装失败,已回滚,保留原有版本"
    log "=== Claude Code 自动更新结束 ==="
    exit 0
fi

# ---- 阶段 3:替换后校验,不通过则回滚 ----
NEW_VERSION=$(get_version "$CLAUDE_BIN")
if [ "$NEW_VERSION" = "$LATEST" ]; then
    rm -rf "$BACKUP_PKG_DIR" 2>/dev/null || true
    log "更新成功: ${CURRENT:-unknown} → $LATEST"
else
    log "ERROR: 新版本校验失败(期望 $LATEST,实际 ${NEW_VERSION:-unknown}),开始回滚"
    if bash -c '
set -euo pipefail
dest="$1"; backup="$2"; link="$3"; target="$4"
if [ ! -e "$backup" ]; then exit 1; fi
rm -rf "$dest"
mv "$backup" "$dest"
ln -sfn "$target" "$link"
' _ "$DEST_PKG_DIR" "$BACKUP_PKG_DIR" "$CLAUDE_BIN" "$CLAUDE_LINK_TARGET"; then
        log "已回滚到旧版本"
    else
        log "ERROR: 回滚失败,需人工介入(备份目录: $BACKUP_PKG_DIR)"
    fi
fi

log "=== Claude Code 自动更新结束 ==="
exit 0
