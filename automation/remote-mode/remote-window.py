#!/usr/bin/env python3
"""远程值守窗口守护进程(实现见 09-remote-access.md §9)。

每次被 timer 唤醒后开启一个 2 分钟窗口:窗口内检测到已建立的 SSH 连接就保持醒着,
并持有 GNOME suspend inhibitor;所有连接断开且经过宽限期后调用 systemctl suspend。
"""

from __future__ import annotations

import logging
import os
import pwd
import signal
import subprocess
import sys
import time
from pathlib import Path

def _env_seconds(name: str, default: float) -> float:
    raw = os.environ.get(name)
    if raw is None or raw == "":
        return default
    try:
        return float(raw)
    except ValueError:
        return default


WINDOW_SECONDS = _env_seconds("REMOTE_MODE_WINDOW_SECONDS", 120)
GRACE_SECONDS = _env_seconds("REMOTE_MODE_GRACE_SECONDS", 120)
POLL_SECONDS = _env_seconds("REMOTE_MODE_POLL_SECONDS", 2)
SUSPEND_RETRY_SECONDS = _env_seconds("REMOTE_MODE_SUSPEND_RETRY_SECONDS", 10)
SUSPEND_WAIT_SECONDS = _env_seconds("REMOTE_MODE_SUSPEND_WAIT_SECONDS", 60)
SUSPEND_STATS_DIR = Path("/sys/power/suspend_stats")
SS_COMMAND = ["ss", "-Htn", "state", "established", "( sport = :22 )"]

log = logging.getLogger("remote-window")


def _is_loopback(host: str) -> bool:
    """判断 ss 输出的地址部分(不含端口)是否为回环地址。"""
    return (
        host.startswith("127.")
        or host in ("::1", "[::1]", "[::ffff:127.0.0.1]")
    )


def count_remote_ssh_connections(ss_output: str) -> int:
    """解析 `ss -Htn state established '( sport = :22 )'` 的输出,统计非回环连接数。"""
    count = 0
    for line in ss_output.splitlines():
        fields = line.split()
        if len(fields) < 4:
            continue
        peer = fields[3]
        host = peer.rsplit(":", 1)[0]
        if _is_loopback(host):
            continue
        count += 1
    return count


def detect_active_ssh() -> bool:
    """是否存在非回环的已建立 SSH 连接。"""
    try:
        result = subprocess.run(SS_COMMAND, capture_output=True, text=True, check=False)
    except OSError as exc:
        log.warning("执行 ss 失败: %s", exc)
        return False
    if result.returncode != 0:
        log.warning("ss 返回 %s: %s", result.returncode, result.stderr.strip())
        return False
    return count_remote_ssh_connections(result.stdout) > 0


def should_suspend(
    now: float,
    window_start: float,
    last_session_seen: float,
    session_active: bool,
    *,
    window_seconds: float = WINDOW_SECONDS,
    grace_seconds: float = GRACE_SECONDS,
) -> bool:
    """窗口已满、当前无会话、且距最后一次见到会话已过宽限期 → 可以挂起。"""
    if session_active:
        return False
    return (
        now - window_start >= window_seconds
        and now - last_session_seen >= grace_seconds
    )


def _read_suspend_counter(name: str) -> int | None:
    try:
        return int((SUSPEND_STATS_DIR / name).read_text().strip())
    except (OSError, ValueError):
        return None


def wait_for_suspend_resume(
    before_success: int,
    before_fail: int,
    *,
    timeout: float = SUSPEND_WAIT_SECONDS,
    poll_interval: float = 0.2,
    read_counter=_read_suspend_counter,
    clock=time.monotonic,
    sleeper=time.sleep,
) -> bool:
    """等待 sysfs suspend_stats 证明挂起成功并已恢复。

    systemd-logind 的 suspend 请求会立即返回,真正进入 S3 往往还有几十秒延迟
    (本机 GPU 设备挂起耗时);必须等计数变化后才算真正恢复。
    """
    deadline = clock() + timeout
    while clock() < deadline:
        success = read_counter("success")
        if success is not None and success > before_success:
            return True
        fail = read_counter("fail")
        if fail is not None and fail > before_fail:
            log.error("挂起失败(suspend_stats.fail 增加)")
            return False
        sleeper(poll_interval)
    log.error("等待挂起/恢复超时(%s 秒)", timeout)
    return False


def systemctl_suspend() -> bool:
    """发起挂起并等待恢复;返回 True 表示真实经历过一次 suspend→resume。"""
    before_success = _read_suspend_counter("success")
    before_fail = _read_suspend_counter("fail")
    try:
        result = subprocess.run(
            ["systemctl", "suspend"], capture_output=True, text=True, check=False
        )
    except OSError as exc:
        log.error("执行 systemctl suspend 失败: %s", exc)
        return False
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip()
        log.error("systemctl suspend 返回 %s: %s", result.returncode, detail)
        return False
    if before_success is None or before_fail is None:
        log.warning("读不到 /sys/power/suspend_stats, 无法确认是否真正挂起")
        return True
    return wait_for_suspend_resume(before_success, before_fail)


class GnomeSessionInhibitor:
    """以登录用户身份持有 `gnome-session-inhibit --inhibit suspend`。

    GNOME 的 80 分钟自动挂起由 gnome-settings-daemon 自己判定,
    `systemd-inhibit --what=idle` 拦不住,必须走 gnome-session 的 inhibit。
    """

    def __init__(self, username: str | None = None) -> None:
        self._username = username or os.environ.get("REMOTE_MODE_USER", "archer")
        self._proc: subprocess.Popen | None = None

    def acquire(self) -> None:
        if self._proc is not None and self._proc.poll() is None:
            return
        try:
            entry = pwd.getpwnam(self._username)
        except KeyError:
            log.warning("找不到用户 %s, 无法抑制 GNOME 自动挂起", self._username)
            return
        env = os.environ.copy()
        env["XDG_RUNTIME_DIR"] = f"/run/user/{entry.pw_uid}"
        env["DBUS_SESSION_BUS_ADDRESS"] = f"unix:path=/run/user/{entry.pw_uid}/bus"
        command = [
            "gnome-session-inhibit",
            "--inhibit",
            "suspend",
            "--reason",
            "remote-mode active SSH session",
            "--inhibit-only",
        ]
        kwargs = {"env": env, "start_new_session": True}
        if os.geteuid() == 0:
            kwargs.update(user=entry.pw_uid, group=entry.pw_gid, extra_groups=[])
        try:
            self._proc = subprocess.Popen(command, **kwargs)
        except OSError as exc:
            log.warning("启动 gnome-session-inhibit 失败: %s", exc)
            self._proc = None
            return
        log.info("已持有 GNOME suspend inhibitor (pid=%s)", self._proc.pid)

    def release(self) -> None:
        proc, self._proc = self._proc, None
        if proc is None:
            return
        if proc.poll() is None:
            try:
                os.killpg(proc.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                try:
                    os.killpg(proc.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                proc.wait()
        log.info("已释放 GNOME suspend inhibitor")


class WindowDaemon:
    """2 分钟唤醒窗口状态机;依赖均可注入以便测试。"""

    def __init__(
        self,
        *,
        detect_session=detect_active_ssh,
        suspend=systemctl_suspend,
        inhibitor=None,
        clock=time.monotonic,
        sleeper=time.sleep,
        window_seconds: float = WINDOW_SECONDS,
        grace_seconds: float = GRACE_SECONDS,
        poll_seconds: float = POLL_SECONDS,
        retry_seconds: float = SUSPEND_RETRY_SECONDS,
    ) -> None:
        self._detect_session = detect_session
        self._suspend = suspend
        self._inhibitor = inhibitor if inhibitor is not None else GnomeSessionInhibitor()
        self._clock = clock
        self._sleep = sleeper
        self._window_seconds = window_seconds
        self._grace_seconds = grace_seconds
        self._poll_seconds = poll_seconds
        self._retry_seconds = retry_seconds
        self._running = True

    def handle_signal(self, signum, _frame) -> None:
        log.info("收到信号 %s, 退出", signum)
        self._running = False

    def run(self, max_iterations: int | None = None) -> None:
        window_start = self._clock()
        last_session_seen = window_start
        iterations = 0
        try:
            while self._running and (
                max_iterations is None or iterations < max_iterations
            ):
                iterations += 1
                now = self._clock()
                session_active = self._detect_session()
                if session_active:
                    self._inhibitor.acquire()
                    last_session_seen = now
                else:
                    self._inhibitor.release()

                if should_suspend(
                    now,
                    window_start,
                    last_session_seen,
                    session_active,
                    window_seconds=self._window_seconds,
                    grace_seconds=self._grace_seconds,
                ):
                    self._inhibitor.release()
                    log.info("窗口结束且无活跃 SSH 会话, 挂起")
                    if self._suspend():
                        log.info("已恢复, 开始新的 %s 秒窗口", self._window_seconds)
                        window_start = self._clock()
                        last_session_seen = window_start
                    else:
                        log.error("挂起失败, %s 秒后重试", self._retry_seconds)
                        self._sleep(self._retry_seconds)
                    continue

                self._sleep(self._poll_seconds)
        finally:
            self._inhibitor.release()


def main() -> int:
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(message)s",
        stream=sys.stdout,
    )
    daemon = WindowDaemon()
    signal.signal(signal.SIGTERM, daemon.handle_signal)
    signal.signal(signal.SIGINT, daemon.handle_signal)
    daemon.run()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
