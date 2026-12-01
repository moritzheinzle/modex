"""Unit tests for the upgraded Modex AI backend (math, widgets, vision, input, routing, shell tiers)."""

from __future__ import annotations

import contextlib
import io
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent))
import desktop_ctrl
import math_engine
import modex_ai as ai
import widgets_tools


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
    return [json.loads(line) for line in buf.getvalue().splitlines() if line.strip()]


class MathEngineTests(unittest.TestCase):
    def test_fast_arithmetic(self):
        r = math_engine.try_fast_arithmetic("1 + 2")
        self.assertIsNotNone(r)
        self.assertEqual(r["result"], "3")

        r2 = math_engine.try_fast_arithmetic("25% of 200")
        self.assertEqual(r2["result"], "50")

        r3 = math_engine.try_fast_arithmetic("sqrt(144) + 2^3")
        self.assertEqual(r3["result"], "20")

    def test_integrals_and_calculus(self):
        r1 = math_engine.solve_symbolic("integrate x^2 dx")
        self.assertTrue(r1["ok"])
        self.assertEqual(r1["operation"], "integral")
        self.assertIn("x**3/3", r1["result"])

        r2 = math_engine.solve_symbolic("integrate x^2 from 0 to 1")
        self.assertTrue(r2["ok"])
        self.assertEqual(r2["operation"], "definite_integral")
        self.assertEqual(r2["result"], "1/3")

        r3 = math_engine.solve_symbolic("diff sin(x^2)")
        self.assertTrue(r3["ok"])
        self.assertEqual(r3["operation"], "derivative")
        self.assertIn("cos(x**2)", r3["result"])

        r4 = math_engine.solve_symbolic("limit sin(x)/x as x -> 0")
        self.assertTrue(r4["ok"])
        self.assertEqual(r4["result"], "1")

        r5 = math_engine.solve_symbolic("solve x^2 - 5x + 6 = 0")
        self.assertTrue(r5["ok"])
        self.assertIn("2", r5["result"])
        self.assertIn("3", r5["result"])


class FastPathAndRoutingTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.quota = ai.Quota(Path(self.tmp.name) / "q.json", 10, 200)

    def test_fast_first_routing(self):
        self.assertEqual(ai.route_model("what is the capital of France?")[0], ai.MODEL_FAST)
        self.assertEqual(ai.route_model("click the save button on my screen")[0], ai.MODEL_BALANCED)
        self.assertEqual(ai.route_model("/deep explain quantum entanglement")[0], ai.MODEL_BALANCED)
        self.assertEqual(ai.route_model("/fast click something")[0], ai.MODEL_FAST)

    def test_bare_app_name_launches_locally(self):
        apps = Path(self.tmp.name) / "applications"
        apps.mkdir()
        (apps / "firefox.desktop").write_text("[Desktop Entry]\nType=Application\nName=Firefox\nExec=/usr/bin/firefox %u\n")
        with (
            mock.patch.dict(os.environ, {"XDG_DATA_HOME": self.tmp.name, "XDG_DATA_DIRS": "/nonexistent"}),
            mock.patch.object(ai, "run_cmd", return_value=(True, "")) as rc,
        ):
            ev = events(ai.main, ["firefox"], client_factory=lambda k: self.fail("should not call API"), quota=self.quota)
        self.assertEqual(ev[0]["model"], "local-fastpath")
        self.assertEqual(ev[-1]["type"], "response")
        rc.assert_called_once_with(["niri", "msg", "action", "spawn", "--", "/usr/bin/firefox"])

    def test_math_fastpath_emits_widget_without_api(self):
        ev = events(ai.main, ["integrate x^2 from 0 to 1"], client_factory=lambda k: self.fail("no API"), quota=self.quota)
        types = [e["type"] for e in ev]
        self.assertIn("widget", types)
        w = next(e for e in ev if e["type"] == "widget")
        self.assertEqual(w["kind"], "math")
        self.assertEqual(w["data"]["result"], "1/3")

    def test_timer_fastpath_emits_widget(self):
        with (
            mock.patch.dict(os.environ, {"MODEX_STATE_DIR": self.tmp.name}),
            mock.patch.object(widgets_tools.subprocess, "Popen") as popen,
        ):
            popen.return_value.pid = 99999
            ev = events(ai.main, ["timer 5m pasta"], client_factory=lambda k: self.fail("no API"), quota=self.quota)
        w = next(e for e in ev if e["type"] == "widget")
        self.assertEqual(w["kind"], "timer")
        self.assertEqual(w["data"]["label"], "pasta")
        self.assertEqual(w["data"]["durationSec"], 300)


class ShellClassifierTests(unittest.TestCase):
    def test_tiered_classification(self):
        self.assertEqual(widgets_tools.classify_shell_command("ls -la /tmp"), "safe")
        self.assertEqual(widgets_tools.classify_shell_command("ps aux | grep firefox"), "safe")
        self.assertEqual(widgets_tools.classify_shell_command("git status"), "safe")
        self.assertEqual(widgets_tools.classify_shell_command("pacman -Qs python"), "safe")
        self.assertEqual(widgets_tools.classify_shell_command("sudo pacman -S ydotool"), "confirm")
        self.assertEqual(widgets_tools.classify_shell_command("echo hi > /tmp/x"), "confirm")
        self.assertEqual(widgets_tools.classify_shell_command("rm -rf /tmp/foo"), "confirm")
        self.assertEqual(widgets_tools.classify_shell_command("rm -rf /"), "blocked")

    def test_run_shell_command_confirm_halts_turn(self):
        q = ai.Quota(Path(tempfile.mkdtemp()) / "q.json", 10, 200)
        client = FakeClient([reply([call("run_shell_command", {"command": "sudo pacman -Syu", "reason": "update"})])])
        ev = events(ai.run_turn, client, q, ai.MODEL_FAST, "update system", {})
        self.assertEqual(len(client.calls), 1)
        self.assertIn("confirm", [e["type"] for e in ev])


class VisionAndPointerTests(unittest.TestCase):
    def test_capture_screen_attaches_image_content_part(self):
        q = ai.Quota(Path(tempfile.mkdtemp()) / "q.json", 10, 200)
        fake_cap = {
            "ok": True,
            "target": "screen",
            "image_b64": "AAAA",
            "mime_type": "image/jpeg",
            "logical_width": 1920,
            "logical_height": 1080,
            "orig_width": 1920,
            "orig_height": 1080,
            "scaled_width": 1280,
            "scaled_height": 720,
        }
        client = FakeClient([
            reply([call("capture_screen", {"target": "screen"}, "c1")], rid="i1"),
            reply(text="I see your terminal.", rid="i2"),
        ])
        with mock.patch.object(desktop_ctrl, "capture_screenshot", return_value=fake_cap):
            ev = events(ai.run_turn, client, q, ai.MODEL_BALANCED, "what is on my screen?", {})
        self.assertEqual(len(client.calls), 2)
        result_parts = client.calls[1]["input"][0]["result"]
        self.assertEqual(len(result_parts), 2)
        self.assertEqual(result_parts[0]["type"], "text")
        self.assertEqual(result_parts[1], {"type": "image", "data": "AAAA", "mime_type": "image/jpeg"})
        self.assertIn({"type": "response", "text": "I see your terminal."}, ev)

    def test_mouse_graceful_hint_when_no_backend(self):
        with mock.patch.object(desktop_ctrl, "detect_input_backend", return_value=None):
            res, halt = ai.execute_tool("mouse_click", {"x": 100, "y": 200})
        self.assertFalse(res["ok"])
        self.assertFalse(halt)
        self.assertIn("ydotool", res["error"])

    def test_harness_context_injection(self):
        with tempfile.TemporaryDirectory() as td:
            st = Path(td) / "state"
            cf = Path(td) / "cfg"
            st.mkdir()
            cf.mkdir()
            (cf / "ai-memory.md").write_text("Prefer Celsius and Firefox.")
            (st / "ai-geo-cache.json").write_text(json.dumps({"city": "Berlin, Germany"}))
            with mock.patch.object(desktop_ctrl, "niri_json", return_value=[]):
                ctx = desktop_ctrl.get_extended_context(
                    cfg={"theme": "obsidian", "barStyle": "islands"},
                    state_dir=st,
                    config_dir=cf,
                )
        self.assertIn("now", ctx)
        self.assertEqual(ctx["shell"], {"theme": "obsidian", "barStyle": "islands"})
        self.assertEqual(ctx["city"], "Berlin, Germany")
        self.assertEqual(ctx["user_memory"], "Prefer Celsius and Firefox.")
        self.assertIn("input_backend", ctx)


if __name__ == "__main__":
    unittest.main()
