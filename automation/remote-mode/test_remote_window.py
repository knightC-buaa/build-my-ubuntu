import importlib.util
import unittest
from pathlib import Path

MODULE_PATH = Path(__file__).with_name("remote-window.py")
_spec = importlib.util.spec_from_file_location("remote_window", MODULE_PATH)
rw = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(rw)


class StopTest(Exception):
    pass


class FakeClock:
    def __init__(self, start=0.0):
        self.t = start

    def __call__(self):
        return self.t

    def advance(self, seconds):
        self.t += seconds


class FakeInhibitor:
    def __init__(self):
        self.held = False
        self.acquire_count = 0

    def acquire(self):
        self.acquire_count += 1
        self.held = True

    def release(self):
        self.held = False


class TestCountRemoteSshConnections(unittest.TestCase):
    def test_empty_output(self):
        self.assertEqual(rw.count_remote_ssh_connections(""), 0)

    def test_tailnet_peer_counts(self):
        output = "0 0 100.102.173.15:22 100.80.225.20:54321\n"
        self.assertEqual(rw.count_remote_ssh_connections(output), 1)

    def test_loopback_is_ignored(self):
        output = (
            "0 0 127.0.0.1:22 127.0.0.1:44582\n"
            "0 0 [::1]:22 [::1]:44582\n"
            "0 0 [::ffff:127.0.0.1]:22 [::ffff:127.0.0.1]:44582\n"
        )
        self.assertEqual(rw.count_remote_ssh_connections(output), 0)

    def test_mixed_connections(self):
        output = (
            "0 0 127.0.0.1:22 127.0.0.1:44582\n"
            "0 0 100.102.173.15:22 100.80.225.20:54321\n"
            "0 0 192.168.31.205:22 192.168.31.16:51000\n"
        )
        self.assertEqual(rw.count_remote_ssh_connections(output), 2)


class TestShouldSuspend(unittest.TestCase):
    def test_not_before_window_ends(self):
        self.assertFalse(rw.should_suspend(119, 0, 0, False))

    def test_suspends_when_window_ends_without_session(self):
        self.assertTrue(rw.should_suspend(120, 0, 0, False))

    def test_active_session_never_suspends(self):
        self.assertFalse(rw.should_suspend(999, 0, 999, True))

    def test_grace_after_session_ends(self):
        self.assertFalse(rw.should_suspend(249, 0, 130, False))
        self.assertTrue(rw.should_suspend(250, 0, 130, False))


class TestWaitForSuspendResume(unittest.TestCase):
    def test_returns_true_when_success_counter_increases(self):
        clock = FakeClock()
        succeed_values = iter([4, 5])

        def read(name):
            if name == "success":
                return next(succeed_values)
            return 0

        result = rw.wait_for_suspend_resume(
            4,
            0,
            timeout=10,
            poll_interval=0.2,
            read_counter=read,
            clock=clock,
            sleeper=clock.advance,
        )
        self.assertTrue(result)

    def test_returns_false_when_fail_counter_increases(self):
        clock = FakeClock()

        def read(name):
            return 4 if name == "success" else 1

        result = rw.wait_for_suspend_resume(
            4,
            0,
            timeout=10,
            poll_interval=0.2,
            read_counter=read,
            clock=clock,
            sleeper=clock.advance,
        )
        self.assertFalse(result)

    def test_returns_false_on_timeout(self):
        clock = FakeClock()

        def read(_name):
            return 0

        result = rw.wait_for_suspend_resume(
            0,
            0,
            timeout=0.5,
            poll_interval=0.2,
            read_counter=read,
            clock=clock,
            sleeper=clock.advance,
        )
        self.assertFalse(result)
        self.assertGreaterEqual(clock.t, 0.5)


class TestWindowDaemon(unittest.TestCase):
    def test_suspends_after_window_without_session(self):
        clock = FakeClock()
        calls = []

        def suspend():
            calls.append(clock.t)
            raise StopTest

        daemon = rw.WindowDaemon(
            detect_session=lambda: False,
            suspend=suspend,
            inhibitor=FakeInhibitor(),
            clock=clock,
            sleeper=clock.advance,
            window_seconds=120,
            grace_seconds=120,
            poll_seconds=10,
        )
        with self.assertRaises(StopTest):
            daemon.run()
        self.assertEqual(calls, [120])

    def test_active_session_holds_awake_then_grace_before_suspend(self):
        clock = FakeClock()
        calls = []
        inhibitor = FakeInhibitor()
        held_at_suspend = []

        def suspend():
            calls.append(clock.t)
            held_at_suspend.append(inhibitor.held)
            raise StopTest

        daemon = rw.WindowDaemon(
            detect_session=lambda: clock.t <= 130,
            suspend=suspend,
            inhibitor=inhibitor,
            clock=clock,
            sleeper=clock.advance,
            window_seconds=120,
            grace_seconds=120,
            poll_seconds=10,
        )
        with self.assertRaises(StopTest):
            daemon.run()
        self.assertEqual(calls, [250])
        self.assertGreaterEqual(inhibitor.acquire_count, 1)
        self.assertEqual(held_at_suspend, [False])
        self.assertFalse(inhibitor.held)

    def test_suspend_failure_retries(self):
        clock = FakeClock()
        calls = []

        def suspend():
            calls.append(clock.t)
            if len(calls) == 2:
                raise StopTest
            return False

        daemon = rw.WindowDaemon(
            detect_session=lambda: False,
            suspend=suspend,
            inhibitor=FakeInhibitor(),
            clock=clock,
            sleeper=clock.advance,
            window_seconds=120,
            grace_seconds=120,
            poll_seconds=10,
            retry_seconds=7,
        )
        with self.assertRaises(StopTest):
            daemon.run()
        self.assertEqual(calls, [120, 127])

    def test_resume_starts_a_new_window(self):
        clock = FakeClock()
        calls = []

        def suspend():
            calls.append(clock.t)
            clock.advance(1800)
            return True

        inhibitor = FakeInhibitor()
        daemon = rw.WindowDaemon(
            detect_session=lambda: False,
            suspend=suspend,
            inhibitor=inhibitor,
            clock=clock,
            sleeper=clock.advance,
            window_seconds=120,
            grace_seconds=120,
            poll_seconds=10,
        )
        daemon.run(max_iterations=20)
        self.assertEqual(calls, [120])
        self.assertFalse(inhibitor.held)


if __name__ == "__main__":
    unittest.main()
