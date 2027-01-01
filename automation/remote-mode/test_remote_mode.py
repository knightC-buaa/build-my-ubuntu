import importlib.machinery
import importlib.util
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

BASE = Path(__file__).resolve().parent
TIMER_UNIT = BASE / "remote-wake.timer"
WAKE_UNIT = BASE / "remote-wake.service"
WINDOW_UNIT = BASE / "remote-window.service"

_loader = importlib.machinery.SourceFileLoader("remote_mode", str(BASE / "remote-mode"))
_spec = importlib.util.spec_from_loader("remote_mode", _loader)
rm = importlib.util.module_from_spec(_spec)
_loader.exec_module(rm)


class TestUnitTopology(unittest.TestCase):
    """生产 timer 必须触发一次性中转服务,而不是常驻守护进程。

    背景(timer_trigger_notify 机制): systemd timer 触发目标后要等目标变为
    inactive 才会重新计算下一次时间并重新武装 RTC 闹钟。若 Unit= 指向一直
    active 的 remote-window.service,第一次触发后 timer 会永久卡在 running。
    """

    def test_timer_triggers_oneshot_wake_service_not_daemon(self):
        timer_text = TIMER_UNIT.read_text()
        self.assertRegex(timer_text, r"(?m)^Unit=remote-wake\.service$")
        self.assertRegex(timer_text, r"(?m)^WakeSystem=true$")

    def test_wake_service_is_oneshot_and_starts_daemon(self):
        wake_text = WAKE_UNIT.read_text()
        self.assertRegex(wake_text, r"(?m)^Type=oneshot$")
        self.assertRegex(
            wake_text, r"(?m)^ExecStart=/usr/bin/systemctl start remote-window\.service$"
        )
        self.assertNotRegex(wake_text, r"(?m)^RemainAfterExit=(yes|true)$")

    def test_daemon_service_is_long_running(self):
        window_text = WINDOW_UNIT.read_text()
        self.assertRegex(window_text, r"(?m)^Type=simple$")

    def test_install_installs_wake_service(self):
        install_text = (BASE / "install.sh").read_text()
        self.assertIn(
            'install -m 0644 "$SRC/remote-wake.service" /etc/systemd/system/remote-wake.service',
            install_text,
        )


class TestCmdOff(unittest.TestCase):
    def test_stops_timer_then_wake_service_then_daemon(self):
        calls = []

        def fake_run(command):
            calls.append(command)
            return subprocess.CompletedProcess(command, 0, "", "")

        with tempfile.TemporaryDirectory() as tmpdir:
            wakealarm = Path(tmpdir) / "wakealarm"
            wakealarm.write_text("12345\n")
            with (
                mock.patch.object(rm.os, "geteuid", return_value=0),
                mock.patch.object(rm, "_run", side_effect=fake_run),
                mock.patch.object(rm, "_systemctl_is_active", return_value=False),
                mock.patch.object(rm, "RTC_WAKEALARM", wakealarm),
            ):
                rc = rm.cmd_off()
            wakealarm_text = wakealarm.read_text()

        self.assertEqual(rc, 0)
        stopped_units = [
            command[2]
            for command in calls
            if command[:2] == ["systemctl", "stop"] and len(command) > 2
        ]
        self.assertEqual(
            stopped_units[:3],
            ["remote-wake.timer", "remote-wake.service", "remote-window.service"],
        )
        self.assertEqual(wakealarm_text, "0\n")


if __name__ == "__main__":
    unittest.main()
