#!/usr/bin/env bash
# 安装远程值守模式(09-remote-access.md §9)。需 root。
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ $EUID -ne 0 ]]; then
    echo "请用 root 运行(例如: sudo $0)" >&2
    exit 1
fi

install -d -m 0755 /usr/local/lib/remote-mode
install -m 0644 "$SRC/remote-window.py" /usr/local/lib/remote-mode/remote-window.py
install -m 0755 "$SRC/remote-mode" /usr/local/sbin/remote-mode
install -m 0644 "$SRC/remote-window.service" /etc/systemd/system/remote-window.service
install -m 0644 "$SRC/remote-wake.service" /etc/systemd/system/remote-wake.service
install -m 0644 "$SRC/remote-wake.timer" /etc/systemd/system/remote-wake.timer
systemctl daemon-reload

echo "已安装: /usr/local/sbin/remote-mode 与 /usr/local/lib/remote-mode/remote-window.py"
echo "接下来: sudo remote-mode on"
