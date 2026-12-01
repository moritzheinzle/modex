"""Turn flow: confirm pause and --continue, dangling calls, stale ids, streaming, quota. No network, fake clients."""

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import contextlib
import io
import json
import os
import stat
import sys
import tempfile
import time
import unittest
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
    """Non-streaming SDK stand-in: no `stream` parameter, like an old SDK."""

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


class StreamClient:
    """Streaming SDK stand-in: `stream=True` returns a list of SSE-like events."""

    def __init__(self, replies):
        self.replies = list(replies)
        self.calls = []
        self.interactions = self

    def create(self, stream=False, **kw):
        self.calls.append({"stream": stream, **kw})
        r = self.replies.pop(0) if len(self.replies) > 1 else self.replies[0]
        if isinstance(r, BaseException):
            raise r
        return r


def ev_start(index, **step):
    return SimpleNamespace(event_type="step.start", index=index, step=SimpleNamespace(**step))


def ev_text(index, text):
    return SimpleNamespace(event_type="step.delta", index=index, delta=SimpleNamespace(type="text", text=text))


def ev_args(index, chunk):
    return SimpleNamespace(event_type="step.delta", index=index, delta=SimpleNamespace(type="arguments_delta", arguments=chunk))


def ev_iid(kind, iid):
    return SimpleNamespace(event_type=kind, interaction=SimpleNamespace(id=iid))


def events(fn, *a, **kw):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        fn(*a, **kw)
    return [json.loads(l) for l in buf.getvalue().splitlines()]


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        (root / "state").mkdir()
        (root / "cfg").mkdir()
        env = {"MODEX_STATE_DIR": str(root / "state"), "MODEX_CONFIG_DIR": str(root / "cfg"), "HOME": str(root),
               "GEMINI_API_KEY": "", "MODEX_AI_STREAM": "1"}
        p = mock.patch.dict(os.environ, env)
        p.start()
        self.addCleanup(p.stop)
        self.state = root / "state"
        self.quota = ai.Quota(self.state / "ai-quota.json", 10, 200)
        p = mock.patch.object(ai, "run_cmd", return_value=(True, ""))
        self.run_cmd = p.start()
        self.addCleanup(p.stop)
        for name, rv in (("load_api_key", "fake-test-key"), ("get_context", {}),):
            p = mock.patch.object(ai, name, return_value=rv)
            p.start()
            self.addCleanup(p.stop)
        p = mock.patch.object(ai.desktop_ctrl, "get_extended_context", return_value={})
        p.start()
        self.addCleanup(p.stop)
        ai.set_runtime("en", {})

    def main(self, argv, client, stdin=None):
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            code = ai.main(argv, client_factory=lambda k: client, quota=self.quota, stdin=stdin)
        return code, [json.loads(l) for l in buf.getvalue().splitlines()]

    def session(self):
        return ai.state_io.read_json(self.state / "ai-session.json", None)


class ConfirmAndContinue(Base):
    CMD = {"command": "sudo pacman -Syu", "reason": "update"}

    def pause(self, extra_calls=()):
        client = FakeClient([reply([*extra_calls, call("run_shell_command", self.CMD, "cmd")], rid="i1"),
                             reply(text="Updated.", rid="i2")])
        code, ev = self.main(["update", "my", "system"], client)
        confirm = next(e for e in ev if e["type"] == "confirm")
        return client, ev, confirm

    def test_confirm_has_id_persists_private_record_and_session_is_not_saved(self):
        client, ev, confirm = self.pause()
        self.assertRegex(confirm["id"], r"^[0-9a-f]{16}$")
        self.assertEqual((confirm["command"], confirm["reason"]), ("sudo pacman -Syu", "update"))
        self.assertEqual(len(client.calls), 1)
        f = self.state / "ai-pending" / f"{confirm['id']}.json"
        self.assertEqual(stat.S_IMODE(f.stat().st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(f.parent.stat().st_mode), 0o700)
        rec = json.loads(f.read_text())
        for k in ("id", "interaction_id", "model", "calls", "results", "command"):
            self.assertIn(k, rec)
        self.assertEqual(rec["interaction_id"], "i1")
        self.assertIsNone(self.session())  # the dangling interaction id must never be saved

    def test_continue_sends_result_finishes_turn_and_saves_clean_id(self):
        client, _, confirm = self.pause()
        out = {"exit_code": 0, "stdout": "done", "stderr": ""}
        with mock.patch.object(ai.subprocess, "run", side_effect=AssertionError("must not execute")), \
                mock.patch.object(ai.subprocess, "Popen", side_effect=AssertionError("must not execute")):
            code, ev = self.main(["--continue", confirm["id"]], client, io.StringIO(json.dumps(out)))
        self.assertEqual(code, 0)
        self.assertIn({"type": "response", "text": "Updated."}, ev)
        sent = client.calls[1]
        self.assertEqual(sent["previous_interaction_id"], "i1")
        self.assertEqual(sent["input"][0]["call_id"], "cmd")
        body = json.loads(sent["input"][0]["result"][0]["text"])
        self.assertEqual((body["ok"], body["exit_code"], body["stdout"]), (True, 0, "done"))
        self.assertIn("untrusted", body["note"])
        self.assertEqual(self.session()["interaction_id"], "i2")
        self.assertFalse(list((self.state / "ai-pending").glob("*.json")))  # consumed

    def test_single_use(self):
        client, _, confirm = self.pause()
        out = io.StringIO(json.dumps({"exit_code": 0}))
        self.main(["--continue", confirm["id"]], client, out)
        code, ev = self.main(["--continue", confirm["id"]], client, io.StringIO(json.dumps({"exit_code": 0})))
        self.assertEqual(code, 2)
        self.assertEqual(ev[0]["type"], "error")
        self.assertEqual(len(client.calls), 2)

    def test_ttl_expiry(self):
        client, _, confirm = self.pause()
        f = self.state / "ai-pending" / f"{confirm['id']}.json"
        rec = json.loads(f.read_text())
        rec["created"] = time.time() - ai.CONFIRM_TTL_SEC - 5
        f.write_text(json.dumps(rec))
        code, ev = self.main(["--continue", confirm["id"]], client, io.StringIO('{"exit_code":0}'))
        self.assertEqual((code, ev[0]["type"]), (2, "error"))
        self.assertEqual(len(client.calls), 1)

    def test_declined_tells_the_model(self):
        client, _, confirm = self.pause()
        self.main(["--continue", confirm["id"]], client, io.StringIO('{"declined": true}'))
        body = json.loads(client.calls[1]["input"][0]["result"][0]["text"])
        self.assertTrue(body["declined"])
        self.assertFalse(body["ok"])

    def test_several_calls_in_one_step_all_get_results(self):
        client, ev, confirm = self.pause([call("toggle_mute", {}, "a")])
        rec = json.loads((self.state / "ai-pending" / f"{confirm['id']}.json").read_text())
        self.assertEqual([c["id"] for c in rec["calls"]], ["a", "cmd"])
        self.assertIn("a", rec["results"])  # already computed result is stored
        self.main(["--continue", confirm["id"]], client, io.StringIO('{"exit_code":0,"stdout":"x"}'))
        self.assertEqual([r["call_id"] for r in client.calls[1]["input"]], ["a", "cmd"])
        self.assertEqual(self.run_cmd.call_count, 1)  # the mute ran once, not again on continue

    def test_second_confirm_in_one_step_gets_an_error_result(self):
        two = [call("run_shell_command", self.CMD, "c1"), call("run_shell_command", {"command": "rm -rf /tmp/x", "reason": "r"}, "c2")]
        client = FakeClient([reply(two, rid="i1"), reply(text="ok", rid="i2")])
        code, ev = self.main(["x"], client)
        self.assertEqual(sum(e["type"] == "confirm" for e in ev), 1)
        confirm = next(e for e in ev if e["type"] == "confirm")
        self.main(["--continue", confirm["id"]], client, io.StringIO('{"exit_code":0}'))
        self.assertEqual([r["call_id"] for r in client.calls[1]["input"]], ["c1", "c2"])
        self.assertIn("waiting", client.calls[1]["input"][1]["result"][0]["text"])

    def test_outcome_is_capped_redacted_and_validated(self):
        client, _, confirm = self.pause()
        big = {"exit_code": 1, "stdout": ("x" * 9000) + SECRET, "stderr": f"key={SECRET}"}
        self.main(["--continue", confirm["id"]], client, io.StringIO(json.dumps(big)))
        body = json.loads(client.calls[1]["input"][0]["result"][0]["text"])
        self.assertLessEqual(len(body["stdout"]), 3000)
        self.assertNotIn(SECRET, json.dumps(client.calls[1]))
        self.assertFalse(body["ok"])

    def test_bad_stdin_does_not_consume_the_confirmation(self):
        client, _, confirm = self.pause()
        for bad in ("not json", "x" * (ai.MAX_CONTINUE_BYTES + 10), ""):
            code, ev = self.main(["--continue", confirm["id"]], client, io.StringIO(bad))
            self.assertEqual((code, ev[0]["type"]), (2, "error"))
        code, ev = self.main(["--continue", confirm["id"]], client, io.StringIO('{"exit_code":0}'))
        self.assertEqual(code, 0)

    def test_bad_ids_cannot_escape_the_directory(self):
        client, _, confirm = self.pause()
        for bad in ("../ai-quota", "../../etc/passwd", "", "ABCDEF0123456789", confirm["id"][:-1]):
            code, ev = self.main(["--continue", bad], client, io.StringIO('{"exit_code":0}'))
            self.assertEqual(code, 2, bad)
        self.assertEqual(len(client.calls), 1)

    def test_corrupt_pending_file_is_ignored(self):
        d = self.state / "ai-pending"
        d.mkdir()
        (d / ("a" * 16 + ".json")).write_text("{not json")
        code, ev = self.main(["--continue", "a" * 16], FakeClient([reply(text="x")]), io.StringIO('{"exit_code":0}'))
        self.assertEqual((code, ev[0]["type"]), (2, "error"))

    def test_continue_is_counted_and_quota_stop_keeps_the_confirmation(self):
        client, _, confirm = self.pause()
        before = self.quota.status()["dayLeft"]
        self.main(["--continue", confirm["id"]], client, io.StringIO('{"exit_code":0}'))
        self.assertEqual(self.quota.status()["dayLeft"], before - 1)
        # new pause, then a quota that is exhausted: nothing sent, confirmation survives for a later retry
        client2, _, confirm2 = self.pause()
        tight = ai.Quota(self.state / "tight.json", 1, 200)
        tight.reserve()
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            ai.main(["--continue", confirm2["id"]], client_factory=lambda k: client2, quota=tight, stdin=io.StringIO('{"exit_code":0}'))
        self.assertEqual(len(client2.calls), 1)
        self.assertTrue((self.state / "ai-pending" / f"{confirm2['id']}.json").exists())
        code, ev = self.main(["--continue", confirm2["id"]], client2, io.StringIO('{"exit_code":0}'))
        self.assertEqual(len(client2.calls), 2)

    def test_continue_may_pause_again_with_a_new_id(self):
        client = FakeClient([reply([call("run_shell_command", self.CMD, "c1")], rid="i1"),
                             reply([call("run_shell_command", {"command": "sudo reboot", "reason": "r"}, "c2")], rid="i2"),
                             reply(text="fin", rid="i3")])
        _, ev = self.main(["go"], client)
        first = next(e for e in ev if e["type"] == "confirm")
        _, ev2 = self.main(["--continue", first["id"]], client, io.StringIO('{"exit_code":0}'))
        second = next(e for e in ev2 if e["type"] == "confirm")
        self.assertNotEqual(first["id"], second["id"])
        self.assertIsNone(self.session())

    def test_continue_with_vanished_interaction_reports_clearly(self):
        client, _, confirm = self.pause()
        client.replies = [RuntimeError("404 NOT_FOUND: interaction i1 not found")]
        code, ev = self.main(["--continue", confirm["id"]], client, io.StringIO('{"exit_code":0}'))
        self.assertTrue(any(e["type"] == "error" and "expired" in e["text"] for e in ev))


class DanglingCalls(Base):
    def test_max_hops_error_and_quota_stop_never_save_a_session(self):
        client = FakeClient([reply([call("toggle_mute", {})], rid="loop")])
        roomy = ai.Quota(self.state / "roomy.json", 50, 200)
        with contextlib.redirect_stdout(io.StringIO()):
            ai.main(["mute it again and again"], client_factory=lambda k: client, quota=roomy)
        self.assertIsNone(self.session())
        self.assertEqual(len(client.calls), ai.MAX_HOPS + 1)
        client = FakeClient([reply([call("toggle_mute", {})], rid="x"), RuntimeError("boom")])
        self.main(["do it"], client)
        self.assertIsNone(self.session())
        tight = ai.Quota(self.state / "t.json", 1, 200)
        client = FakeClient([reply([call("toggle_mute", {})], rid="y")])
        with contextlib.redirect_stdout(io.StringIO()):
            ai.main(["quota test"], client_factory=lambda k: client, quota=tight)
        self.assertIsNone(self.session())

    def test_clean_answer_is_saved_and_reused_and_a_failed_turn_keeps_it(self):
        client = FakeClient([reply(text="hello", rid="good")])
        self.main(["hi there"], client)
        self.assertEqual(self.session()["interaction_id"], "good")
        client2 = FakeClient([reply([call("toggle_mute", {})], rid="bad")] * 1 + [RuntimeError("boom")])
        self.main(["next thing"], client2)
        self.assertEqual(client2.calls[0]["previous_interaction_id"], "good")
        self.assertEqual(self.session()["interaction_id"], "good")

    def test_run_turn_returns_none_for_unclean_endings(self):
        with contextlib.redirect_stdout(io.StringIO()):
            r = ai.run_turn(FakeClient([reply([call("toggle_mute", {})], rid="loop")]), ai.Quota(self.state / "r.json", 50, 200), ai.MODEL_FAST, "x", {})
            ok = ai.run_turn(FakeClient([reply(text="fine", rid="z")]), self.quota, ai.MODEL_FAST, "x", {})
        self.assertIsNone(r)
        self.assertEqual(ok, "z")


class StaleInteraction(Base):
    def seed_session(self):
        ai.save_session("old", ai.MODEL_FAST)

    def test_retry_once_without_previous_id_and_count_both_calls(self):
        self.seed_session()
        client = FakeClient([RuntimeError("404 NOT_FOUND previous_interaction_id old not found"), reply(text="fresh", rid="n1")])
        before = self.quota.status()["dayLeft"]
        code, ev = self.main(["hello again"], client)
        self.assertEqual(len(client.calls), 2)
        self.assertEqual(client.calls[0]["previous_interaction_id"], "old")
        self.assertNotIn("previous_interaction_id", client.calls[1])
        self.assertEqual(self.quota.status()["dayLeft"], before - 2)
        self.assertIn({"type": "response", "text": "fresh"}, ev)
        self.assertEqual(self.session()["interaction_id"], "n1")

    def test_retry_only_once_and_then_a_clear_error(self):
        self.seed_session()
        client = FakeClient([RuntimeError("previous_interaction_id invalid"), RuntimeError("503 unavailable")])
        code, ev = self.main(["hello"], client)
        self.assertEqual(len(client.calls), 2)
        self.assertTrue(any(e["type"] == "error" and "503" in e["text"] for e in ev))

    def test_other_errors_are_not_retried(self):
        self.seed_session()
        client = FakeClient([RuntimeError("500 internal error")])
        self.main(["hello"], client)
        self.assertEqual(len(client.calls), 1)
        client = FakeClient([RuntimeError("429 RESOURCE_EXHAUSTED previous_interaction_id")])
        self.main(["hello"], client)
        self.assertEqual(len(client.calls), 1)


class Streaming(Base):
    def test_deltas_then_full_response_and_one_quota_charge(self):
        stream = [ev_iid("interaction.created", "s1"), ev_start(0, type="model_output"), ev_text(0, "Hel"), ev_text(0, "lo "),
                  ev_text(0, "world"), ev_iid("interaction.completed", "s1")]
        client = StreamClient([stream])
        before = self.quota.status()["dayLeft"]
        code, ev = self.main(["say hello"], client)
        self.assertTrue(client.calls[0]["stream"])
        self.assertEqual([e["text"] for e in ev if e["type"] == "delta"], ["Hel", "lo ", "world"])
        self.assertIn({"type": "response", "text": "Hello world"}, ev)
        self.assertEqual(self.quota.status()["dayLeft"], before - 1)
        self.assertEqual(self.session()["interaction_id"], "s1")

    def test_tool_calls_assembled_from_the_stream_and_followup_counted(self):
        first = [ev_iid("interaction.created", "s1"),
                 ev_start(0, type="function_call", id="k1", name="set_volume", arguments={}),
                 ev_args(0, '{"perc'), ev_args(0, 'ent": 35}'),
                 ev_start(1, type="function_call", id="k2", name="toggle_mute", arguments={}),
                 ev_iid("interaction.completed", "s1")]
        second = [ev_iid("interaction.created", "s2"), ev_start(0, type="model_output"), ev_text(0, "Done."), ev_iid("interaction.completed", "s2")]
        client = StreamClient([first, second])
        before = self.quota.status()["dayLeft"]
        code, ev = self.main(["volume 35 and mute please"], client)
        self.assertEqual([r["call_id"] for r in client.calls[1]["input"]], ["k1", "k2"])
        argvs = [c.args[0] for c in self.run_cmd.call_args_list]
        self.assertIn(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", "0.35"], argvs)
        self.assertEqual(self.quota.status()["dayLeft"], before - 2)
        self.assertIn({"type": "response", "text": "Done."}, ev)

    def test_falls_back_to_plain_calls_when_the_sdk_cannot_stream(self):
        client = FakeClient([reply(text="plain", rid="p1")])
        self.assertFalse(ai.supports_stream(client))
        code, ev = self.main(["hello"], client)
        self.assertFalse([e for e in ev if e["type"] == "delta"])
        self.assertNotIn("stream", client.calls[0])
        self.assertIn({"type": "response", "text": "plain"}, ev)

    def test_env_switch_disables_streaming(self):
        with mock.patch.dict(os.environ, {"MODEX_AI_STREAM": "0"}):
            self.assertFalse(ai.supports_stream(StreamClient([[]])))

    def test_real_sdk_signature_is_recognised_without_any_call(self):
        try:
            from google import genai
        except ImportError:
            self.skipTest("google-genai not installed")
        client = genai.Client(api_key="x" * 20, http_options={"retry_options": {"attempts": 1}})
        self.assertTrue(ai.supports_stream(client))

    def test_stream_error_event_is_one_friendly_error_and_no_session(self):
        stream = [ev_iid("interaction.created", "s1"), ev_start(0, type="model_output"), ev_text(0, "par"),
                  SimpleNamespace(event_type="error", error=SimpleNamespace(message=f"overloaded {SECRET}"))]
        code, ev = self.main(["hello"], StreamClient([stream]))
        errs = [e for e in ev if e["type"] == "error"]
        self.assertEqual(len(errs), 1)
        self.assertNotIn(SECRET, json.dumps(ev))
        self.assertIsNone(self.session())
        self.assertFalse([e for e in ev if e["type"] == "response"])

    def test_stream_is_counted_even_when_it_fails(self):
        before = self.quota.status()["dayLeft"]
        self.main(["hello"], StreamClient([RuntimeError("503 down")]))
        self.assertEqual(self.quota.status()["dayLeft"], before - 1)

    def test_quota_refuses_before_streaming_starts(self):
        tight = ai.Quota(self.state / "t.json", 1, 200)
        tight.reserve()
        client = StreamClient([[ev_iid("interaction.created", "s")]])
        with contextlib.redirect_stdout(io.StringIO()):
            ai.run_turn(client, tight, ai.MODEL_FAST, "x", {})
        self.assertEqual(client.calls, [])

    def test_confirm_inside_a_stream_pauses_and_continue_streams_too(self):
        first = [ev_iid("interaction.created", "s1"),
                 ev_start(0, type="function_call", id="k1", name="run_shell_command", arguments={"command": "sudo systemctl restart x", "reason": "r"})]
        second = [ev_iid("interaction.created", "s2"), ev_start(0, type="model_output"), ev_text(0, "Restarted."), ev_iid("interaction.completed", "s2")]
        client = StreamClient([first, second])
        code, ev = self.main(["restart x"], client)
        confirm = next(e for e in ev if e["type"] == "confirm")
        code, ev2 = self.main(["--continue", confirm["id"]], client, io.StringIO('{"exit_code":0,"stdout":""}'))
        self.assertTrue(client.calls[1]["stream"])
        self.assertIn({"type": "delta", "text": "Restarted."}, ev2)
        self.assertIn({"type": "response", "text": "Restarted."}, ev2)

    def test_automatic_continuation_is_switched_off_when_the_sdk_has_it(self):
        class Sdk:
            def __init__(self):
                self.interactions = self
                self.kw = None

            def create(self, *, stream=False, automatic_continuation=None, **body):
                self.kw = {"automatic_continuation": automatic_continuation}
                return reply(text="x")

        c = Sdk()
        with contextlib.redirect_stdout(io.StringIO()):
            ai.call_model(c, self.quota, ai.MODEL_FAST, input="a")
        self.assertIs(c.kw["automatic_continuation"], False)

    def test_models_stay_on_the_allowlist_in_streaming_mode(self):
        client = StreamClient([[]])
        with self.assertRaises(ai.ModelNotAllowed):
            ai.call_model(client, self.quota, "gemini-2.0-flash", on_delta=lambda t: None, input="x")
        self.assertEqual(client.calls, [])


if __name__ == "__main__":
    unittest.main()
