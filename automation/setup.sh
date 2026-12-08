#!/usr/bin/env bash
# 新机器最小恢复入口。
#
# 只处理已勾选项：FlClash、Claude Code、VS Code、MarkText，
# 以及它们需要的配置、扩展、字体、MCP、插件。
#
# 用法：
#   ./automation/setup.sh install [--dry-run]
#   ./automation/setup.sh apply   [--dry-run] [--force]
#   ./automation/setup.sh update  [--dry-run]
#   ./automation/setup.sh status
#
# 勾选清单与范围见 tmp/PLAN.md（未入库）。

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGES="$REPO/automation/packages"
SYNC="$REPO/automation/sync-dotfiles.py"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/setup"
LOG_FILE="$STATE_DIR/setup.log"

DRY_RUN=0
FORCE=0

mkdir -p "$STATE_DIR"
touch "$LOG_FILE"

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*" | tee -a "$LOG_FILE"; }
warn() { log "WARN: $*" >&2; }
die() { log "ERROR: $*" >&2; exit 1; }

run() {
    if ((DRY_RUN)); then
        log "DRY: $*"
    else
        log "+ $*"
        "$@"
    fi
}

as_root() {
    if [[ $EUID -eq 0 ]]; then
        run "$@"
    else
        run sudo "$@"
    fi
}

usage() {
    cat <<'EOF'
用法: setup.sh <install|apply|update|status> [选项]

  install   新机器：基础依赖 → FlClash → VS Code → MarkText → Chrome
            → Claude Code → 应用 dotfiles → 扩展/字体/插件/MCP
  apply     只把 dotfiles 应用回本机
  update    走官方渠道更新 apt、Claude Code、VS Code 扩展与插件
  status    查看已装版本、文件与 dotfiles 对账

选项:
  --dry-run  只打印动作，不安装、不写入
  --force    apply/install 时覆盖有差异的本机文件
EOF
}

require_ubuntu() {
    [[ -r /etc/os-release ]] || die "找不到 /etc/os-release"
    # shellcheck disable=SC1091
    . /etc/os-release
    [[ ${ID:-} == ubuntu ]] || die "仅支持 Ubuntu（当前: ${ID:-unknown}）"
    log "系统: ${PRETTY_NAME:-Ubuntu}"
    if [[ ${VERSION_ID:-} != 26.04 ]]; then
        warn "脚本在 26.04 上验证；当前 ${VERSION_ID:-unknown}，包名可能需要调整"
    fi
}

require_sudo() {
    if ((DRY_RUN)) || [[ $EUID -eq 0 ]]; then
        return
    fi
    command -v sudo >/dev/null 2>&1 || die "需要 sudo"
    sudo -v || die "sudo 认证失败"
}

download() {
    local url="$1" output="$2"
    if curl -fL --retry 3 --connect-timeout 15 -o "$output" "$url"; then
        return 0
    fi
    case "$url" in
        https://github.com/*)
            warn "直连失败，改走 ghproxy.net"
            curl -fL --retry 3 --connect-timeout 15 -o "$output" "https://ghproxy.net/$url"
            ;;
        *) return 1 ;;
    esac
}

github_asset() {
    local repo="$1" pattern="$2"
    curl -fsSL "https://api.github.com/repos/$repo/releases/latest" |
        python3 -c 'import json, re, sys
data = json.load(sys.stdin)
matcher = re.compile(sys.argv[1])
print(next((a["browser_download_url"] for a in data.get("assets", []) if matcher.search(a["name"])), ""))' "$pattern"
}

install_base() {
    if ((DRY_RUN)); then
        log "DRY: apt-get update && apt-get install（清单见 packages/apt.txt）"
        return
    fi
    as_root apt-get update
    local packages=() line
    while IFS= read -r line; do
        [[ -z "$line" || "$line" == \#* ]] && continue
        packages+=("$line")
    done < "$PACKAGES/apt.txt"

    # 26.04 用 7zip；旧版 Ubuntu 只有 p7zip-full。
    local index
    for index in "${!packages[@]}"; do
        if [[ ${packages[index]} == 7zip ]] && ! apt-cache show 7zip >/dev/null 2>&1; then
            packages[index]=p7zip-full
        fi
    done
    as_root apt-get install -y "${packages[@]}"
}

install_flclash() {
    if command -v flclash >/dev/null 2>&1 ||
        dpkg-query -W -f='${Status}' flclash 2>/dev/null | grep -q 'install ok installed'; then
        log "FlClash 已安装，跳过"
        return
    fi
    if ((DRY_RUN)); then
        log "DRY: 下载并安装 FlClash"
        return
    fi
    local url deb
    url="$(github_asset chen08209/FlClash 'linux-amd64\.deb$')" || true
    if [[ -z "$url" ]]; then
        warn "FlClash: 未找到 release deb，请手动下载安装"
        return
    fi
    deb="$(mktemp --suffix=.deb)"
    if download "$url" "$deb"; then
        as_root apt-get install -y "$deb"
    else
        warn "FlClash 下载失败，跳过"
    fi
    rm -f "$deb"
}

install_vscode() {
    if command -v code >/dev/null 2>&1; then
        log "VS Code 已安装，跳过"
        return
    fi
    if ((DRY_RUN)); then
        log "DRY: 添加微软官方源并安装 VS Code"
        return
    fi
    local keyring=/usr/share/keyrings/microsoft.gpg
    local source=/etc/apt/sources.list.d/vscode.list
    local key_tmp source_tmp
    key_tmp="$(mktemp)"
    source_tmp="$(mktemp)"
    curl -fsSL https://packages.microsoft.com/keys/microsoft.asc |
        gpg --dearmor > "$key_tmp"
    printf 'deb [arch=amd64 signed-by=%s] https://packages.microsoft.com/repos/code stable main\n' \
        "$keyring" > "$source_tmp"
    as_root install -d -m 0755 /usr/share/keyrings
    as_root install -m 0644 "$key_tmp" "$keyring"
    as_root install -m 0644 "$source_tmp" "$source"
    rm -f "$key_tmp" "$source_tmp"
    as_root apt-get update
    as_root apt-get install -y code
}

install_marktext() {
    if dpkg-query -W -f='${Status}' marktext 2>/dev/null | grep -q 'install ok installed'; then
        log "MarkText 已安装，跳过"
        return
    fi
    if ((DRY_RUN)); then
        log "DRY: 下载并安装 MarkText"
        return
    fi
    local url="https://github.com/marktext/marktext/releases/download/v0.23.0/marktext-linux-0.23.0.deb"
    local sha="08ca17b684668b0c5ef927b81ace69b2ba420e2e89a3fd7a9f192bab7443807d"
    local deb
    deb="$(mktemp --suffix=.deb)"
    if ! download "$url" "$deb"; then
        warn "MarkText 下载失败，跳过"
        return
    fi
    if ! echo "$sha  $deb" | sha256sum -c -; then
        warn "MarkText 校验失败，跳过"
        rm -f "$deb"
        return
    fi
    as_root apt-get install -y "$deb"
    rm -f "$deb"
}

install_chrome() {
    # Chrome 只在 MCP chrome-devtools 需要时安装（勾选项 1.7）。
    if command -v google-chrome >/dev/null 2>&1; then
        log "Chrome 已安装，跳过"
        return
    fi
    if ((DRY_RUN)); then
        log "DRY: 下载并安装 Google Chrome"
        return
    fi
    local url="https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb"
    local deb
    deb="$(mktemp --suffix=.deb)"
    if download "$url" "$deb"; then
        as_root apt-get install -y "$deb"
    else
        warn "Chrome 下载失败，跳过"
    fi
    rm -f "$deb"
}

install_claude() {
    if ((DRY_RUN)); then
        log "DRY: npm install -g @anthropic-ai/claude-code"
        return
    fi
    local npm_root
    npm_root="$(npm root -g 2>/dev/null || true)"
    if [[ -n "$npm_root" && -w "$npm_root" ]]; then
        npm install -g @anthropic-ai/claude-code
    else
        as_root npm install -g @anthropic-ai/claude-code
    fi
}

apply_dotfiles() {
    local args=(--apply)
    ((DRY_RUN)) && args+=(--dry-run)
    ((FORCE)) && args+=(--force)
    python3 "$SYNC" "${args[@]}"
}

ensure_bashrc_source() {
    local rc="$HOME/.bashrc"
    if [[ -f "$rc" ]] && grep -qF '.archer.bashrc' "$rc"; then
        log "~/.bashrc 已 source .archer.bashrc"
        return
    fi
    if ((DRY_RUN)); then
        log "DRY: 在 ~/.bashrc 末尾追加 source 行"
        return
    fi
    printf '\n# Archer own config (SSOT: ~/.archer.bashrc)\n[ -f "$HOME/.archer.bashrc" ] && . "$HOME/.archer.bashrc"\n' >> "$rc"
    log "已追加 source 行到 ~/.bashrc"
}

setup_deepseek_key() {
    local key_file="$HOME/.claude/deepseek.key"
    if [[ -s "$key_file" ]]; then
        log "DeepSeek 密钥文件已存在，跳过"
        return
    fi
    if ((DRY_RUN)); then
        log "DRY: 提示输入 DeepSeek 密钥"
        return
    fi
    if [[ ! -t 0 ]]; then
        warn "非交互终端，跳过密钥输入；稍后运行 ~/.claude/scripts/set-deepseek-key"
        return
    fi
    local key
    read -rsp "DeepSeek API key: " key
    echo
    if [[ -z "$key" ]]; then
        warn "空输入，跳过"
        return
    fi
    install -d -m 0700 "$HOME/.claude"
    ( umask 077; printf '%s\n' "$key" > "$key_file" )
    chmod 600 "$key_file"
    log "DeepSeek 密钥已写入 $key_file"
}

install_extensions() {
    if ! command -v code >/dev/null 2>&1; then
        warn "code 不可用，跳过扩展"
        return
    fi
    local extension
    while IFS= read -r extension; do
        [[ -z "$extension" || "$extension" == \#* ]] && continue
        if ((DRY_RUN)); then
            log "DRY: code --install-extension $extension"
        elif ! code --install-extension "$extension" --force >>"$LOG_FILE" 2>&1; then
            warn "扩展安装失败: $extension"
        fi
    done < "$PACKAGES/vscode-extensions.txt"
}

install_fonts() {
    if fc-list 2>/dev/null | grep -q "Sarasa Mono SC"; then
        log "Sarasa Mono SC 已安装，跳过"
        return
    fi
    if ((DRY_RUN)); then
        log "DRY: 下载并安装 Sarasa Mono SC"
        return
    fi
    local url="https://github.com/be5invis/Sarasa-Gothic/releases/download/v1.0.43/SarasaMonoSC-TTF-1.0.43.7z"
    local expected=65871604
    local archive extract size weight file
    archive="$(mktemp --suffix=.7z)"
    if ! download "$url" "$archive"; then
        warn "字体下载失败，跳过"
        return
    fi
    size="$(stat -c%s "$archive")"
    [[ "$size" == "$expected" ]] || warn "字体包大小 $size，预期 $expected"

    local sevenzip=7z
    command -v 7z >/dev/null 2>&1 || sevenzip=7zz
    if ! command -v "$sevenzip" >/dev/null 2>&1; then
        warn "找不到 7z，跳过字体"
        return
    fi
    if ! "$sevenzip" t "$archive" >/dev/null; then
        warn "字体包损坏，跳过"
        return
    fi
    extract="$(mktemp -d)"
    "$sevenzip" x -y -o"$extract" "$archive" >/dev/null

    local target="$HOME/.local/share/fonts/sarasa-mono-sc"
    mkdir -p "$target"
    for weight in Regular Bold Italic BoldItalic; do
        file="$(find "$extract" -name "SarasaMonoSC-$weight.ttf" -print -quit)"
        if [[ -n "$file" ]]; then
            cp "$file" "$target/"
        else
            warn "缺少字重: $weight"
        fi
    done
    fc-cache -f >/dev/null
    log "Sarasa Mono SC 已安装到 $target"
}

setup_claude_extras() {
    if ! command -v claude >/dev/null 2>&1; then
        warn "claude 不可用，跳过插件与 MCP"
        return
    fi
    if ((DRY_RUN)); then
        log "DRY: 安装 Claude 插件与 MCP"
        return
    fi

    local kind value
    while read -r kind value; do
        [[ -z "$kind" || "$kind" == \#* ]] && continue
        case "$kind" in
            marketplace)
                claude plugin marketplace add "$value" >>"$LOG_FILE" 2>&1 ||
                    warn "marketplace add 失败: $value"
                ;;
            plugin)
                claude plugin install -y "$value" >>"$LOG_FILE" 2>&1 ||
                    warn "plugin install 失败: $value"
                ;;
            *) warn "未知插件行: $kind $value" ;;
        esac
    done < "$PACKAGES/claude-plugins.txt"

    local name rest
    while read -r name rest; do
        [[ -z "$name" || "$name" == \#* ]] && continue
        if claude mcp get "$name" >/dev/null 2>&1; then
            log "MCP 已存在: $name"
            continue
        fi
        # shellcheck disable=SC2086
        claude mcp add -s user "$name" -- $rest >>"$LOG_FILE" 2>&1 ||
            warn "MCP 添加失败: $name"
    done < "$PACKAGES/mcp-servers.txt"
}

setup_desktop() {
    if ! gsettings list-schemas 2>/dev/null | grep -qx 'org.gnome.Ptyxis'; then
        warn "未找到 Ptyxis schema，跳过快捷键"
        return
    fi
    if ((DRY_RUN)); then
        log "DRY: 设置 Ptyxis Ctrl+C / Ctrl+V"
        return
    fi
    gsettings set org.gnome.Ptyxis.Shortcuts copy-clipboard '<ctrl>c' ||
        warn "Ptyxis copy 快捷键设置失败"
    gsettings set org.gnome.Ptyxis.Shortcuts paste-clipboard '<ctrl>v' ||
        warn "Ptyxis paste 快捷键设置失败"
}

install_sudoers() {
    local npm_bin rule existing user
    npm_bin="$(command -v npm || true)"
    if [[ -z "$npm_bin" ]]; then
        warn "npm 不可用，跳过 sudoers"
        return
    fi
    rule=/etc/sudoers.d/claude-code-update
    if ((DRY_RUN)); then
        log "DRY: 写入 $rule"
        return
    fi
    existing="$(
        if [[ $EUID -eq 0 ]]; then cat "$rule" 2>/dev/null; else sudo cat "$rule" 2>/dev/null; fi || true
    )"
    if [[ "$existing" == *"$npm_bin install -g @anthropic-ai/claude-code"* ]]; then
        log "sudoers 规则已存在，跳过"
        return
    fi
    local tmp
    tmp="$(mktemp)"
    user="$(id -un)"
    printf '%s ALL=(root) NOPASSWD: %s install -g @anthropic-ai/claude-code\n' \
        "$user" "$npm_bin" > "$tmp"
    if command -v visudo >/dev/null 2>&1; then
        as_root visudo -c -f "$tmp"
    else
        warn "visudo 不可用，跳过语法校验"
    fi
    as_root install -m 0440 -o root -g root "$tmp" "$rule"
    rm -f "$tmp"
}

print_manual() {
    cat <<'EOF'

============================================================
人工步骤
============================================================
1. FlClash：打开应用，导入你的订阅（订阅含私有链接，不入库）。
2. DeepSeek 密钥：若安装时未输入，运行
     ~/.claude/scripts/set-deepseek-key
3. 新开一个终端，让 ~/.archer.bashrc 与 use-* 别名生效。
4. 第一次运行 claude 完成登录/初始化；插件与 MCP 需要网络。
5. 输入法、Tailscale、Docker 等不在本次范围。
============================================================
EOF
}

cmd_install() {
    require_ubuntu
    require_sudo
    install_base
    install_flclash
    install_vscode
    install_marktext
    install_chrome
    install_claude
    apply_dotfiles
    ensure_bashrc_source
    setup_deepseek_key
    install_extensions
    install_fonts
    setup_claude_extras
    setup_desktop
    install_sudoers
    print_manual
}

cmd_apply() {
    apply_dotfiles
}

cmd_update() {
    require_ubuntu
    require_sudo
    if ((DRY_RUN)); then
        log "DRY: apt-get update && apt-get upgrade"
    else
        as_root apt-get update
        as_root apt-get -y upgrade
    fi

    if ((DRY_RUN)); then
        log "DRY: 更新 @anthropic-ai/claude-code"
    else
        local npm_root
        npm_root="$(npm root -g 2>/dev/null || true)"
        if [[ -n "$npm_root" && -w "$npm_root" ]]; then
            npm install -g @anthropic-ai/claude-code@latest
        else
            as_root npm install -g @anthropic-ai/claude-code@latest
        fi
    fi

    install_extensions

    if ((DRY_RUN)); then
        log "DRY: 更新 Claude 插件"
    elif command -v claude >/dev/null 2>&1; then
        claude plugin marketplace update >>"$LOG_FILE" 2>&1 ||
            warn "marketplace 更新失败"
        claude plugin update -y superpowers@claude-plugins-official >>"$LOG_FILE" 2>&1 ||
            warn "superpowers 更新失败"
    fi
}

cmd_status() {
    require_ubuntu
    echo "== 版本 =="
    local command package
    for command in code claude; do
        if command -v "$command" >/dev/null 2>&1; then
            printf '%-10s %s\n' "$command" "$("$command" --version 2>/dev/null | head -1)"
        else
            printf '%-10s %s\n' "$command" "缺失"
        fi
    done
    for package in marktext flclash; do
        printf '%-10s %s\n' "$package" \
            "$(dpkg-query -W -f='${Version}' "$package" 2>/dev/null || echo 缺失)"
    done

    echo "== 文件 =="
    local file
    for file in \
        "$HOME/.archer.bashrc" \
        "$HOME/.claude/settings.json" \
        "$HOME/.claude/deepseek.key" \
        "$HOME/.gitconfig" \
        "$HOME/code/.clang-format" \
        "$HOME/.local/bin/vscode-ai-mode" \
        "$HOME/.config/autostart/autostart-dev-apps.desktop"; do
        if [[ -e "$file" ]]; then
            printf '存在  %s\n' "$file"
        else
            printf '缺失  %s\n' "$file"
        fi
    done

    echo "== dotfiles 对账 =="
    python3 "$SYNC" --apply --dry-run || true

    echo "== Claude / VS Code =="
    if command -v claude >/dev/null 2>&1; then
        if claude mcp get chrome-devtools >/dev/null 2>&1; then
            echo "MCP chrome-devtools 已配置"
        else
            echo "MCP chrome-devtools 缺失"
        fi
    fi
    if command -v code >/dev/null 2>&1; then
        echo "VS Code 扩展: $(code --list-extensions | wc -l) 个"
    fi
}

command="${1:-}"
if [[ -z "$command" ]]; then
    usage
    exit 1
fi
shift || true

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=1 ;;
        --force) FORCE=1 ;;
        -h | --help) usage; exit 0 ;;
        *) die "未知参数: $1" ;;
    esac
    shift
done

case "$command" in
    install) cmd_install ;;
    apply) cmd_apply ;;
    update) cmd_update ;;
    status) cmd_status ;;
    -h | --help | help) usage ;;
    *) die "未知子命令: $command" ;;
esac
