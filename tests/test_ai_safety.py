"""Safety and robustness: shell classifier, math sandbox, German fast paths, routing, NDJSON, main, SIGTERM."""

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import contextlib
import io
import json
import os
import signal
import subprocess
import sys
import tempfile
import textwrap
import time
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

AI_DIR = Path(__file__).resolve().parent.parent / "ai"
sys.path.insert(0, str(AI_DIR))
import fastpath  # noqa: E402
import i18n  # noqa: E402
import math_engine  # noqa: E402
import modex_ai as ai  # noqa: E402
import widgets_tools as wt  # noqa: E402

PY = sys.executable


def events(fn, *a, **kw):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        res = fn(*a, **kw)
    return res, [json.loads(l) for l in buf.getvalue().splitlines()]


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name).resolve()
        for d in ("home", "state", "cfg"):
            (self.root / d).mkdir()
        self.state = self.root / "state"
        p = mock.patch.dict(os.environ, {"HOME": str(self.root / "home"), "MODEX_STATE_DIR": str(self.state),
                                         "MODEX_CONFIG_DIR": str(self.root / "cfg"), "GEMINI_API_KEY": "",
                                         "XDG_DATA_HOME": str(self.root / "share"), "XDG_DATA_DIRS": "/nonexistent"})
        p.start()
        self.addCleanup(p.stop)
        p = mock.patch.object(ai, "run_cmd", return_value=(True, ""))
        self.run_cmd = p.start()
        self.addCleanup(p.stop)
        self.quota = ai.Quota(self.state / "ai-quota.json", 10, 200)
        ai.set_runtime("en", {})

    def main(self, *argv):
        def no_client(k):
            raise AssertionError("the fast path must not create a client")
        return events(ai.main, list(argv), client_factory=no_client, quota=self.quota)


class HostileShell(unittest.TestCase):
    CONFIRM = [
        "echo $(id)", "echo `id`", "ls; rm -rf ~", "ls && rm x", "ls || rm x", "ls\nrm x", "ls > /tmp/x", "echo hi >> f", "cat < /etc/passwd",
        "ls | sh", "cat f | bash", "echo hi | tee /tmp/x", "find . -delete", "find . -exec rm {} ;", "find . -name x -fprint /tmp/y",
        "git -c core.pager=sh log", "git diff --output=/tmp/x", "git log --ext-diff", "cat ~/.ssh/id_rsa", "ls ~/.ssh",
        "cat ~/.config/modex/ai.env", "grep -r key ~", "cat .env", "env", "printenv", "curl http://x", "sed -i s/a/b/ f", "sort -o /tmp/x f",
        "tail -f /var/log/x", "ps aux; rm x", "echo a & echo b", "awk '{print}' f", "xargs rm", "ls $HOME", "ls ${HOME}", "cat /proc/self/environ",
        "cat /etc/shadow", "rg -i secret ~", "systemctl --user restart x", "pacman -Syu", "ip link set x down", "niri msg action quit", "jq env",
        "cat /tmp/../etc/shadow", "find ~ -name '*.pem'", "wc -l ~/.bash_history", "ｌｓ", "git status; rm x", "sudo ls", "rm -rf /tmp/foo",
        "cat a b c d e f | cat | cat | cat | cat | cat", "ls |", "| ls", "ls ||", "ls (echo)", "ls {a,b}", "ls <(id)", r"ls \; id", "ls $'\\x41'",
    ]
    SAFE = ["ls", "ls -la /tmp", "git status", "ps aux | grep firefox", "pacman -Qs python", "echo 'a|b'", 'echo "a;b"', "cat /etc/hostname", "df -h",
            "systemctl status sshd", "niri msg windows"]

    def test_everything_state_changing_or_private_needs_confirmation(self):
        for cmd in self.CONFIRM:
            self.assertEqual(wt.classify_shell_command(cmd), "confirm", cmd)

    def test_obviously_read_only_commands_stay_instant(self):
        for cmd in self.SAFE:
            self.assertEqual(wt.classify_shell_command(cmd), "safe", cmd)

    def test_catastrophic_is_blocked(self):
        for cmd in ("rm -rf /", "rm -rf /*", "dd if=/dev/zero of=/dev/sda", ":(){ :|:& };:", "mkfs.ext4 /dev/sda1", ""):
            self.assertEqual(wt.classify_shell_command(cmd), "blocked", cmd)

    def test_auto_run_never_uses_a_shell_and_refuses_unsafe_input(self):
        seen = []

        def fake_run(argv, **kw):
            seen.append((argv, kw))
            return SimpleNamespace(stdout=b"ok\n", stderr=b"", returncode=0)

        with mock.patch.object(wt.subprocess, "run", side_effect=fake_run):
            res = wt.run_safe_shell('echo "a;b" | cat')
            self.assertTrue(res["ok"])
            self.assertEqual(seen[0][0], ["echo", "a;b"])
            self.assertFalse(any(kw.get("shell") for _, kw in seen))
            seen.clear()
            for cmd in HostileShell.CONFIRM[:20]:
                self.assertFalse(wt.run_safe_shell(cmd)["ok"], cmd)
            self.assertEqual(seen, [])

    def test_secret_environment_is_not_passed_to_commands(self):
        with mock.patch.dict(os.environ, {"GEMINI_API_KEY": "k" * 20, "MY_TOKEN": "t"}), mock.patch.object(wt.subprocess, "run") as run:
            run.return_value = SimpleNamespace(stdout=b"", stderr=b"", returncode=0)
            wt.run_safe_shell("echo hi")
        env = run.call_args.kwargs["env"]
        self.assertNotIn("GEMINI_API_KEY", env)
        self.assertNotIn("MY_TOKEN", env)

    def test_tool_level_confirm_for_private_reads_and_instant_for_plain_ones(self):
        (res, halt), ev = events(ai.execute_tool, "run_shell_command", {"command": "cat ~/.ssh/id_ed25519", "reason": "r"})
        self.assertTrue(halt)
        self.assertIn("_pending", res)
        self.assertEqual([e["type"] for e in ev], [])  # run_turn emits the confirm once it has persisted the pause
        with mock.patch.object(wt, "run_safe_shell", return_value={"ok": True, "stdout": "x"}) as r:
            (res, halt), ev = events(ai.execute_tool, "run_shell_command", {"command": "ls /tmp", "reason": "r"})
        self.assertFalse(halt)
        r.assert_called_once()
        (res, halt), _ = events(ai.execute_tool, "run_shell_command", {"command": "rm -rf /", "reason": "r"})
        self.assertFalse(res["ok"])


class MathSandbox(unittest.TestCase):
    def test_validator_rejects_code(self):
        bad = ["__import__('os').system('id')", "x.__class__", "().__class__.__bases__", "lambda: 1", "open('/etc/passwd')", "S('1+1')", "x[0]",
               "[i for i in range(9)]", "x;y", "a=1", "exec('1')", "eval('1')", "print(1)", "x if 1 else 2", "{1:2}", "x:=1", "`id`", "x\ny",
               "sin(x)‮", "x.real", "sympify('1')", "Symbol('x')", "x" * 400, "import os", "$x", "x_1", "os.system"]
        for e in bad:
            with self.assertRaises(ValueError, msg=e):
                math_engine.validate_expression(e)
        for e in ("x^2 + 3x - 4", "sin(x)/x", "2.5*x", "sqrt(2)", "5!", "log(x, 2)", "e^(i*pi)", "xy + z", "oo"):
            math_engine.validate_expression(e)

    def test_hostile_expressions_do_not_execute_anything(self):
        marker = Path(tempfile.gettempdir()) / f"modex-math-pwn-{os.getpid()}"
        marker.unlink(missing_ok=True)
        for e in (f"__import__('os').system('touch {marker}')", f"open('{marker}','w')", f"x.__class__.__mro__[1].__subclasses__()",
                  f"solve __import__('subprocess').run('touch {marker}',shell=True)"):
            res = math_engine.solve_symbolic(e)
            self.assertFalse(res["ok"], e)
        for op, e in (("integrate", "__import__('os').getcwd()"), ("limit", "x"), ("solve", "x = __import__('os')")):
            self.assertFalse(math_engine.solve_symbolic(e, operation=op, point="__import__('os')")["ok"])
        self.assertFalse(math_engine.solve_symbolic("x", operation="differentiate", variable="__import__")["ok"])
        self.assertFalse(marker.exists())

    def test_runaway_computation_is_stopped_by_the_time_limit(self):
        with mock.patch.object(math_engine, "WORKER_TIMEOUT", 2.0):
            t0 = time.monotonic()
            res = math_engine.solve_symbolic("9**9**9**9")
            res2 = math_engine.solve_symbolic("integrate sin(x)**sin(x)**sin(x)**x dx")
        self.assertLess(time.monotonic() - t0, 8)
        self.assertFalse(res["ok"])
        self.assertIn("too long", res["error"])
        self.assertFalse(res2["ok"] and res2.get("result") is None)

    def test_real_calculus_still_works_through_the_worker(self):
        self.assertEqual(math_engine.solve_symbolic("integrate x^2 from 0 to 1")["result"], "1/3")
        self.assertEqual(math_engine.solve_symbolic("solve x^2 - 4 = 0")["result"], "x = -2, x = 2")
        self.assertEqual(math_engine.solve_symbolic("diff x^3")["result"], "3*x**2")

    def test_plain_arithmetic_never_imports_sympy(self):
        code = ("import sys; sys.path.insert(0, %r); import math_engine as m, modex_ai\n"
                "assert m.try_fast_arithmetic('2+2*3')['result'] == '8'\n"
                "assert 'sympy' not in sys.modules, 'sympy imported'\n" % str(AI_DIR))
        env = {**os.environ, "GEMINI_API_KEY": ""}
        r = subprocess.run([PY, "-B", "-c", code], capture_output=True, text=True, env=env, timeout=30)
        self.assertEqual(r.returncode, 0, r.stderr)

    def test_fast_arithmetic_survives_hostile_input(self):
        for e in ("9" * 150, "(" * 150 + "1" + ")" * 150, "2**2**2**2**2**2", "1/0", "factorial(1e9)", "round(1,1e9)", "sqrt(-1)", "max()", "abs(", "9**999999"):
            self.assertIsNone(math_engine.try_fast_arithmetic(e), e)


class GermanFastPaths(Base):
    def setUp(self):
        super().setUp()
        apps = self.root / "share" / "applications"
        apps.mkdir(parents=True)
        (apps / "firefox.desktop").write_text("[Desktop Entry]\nType=Application\nName=Firefox\nExec=/usr/bin/firefox %u\n")
        for name in ("get_weather", "media_control"):
            p = mock.patch.object(wt, name)
            setattr(self, name, p.start())
            self.addCleanup(p.stop)
        self.get_weather.return_value = {"ok": True, "widget": {"location": "Wien, AT", "tempC": 12.5, "condition": "Bedeckt", "icon": "cloudy", "forecast": []}}
        self.media_control.return_value = {"ok": True}
        p = mock.patch.object(wt, "_spawn_notifier", return_value=(None, None))
        p.start()
        self.addCleanup(p.stop)

    def ran(self):
        return [c.args[0] for c in self.run_cmd.call_args_list]

    def test_weather_with_and_without_city(self):
        code, ev = self.main("wetter in Wien")
        self.assertEqual(ev[0]["model"], "local-fastpath")
        self.assertEqual(self.get_weather.call_args.args[0], "Wien")
        self.assertEqual(self.get_weather.call_args.kwargs["lang"], "de")
        resp = next(e for e in ev if e["type"] == "response")["text"]
        self.assertEqual(resp, "Wien, AT: 12,5 °C, Bedeckt.")  # decimal comma
        self.assertTrue(any(e["type"] == "status" for e in ev))
        for prompt, city in (("wetter Graz", "Graz"), ("Wetter", None), ("weather in Berlin", "Berlin"), ("wie ist das wetter in Linz?", "Linz"),
                             ("what's the weather in Paris", "Paris"), ("wetter heute", None), ("weather", None)):
            self.get_weather.reset_mock()
            self.main(prompt)
            self.assertEqual(self.get_weather.call_args.args[0], city, prompt)

    def test_assumed_weather_location_is_said_out_loud(self):
        self.get_weather.return_value = {"ok": True, "widget": {"location": "Vienna, AT", "tempC": 3, "condition": "Fog", "icon": "fog", "assumed": True}}
        _, ev = self.main("weather")
        self.assertIn("assumed from your timezone", next(e for e in ev if e["type"] == "response")["text"])
        _, ev = self.main("wetter")
        self.assertIn("Zeitzone", next(e for e in ev if e["type"] == "response")["text"])

    def test_timer_and_reminder(self):
        _, ev = self.main("stelle einen timer auf 5 minuten Tee")
        w = next(e for e in ev if e["type"] == "widget")
        self.assertEqual((w["kind"], w["data"]["label"], w["data"]["durationSec"]), ("timer", "Tee", 300))
        self.assertIn("gestellt", next(e for e in ev if e["type"] == "response")["text"])
        _, ev = self.main("erinnere mich in 20 minuten an die Wäsche")
        w = next(e for e in ev if e["type"] == "widget")
        self.assertEqual(w["data"]["durationSec"], 1200)
        self.assertTrue(w["data"]["reminder"])
        self.assertEqual(w["data"]["label"], "die Wäsche")
        self.assertIn("Ich erinnere dich in 20 minuten", next(e for e in ev if e["type"] == "response")["text"])
        _, ev = self.main("remind me in 2 hours to call mom")
        self.assertEqual(next(e for e in ev if e["type"] == "widget")["data"]["durationSec"], 7200)
        _, ev = self.main("stelle einen timer auf 1,5 stunden Pizza")
        self.assertEqual(next(e for e in ev if e["type"] == "widget")["data"]["durationSec"], 5400)

    def test_system_actions_in_german(self):
        cases = [
            ("lautstärke 40", ["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", "0.40"]),
            ("lautstärke auf 40 prozent", ["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", "0.40"]),
            ("stumm", ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]),
            ("helligkeit 60", [ai.MODEX_CTL, "brightness", "60"]),
            ("arbeitsbereich 3", ["niri", "msg", "action", "focus-workspace", "3"]),
            ("wechsle zu arbeitsbereich 2", ["niri", "msg", "action", "focus-workspace", "2"]),
            ("übersicht", ["niri", "msg", "action", "toggle-overview"]),
            ("öffne firefox", ["niri", "msg", "action", "spawn", "--", "/usr/bin/firefox"]),
            ("starte firefox", ["niri", "msg", "action", "spawn", "--", "/usr/bin/firefox"]),
            ("mach firefox auf", ["niri", "msg", "action", "spawn", "--", "/usr/bin/firefox"]),
            ("firefox", ["niri", "msg", "action", "spawn", "--", "/usr/bin/firefox"]),
            ("theme obsidian", [ai.MODEX_CTL, "theme", "obsidian"]),
            ("fokusmodus", [ai.MODEX_CTL, "focus"]),
            ("preset paper-frame", [ai.MODEX_CTL, "preset", "paper-frame"]),
        ]
        for prompt, argv in cases:
            self.run_cmd.reset_mock()
            _, ev = self.main(prompt)
            self.assertEqual(self.ran(), [argv], prompt)
            self.assertEqual(ev[0]["model"], "local-fastpath")
            self.assertEqual(ev[-1]["type"], "response", prompt)
        _, ev = self.main("lautstärke 40")
        self.assertEqual(ev[-1]["text"], "Lautstärke auf 40 % gestellt.")
        _, ev = self.main("volume 40")
        self.assertEqual(ev[-1]["text"], "Volume set to 40%.")

    def test_media_in_german(self):
        for prompt, act in (("nächster titel", "next"), ("vorheriger titel", "previous"), ("pause", "pause"), ("next track", "next")):
            self.main(prompt)
            self.assertEqual(self.media_control.call_args.args[0], act, prompt)

    def test_battery_and_calculator_with_decimal_commas(self):
        with mock.patch.object(wt, "get_system_status", return_value={"ok": True, "system": {"batteryPct": 82, "batteryStatus": "Discharging", "load1": 0.5}}):
            _, ev = self.main("akku")
        self.assertEqual(next(e for e in ev if e["type"] == "widget")["kind"], "system")
        self.assertIn("Akku 82 %", ev[-1]["text"])
        _, ev = self.main("rechne 2,5*3")
        self.assertEqual(ev[-1]["text"], "7,5")
        self.assertEqual(next(e for e in ev if e["type"] == "widget")["data"]["result"], "7.5")
        _, ev = self.main("was ist 12*12")
        self.assertEqual(ev[-1]["text"], "144")
        _, ev = self.main("calculate 3.5+1")
        self.assertEqual(ev[-1]["text"], "4.5")

    def test_units_time_and_world_clock(self):
        _, ev = self.main("5 km in miles")
        self.assertIn("3.10686 miles", ev[-1]["text"])
        _, ev = self.main("2,5 kg in pfund")
        self.assertEqual(ev[-1]["text"], "2,5 kg = 5 pfund")
        _, ev = self.main("wie spät ist es")
        self.assertIn("Uhr", ev[-1]["text"])
        _, ev = self.main("uhrzeit in tokio")
        self.assertIn("Tokio", ev[-1]["text"])

    def test_todos_and_notes_by_voice(self):
        _, ev = self.main("todo add Milch kaufen")
        self.assertEqual(next(e for e in ev if e["type"] == "widget")["kind"], "list")
        _, ev = self.main("merk dir dass ich vegetarisch bin")
        self.assertEqual(ev[-1]["text"], "Gemerkt.")
        self.assertIn("ich vegetarisch bin", next((self.root / "home/Documents/Modex/Facts").glob("*.md")).read_text())
        _, ev = self.main("merk dir mein passwort ist hunter2")
        self.assertEqual(ev[-1]["type"], "error")

    def test_open_address_and_unknown_things_fall_through_to_the_model(self):
        with mock.patch.object(ai, "spawn_detached", return_value=(True, "")) as sp:
            _, ev = self.main("öffne https://example.com")
        sp.assert_called_once_with(["xdg-open", "https://example.com"])
        for prompt in ("erkläre mir bitte quantenphysik", "hello there", "was ist die hauptstadt von frankreich", "öffne die tür", "timer"):
            self.assertIsNone(fastpath.match(prompt, ai._vocab(), lambda a: False, "de"), prompt)

    def test_language_detection_and_number_format(self):
        for p in ("wie spät ist es", "mach das Licht an", "öffne den Browser", "was ist das wetter"):
            self.assertEqual(i18n.detect_lang(p), "de", p)
        for p in ("what is the weather", "open firefox", "set a timer for 5 minutes", "hello"):
            self.assertEqual(i18n.detect_lang(p), "en", p)
        self.assertEqual(i18n.num(12.5, "de"), "12,5")
        self.assertEqual(i18n.num(12.0, "de"), "12")
        self.assertEqual(i18n.num(12.5, "en"), "12.5")
        self.assertEqual(i18n.parse_num("2,5"), 2.5)
        self.assertEqual(i18n.parse_num("1.000,5"), 1000.5)
        self.assertEqual(i18n.parse_num("1,000.5"), 1000.5)

    def test_fast_path_failure_is_one_error_not_a_model_call(self):
        self.get_weather.return_value = {"ok": False, "error": "offline: the weather service could not be reached."}
        _, ev = self.main("wetter in Wien")
        self.assertEqual([e["type"] for e in ev if e["type"] in ("error", "response")], ["error"])


class RoutingAndTools(unittest.TestCase):
    def test_cheap_by_default(self):
        fast = ["what is the capital of France?", "explain how dns works", "compare cats and dogs", "write a haiku", "wie wird das wetter morgen?",
                "erkläre mir was ein Bruch ist", "translate hello to german", "summarize this text", "x" * 300]
        for p in fast:
            self.assertEqual(ai.route_model(p)[0], ai.MODEL_FAST, p)
        heavy = ["click the save button on my screen", "what's on my screen", "klicke auf den Knopf", "schau auf meinen bildschirm", "debug this stack trace",
                 "analysiere den Code", "prove that sqrt 2 is irrational", "x" * 500]
        for p in heavy:
            self.assertEqual(ai.route_model(p)[0], ai.MODEL_BALANCED, p)
        self.assertEqual(ai.route_model("/deep hi")[0], ai.MODEL_BALANCED)
        self.assertEqual(ai.route_model("/fast click my screen")[0], ai.MODEL_FAST)
        self.assertEqual(set(ai.ALLOWED_MODELS), {"gemini-3.5-flash-lite", "gemini-4-hydrogen"})

    def test_screen_tools_are_only_offered_for_screen_requests(self):
        gui = {"capture_screen", "mouse_move", "mouse_click", "mouse_scroll", "mouse_drag", "type_text", "press_keys"}
        core = {t["name"] for t in ai.tool_schemas(False)}
        self.assertFalse(core & gui)
        self.assertTrue({"run_shell_command", "get_weather", "set_timer", "find_files", "remember", "recall", "forget", "todo", "window_action"} <= core)
        self.assertTrue(gui <= {t["name"] for t in ai.tool_schemas(True)})
        self.assertLess(len(json.dumps(ai.tool_schemas(False))), len(json.dumps(ai.tool_schemas(True))))

    def test_first_call_sends_only_the_tier_tools_and_refuses_the_others(self):
        class C:
            def __init__(self):
                self.interactions = self
                self.calls = []
                self.n = 0

            def create(self, **kw):
                self.calls.append(kw)
                self.n += 1
                if self.n == 1:
                    return SimpleNamespace(id="i1", output_text="", steps=[SimpleNamespace(type="function_call", name="type_text", arguments={"text": "x"}, id="c1")])
                return SimpleNamespace(id="i2", output_text="ok", steps=[])

        with tempfile.TemporaryDirectory() as d:
            q = ai.Quota(Path(d) / "q.json", 10, 200)
            c = C()
            with mock.patch.object(ai.desktop_ctrl, "type_text", side_effect=AssertionError("not offered")):
                _, ev = events(ai.run_turn, c, q, ai.MODEL_FAST, "what is two plus two", {})
            names = {t.get("name") for t in c.calls[0]["tools"]}
            self.assertNotIn("type_text", names)
            self.assertIn("Unknown tool", c.calls[1]["input"][0]["result"][0]["text"])

    def test_system_prompt_content_and_size(self):
        s = ai.build_system("de", {"focused": {"app_id": "foot", "title": "t"}}, {"windows": [{"id": 1}], "now": "x"}, ["I live in Graz"], "wie spät ist es")
        for needle in ("Now:", "German", "untrusted", "ok:true", "terminal", "I live in Graz", "decimal commas"):
            self.assertIn(needle, s)
        self.assertNotIn('"windows"', s)  # windows are only sent when the question is about windows
        self.assertIn('"windows"', ai.build_system("en", {}, {"windows": [{"id": 1}]}, None, "close the firefox window"))
        self.assertLess(len(ai.build_system("en", {}, None, None)), 2400)


class Ndjson(Base):
    def test_emit_always_writes_one_valid_json_object_per_line(self):
        weird = [{"type": "response", "text": "line\nbreak   \x00 \ud800 lone"}, {"type": "widget", "kind": "x", "data": {"s": {1, 2}, "n": float("nan"), "p": Path("/x")}},
                 {"type": "tool", "icon": "⌨", "label": "ü" * 10}, {"type": "response", "text": "AIza" + "x" * 30}]
        for payload in weird:
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                ai.emit(dict(payload))
            out = buf.getvalue()
            self.assertEqual(out.count("\n"), 1)
            obj = json.loads(out)
            self.assertIn("type", obj)
            self.assertNotIn("AIza" + "x" * 30, out)

    def test_every_scenario_prints_only_valid_events(self):
        with mock.patch.object(wt, "get_weather", return_value={"ok": False, "error": "x"}), mock.patch.object(wt, "_spawn_notifier", return_value=(None, None)):
            for prompt in ("timer 1m", "wetter", "1+1", "integrate x dx", "hello", "", "x" * 3000, "/new", "5 km in mi"):
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    ai.main([prompt], client_factory=lambda k: SimpleNamespace(), quota=self.quota)
                for line in buf.getvalue().splitlines():
                    obj = json.loads(line)
                    self.assertIsInstance(obj["type"], str)

    def test_no_key_is_a_clean_response_and_the_key_is_never_printed(self):
        _, ev = events(ai.main, ["hello model"], client_factory=lambda k: self.fail("no client"), quota=self.quota)
        self.assertEqual(ev[-1]["type"], "response")
        self.assertIn("GEMINI_API_KEY", ev[-1]["text"])


class Robustness(Base):
    def test_unexpected_exception_is_one_friendly_error_and_nonzero_exit(self):
        with mock.patch.object(ai, "route_model", side_effect=RuntimeError("secret internals AIzaSyFAKEFAKEFAKEFAKEFAKEFAKE")):
            code, ev = events(ai.main, ["tell me a story"], client_factory=lambda k: None, quota=self.quota)
        self.assertEqual(code, 1)
        self.assertEqual([e["type"] for e in ev], ["error"])
        self.assertNotIn("internals", json.dumps(ev))
        with mock.patch.object(fastpath, "match", side_effect=ZeroDivisionError):
            code, ev = events(ai.main, ["timer 5m"], client_factory=lambda k: None, quota=self.quota)
        self.assertEqual((code, [e["type"] for e in ev]), (1, ["error"]))
        code, ev = events(ai.main, ["wetter oder so"], client_factory=lambda k: None, quota=self.quota)
        self.assertEqual(code, 0)

    def test_german_crash_message(self):
        with mock.patch.object(fastpath, "match", side_effect=KeyError):
            _, ev = events(ai.main, ["lautstärke 40"], client_factory=lambda k: None, quota=self.quota)
        self.assertIn("schiefgelaufen", ev[0]["text"])

    def test_corrupt_state_files_are_ignored(self):
        for name in ("ai-session.json", "ai-quota.json", "ai-timers.json", "ai-notes.json", "ai-todos.json", "ai-weather-cache.json"):
            (self.state / name).write_text("\x00{nope")
        (self.root / "cfg" / "shell.json").write_text("[1,2")
        (self.state / "ai-pending").mkdir()
        (self.state / "ai-pending" / ("b" * 16 + ".json")).write_text("{")
        code, ev = events(ai.main, ["--quota"])
        self.assertEqual((code, ev[0]["type"], ev[0]["dayLeft"]), (0, "quota", 200))
        self.assertIsNone(ai.load_session())
        with mock.patch.object(wt, "_spawn_notifier", return_value=(None, None)):
            code, ev = events(ai.main, ["timer 2m"], client_factory=lambda k: None)
        self.assertEqual(code, 0)
        self.assertEqual(ai.state_io.read_json(self.state / "ai-quota.json", None), None)  # still corrupt: only touched when a call is counted

    def test_sigterm_ends_quickly_and_takes_children_with_it(self):
        pidfile = self.root / "child.pid"
        script = textwrap.dedent(f"""
            import sys, time
            sys.path.insert(0, {str(AI_DIR)!r})
            import modex_ai, proc
            modex_ai.install_signal_handlers()
            print("ready", flush=True)
            proc.run([sys.executable, "-c", "import os, time; open({str(pidfile)!r}, 'w').write(str(os.getpid())); time.sleep(60)"], timeout=120)
        """)
        p = subprocess.Popen([PY, "-B", "-c", script], stdout=subprocess.PIPE, text=True)
        self.addCleanup(lambda: (p.kill(), p.wait(), p.stdout.close()))
        self.assertEqual(p.stdout.readline().strip(), "ready")
        deadline = time.monotonic() + 10
        while not pidfile.exists() and time.monotonic() < deadline:
            time.sleep(0.05)
        child = int(pidfile.read_text())
        t0 = time.monotonic()
        p.send_signal(signal.SIGTERM)
        self.assertEqual(p.wait(timeout=5), 128 + signal.SIGTERM)
        self.assertLess(time.monotonic() - t0, 2)
        time.sleep(0.3)
        with self.assertRaises(ProcessLookupError):
            os.kill(child, 0)

    def test_timer_notifier_is_detached_and_not_a_child_of_the_group_we_kill(self):
        import inspect
        src = inspect.getsource(wt._spawn_notifier)
        self.assertIn("start_new_session=True", src)

    def test_fast_path_is_quick_to_start(self):
        code = ("import sys, time, io, contextlib; t=time.perf_counter(); sys.path.insert(0, %r); import modex_ai as ai\n"
                "from unittest import mock\n"
                "with contextlib.redirect_stdout(io.StringIO()), mock.patch.object(ai, 'run_cmd', return_value=(True, '')):\n"
                "    ai.main(['lautstärke', '40'])\n"
                "print((time.perf_counter() - t) * 1000)\n" % str(AI_DIR))
        env = {**os.environ, "GEMINI_API_KEY": ""}
        best = min(float(subprocess.run([PY, "-B", "-c", code], capture_output=True, text=True, env=env, timeout=30).stdout.strip() or 9999) for _ in range(3))
        self.assertLess(best, 150, f"import + local fast path took {best:.0f} ms")


if __name__ == "__main__":
    unittest.main()
