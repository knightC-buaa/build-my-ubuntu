#!/bin/sh
# 登录后错峰拉起常用的几个应用。
#
# 调用方: ~/.config/autostart/autostart-dev-apps.desktop
#         (开机由 gnome-session-service 读取并拉起，不是 systemd 那套 @autostart.service)
# 说明与回滚: ~/jobs/build-my-ubuntu/4-ubuntu-settings.md  §三
# 日志: journalctl --user -t autostart-dev-apps

cd "$HOME" || exit 1

log() { logger -t autostart-dev-apps -- "$*"; }

launch() {
    if command -v "$1" >/dev/null 2>&1; then
        log "launch $1"
        "$@" &
    else
        log "skip $1 (没装)"
    fi
}

# 每 0.5 秒拉起一个
sleep 0.5 && launch ptyxis    #这个就是ubuntu的默认terminal
sleep 0.5 && launch thunderbird
sleep 0.5 && launch wechat

sleep 0.5 && launch marktext
sleep 0.5 && launch code
sleep 0.5 && launch antigravity-ide
sleep 0.5 && [ -x "$HOME/.local/bin/agy-hub" ] && { log "launch agy-hub"; "$HOME/.local/bin/agy-hub" >/dev/null 2>&1 & }
sleep 0.5 && [ -x "$HOME/.local/bin/pc-share" ] && { log "launch pc-share"; "$HOME/.local/bin/pc-share" >/dev/null 2>&1 & }
sleep 0.5 && launch google-chrome

# 留在前台等它们全部退出：开机拉起我们的是 gnome-session-service，
# 它把每个自启条目放在自己的 scope 里；脚本若立刻退出，那些应用有被 scope 回收的风险。
wait
