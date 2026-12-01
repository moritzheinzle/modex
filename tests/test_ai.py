import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import contextlib
import io
import json
import os
import sys
import tempfile
import threading
import unittest
from datetime import datetime
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "ai"))
import modex_ai as ai  # noqa: E402

SECRET = "AIzaSyFAKEKEYFAKEKEYFAKEKEYFAKEKEY12345"


def call(name, args, cid="c1"):
    return SimpleNamespace(type="function_call", name=name, arguments=args, id=cid)


def reply(steps=(), text="", rid="i1"):
    return SimpleNamespace(id=rid, steps=list(steps), output_text=text)


class FakeClient:
    def __init__(self, replies):
        self.replies = list(replies)
        self.calls = []
        self.interactions = self

    def create(self, **kw):
        self.calls.append(kw)
        r = self.replies.pop(0) if len(self.replies) > 1 else self.replies[0]
        if isinstance(r, BaseException):
            raise r
        return r


def events(fn, *a, **kw):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        fn(*a, **kw)
    return [json.loads(l) for l in buf.getvalue().splitlines()]


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.quota = ai.Quota(Path(self.tmp.name) / "ai-quota.json", 10, 200)
        p = mock.patch.object(ai, "run_cmd", return_value=(True, ""))
        self.run_cmd = p.start()
        self.addCleanup(p.stop)


class QuotaTests(Base):
    def test_concurrency_exactly_limit(self):
        client = FakeClient([reply(text="x")])
        results = []

        def worker():
            try:
                ai.call_model(client, self.quota, ai.MODEL_FAST, input="hi")
                results.append("ok")
            except ai.QuotaExceeded:
                results.append("refused")

        with contextlib.redirect_stdout(io.StringIO()):
            ts = [threading.Thread(target=worker) for _ in range(40)]
            [t.start() for t in ts]
            [t.join() for t in ts]
        self.assertEqual(results.count("ok"), 10)
        self.assertEqual(len(client.calls), 10)
        self.assertEqual(self.quota.status()["dayLeft"], 190)

    def test_refusal_before_call(self):
        q = ai.Quota(Path(self.tmp.name) / "q2.json", 1, 200)
        client = FakeClient([reply(text="x")])
        with contextlib.redirect_stdout(io.StringIO()):
            ai.call_model(client, q, ai.MODEL_FAST, input="a")
            with self.assertRaises(ai.QuotaExceeded):
                ai.call_model(client, q, ai.MODEL_FAST, input="b")
        self.assertEqual(len(client.calls), 1)

    def test_quota_event_after_call_and_day_reset(self):
        now = [datetime(2026, 3, 1, 23, 59, 0).timestamp()]
        q = ai.Quota(Path(self.tmp.name) / "q3.json", 10, 2, clock=lambda: now[0])
        client = FakeClient([reply(text="x")])
        ev = events(lambda: [ai.call_model(client, q, ai.MODEL_FAST, input="a") for _ in range(2)])
        self.assertEqual([e["type"] for e in ev], ["quota", "quota"])
        self.assertEqual(ev[-1]["dayLeft"], 0)
        with contextlib.redirect_stdout(io.StringIO()), self.assertRaises(ai.QuotaExceeded) as cm:
            ai.call_model(client, q, ai.MODEL_FAST, input="c")
        self.assertEqual(cm.exception.scope, "day")
        now[0] += 120  # local midnight passed
        self.assertEqual(q.status()["dayLeft"], 2)

    def test_limits_clamped(self):
        self.assertEqual(ai.load_limits({"ai": {"perMinute": 999, "perDay": 5000}}), (10, 200))
        self.assertEqual(ai.load_limits({"ai": {"perMinute": 3, "perDay": 50}}), (3, 50))
        self.assertEqual(ai.load_limits({"ai": {"perMinute": "x"}}), (10, 200))
        self.assertEqual(ai.load_limits({}), (10, 200))

    def test_quota_flag_spends_nothing(self):
        ev = events(ai.main, ["--quota"], quota=self.quota)
        self.assertEqual(ev, [{"type": "quota", "minuteLeft": 10, "dayLeft": 200, "resetSec": 0}])


class AllowlistTests(Base):
    def test_unknown_model_never_calls(self):
        client = FakeClient([reply(text="x")])
        for m in ("gemini-4-argon", "gemini-2.0-flash", ""):
            with self.assertRaises(ai.ModelNotAllowed):
                ai.call_model(client, self.quota, m, input="a")
        self.assertEqual(client.calls, [])
        self.assertEqual(self.quota.status()["dayLeft"], 200)

    def test_allowlist_exact_and_routing(self):
        self.assertEqual(set(ai.ALLOWED_MODELS), {"gemini-3.5-flash-lite", "gemini-4-hydrogen"})
        for p in ("/pro hello", "deep: refactor this", "refactor my sql"):
            self.assertIn(ai.route_model(p)[0], ai.ALLOWED_MODELS)
        self.assertEqual(ai.route_model("/fast hi")[2], "hi")


class TurnTests(Base):
    def run_turn(self, client, ctx=None):
        return events(ai.run_turn, client, self.quota, ai.MODEL_FAST, "do it", ctx or {})

    def test_all_results_sent(self):
        client = FakeClient([reply([call("toggle_mute", {}, "a"), call("set_volume", {"percent": 30}, "b")], rid="i1"),
                             reply(text="done", rid="i2")])
        ev = self.run_turn(client)
        self.assertEqual(len(client.calls), 2)
        sent = client.calls[1]["input"]
        self.assertEqual([r["call_id"] for r in sent], ["a", "b"])
        self.assertEqual(client.calls[1]["previous_interaction_id"], "i1")
        self.assertIn({"type": "response", "text": "done"}, ev)

    def test_confirm_stops_turn(self):
        client = FakeClient([reply([call("propose_shell_command", {"command": "ls", "reason": "list"})])])
        ev = self.run_turn(client)
        self.assertEqual(len(client.calls), 1)
        self.assertEqual([e["type"] for e in ev if e["type"] != "quota"], ["confirm"])

    def test_max_hops(self):
        self.quota = ai.Quota(Path(self.tmp.name) / "q5.json", 50, 200)
        client = FakeClient([reply([call("toggle_mute", {})])])
        ev = self.run_turn(client)
        self.assertEqual(ai.MAX_HOPS, 10)
        self.assertGreaterEqual(ai.MAX_GUI_HOPS, ai.MAX_HOPS)
        self.assertEqual(len(client.calls), 11)  # first call + 10 hops, then a clean stop
        self.assertEqual(self.run_cmd.call_count, 10)
        self.assertEqual(ev[-1]["type"], "response")

    def test_quota_refuses_before_the_eleventh_call_of_a_minute(self):
        client = FakeClient([reply([call("toggle_mute", {})])])
        ev = self.run_turn(client)
        self.assertEqual(len(client.calls), 10)
        self.assertIn("error", [e["type"] for e in ev])

    def test_quota_stops_mid_loop_cleanly(self):
        q = ai.Quota(Path(self.tmp.name) / "q4.json", 1, 200)
        client = FakeClient([reply([call("toggle_mute", {})])])
        ev = events(ai.run_turn, client, q, ai.MODEL_FAST, "x", {})
        self.assertEqual(len(client.calls), 1)
        self.assertIn("error", [e["type"] for e in ev])

    def test_429_friendly_no_retry_no_key(self):
        ai._SECRETS.add(SECRET)
        err = RuntimeError(f"429 RESOURCE_EXHAUSTED https://x/y?key={SECRET}")
        client = FakeClient([err])
        ev = self.run_turn(client)
        self.assertEqual(len(client.calls), 1)
        text = json.dumps(ev)
        self.assertNotIn(SECRET, text)
        self.assertTrue(any(e["type"] == "error" and "429" in e["text"] for e in ev))

    def test_generic_error_redacts_key(self):
        ai._SECRETS.add(SECRET)
        ev = self.run_turn(FakeClient([RuntimeError(f"boom {SECRET} and AIzaSy{'A' * 30}")]))
        self.assertNotIn(SECRET, json.dumps(ev))
        self.assertNotIn("AIzaSyAAAA", json.dumps(ev))

    def test_context_flag(self):
        client = FakeClient([reply(text="ok")])
        self.run_turn(client, {"focused": {"app_id": "foot", "title": "t"}, "workspaces": []})
        self.assertIn("foot", client.calls[0]["system_instruction"])
        with mock.patch.object(ai, "run_cmd", return_value=(True, "[]")):
            self.assertEqual(ai.get_context({"ai": {"sendContext": False}}), {})
            self.assertEqual(set(ai.get_context({})), {"focused", "workspaces"})

    def test_input_cap(self):
        ev = events(ai.main, ["x" * 5000], client_factory=lambda k: self.fail("no client"), quota=self.quota)
        self.assertEqual(ev[0]["type"], "error")


class ToolTests(Base):
    def test_validation(self):
        bad = [("set_theme", {"theme": "apple"}), ("set_bar_style", {"style": "capsules"}),
               ("set_volume", {"percent": 500}), ("set_volume", {"percent": True}),
               ("set_wifi", {"enabled": "yes"}), ("focus_workspace", {"idx": 0}),
               ("launch_app", {"app_name": "firefox; rm -rf /"}), ("launch_app", {"app_name": "/bin/sh"}),
               ("nope", {}), ("set_theme", "[1]")]
        for name, args in bad:
            res, stop = ai.execute_tool(name, args)
            self.assertFalse(res["ok"], (name, args))
        self.run_cmd.assert_not_called()

    def test_theme_and_bar_use_ctl_argv(self):
        with contextlib.redirect_stdout(io.StringIO()):
            ai.execute_tool("set_theme", {"theme": "glass-light"})
            ai.execute_tool("set_bar_style", {"style": "islands"})
        self.assertEqual(self.run_cmd.call_args_list[0].args[0][1:], ["theme", "glass-light"])
        self.assertEqual(self.run_cmd.call_args_list[1].args[0][1:], ["bar", "islands"])

    def test_launch_only_installed_desktop_entries_no_shell(self):
        d = Path(self.tmp.name) / "applications"
        d.mkdir()
        (d / "foo.desktop").write_text("[Desktop Entry]\nType=Application\nName=Foo\nExec=/usr/bin/foo --bar %U\n")
        with mock.patch.dict(os.environ, {"XDG_DATA_HOME": self.tmp.name, "XDG_DATA_DIRS": "/nonexistent"}), \
                mock.patch.object(ai.shutil, "which", return_value="/usr/bin/foo"):
            with contextlib.redirect_stdout(io.StringIO()):
                res, _ = ai.execute_tool("launch_app", {"app_name": "foo"})
                res2, _ = ai.execute_tool("launch_app", {"app_name": "bar"})
        self.assertTrue(res["ok"])
        self.assertEqual(self.run_cmd.call_args.args[0], ["niri", "msg", "action", "spawn", "--", "/usr/bin/foo", "--bar"])
        self.assertFalse(res2["ok"])


if __name__ == "__main__":
    unittest.main()
