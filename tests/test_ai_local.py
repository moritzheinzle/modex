"""The local model: loopback only, routing, escalation, the tool subset, shared history. Fake server and fake clients only."""

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import contextlib
import io
import json
import os
import sys
import threading
import time
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "ai"))
import local_ai  # noqa: E402
import modex_ai as ai  # noqa: E402

ON = {"MODEX_AI_LOCAL": "1"}
KEY = "fake-key-for-local-tests"


def say(*pieces, calls=None, reason="stop"):
    chunks = [{"message": {"content": p}, "done": False} for p in pieces]
    if calls:
        chunks.append({"message": {"content": "", "tool_calls": [{"function": {"name": n, "arguments": a}} for n, a in calls]},
                       "done": False})
    return chunks + [{"message": {"content": ""}, "done": True, "done_reason": reason}]


class FakeModel:
    """Stands in for local_ai.chat: one list of chunks (or an exception) per request."""

    def __init__(self, *turns):
        self.turns, self.requests = list(turns), []

    def __call__(self, s, messages, tools, first, total):
        self.requests.append({"messages": json.loads(json.dumps(messages)), "tools": tools, "first": first})
        turn = self.turns.pop(0)
        for c in turn:
            if isinstance(c, BaseException):
                raise c
            yield c


class Cloud:
    def __init__(self, text="from the cloud"):
        self.calls, self.interactions, self.text = [], self, text

    def create(self, **kw):
        self.calls.append(kw)
        return SimpleNamespace(id=f"i{len(self.calls)}", steps=[], output_text=self.text)


class Base(unittest.TestCase):
    def setUp(self):
        for f in _isolate.ROOT.joinpath("state").glob("ai-*"):
            if f.is_file():
                f.unlink()
        self.cloud = Cloud()

    def turn(self, prompt, model, key="", loaded=True):
        buf = io.StringIO()
        env = {**ON, "GEMINI_API_KEY": key}
        with mock.patch.dict(os.environ, env), mock.patch.object(local_ai, "chat", model), \
                mock.patch.object(local_ai, "is_loaded", return_value=loaded), \
                mock.patch.object(local_ai, "is_installed", return_value=True), \
                mock.patch.object(ai, "spawn_detached", return_value=(True, "")) as self.spawned, \
                mock.patch.object(ai, "run_cmd", return_value=(True, "")) as self.ran, \
                mock.patch.object(ai, "get_context", return_value={}), \
                mock.patch.object(ai.desktop_ctrl, "get_extended_context", return_value={}), \
                contextlib.redirect_stdout(buf):
            self.assertEqual(ai.main([prompt], client_factory=lambda k: self.cloud), 0)
        return [json.loads(x) for x in buf.getvalue().splitlines()]


def of(events, kind):
    return [e for e in events if e["type"] == kind]


class Settings(unittest.TestCase):
    def check(self, local):
        with mock.patch.dict(os.environ, ON):
            return local_ai.settings({"ai": {"local": local}})

    def test_defaults_and_loopback(self):
        self.assertEqual(self.check({}), local_ai.Settings("127.0.0.1", 11435, "gemma4:e4b"))
        self.assertEqual(self.check({"url": "http://localhost:1"}).host, "127.0.0.1")
        self.assertEqual(self.check({"url": "http://[::1]:5"}).host, "::1")

    def test_refused(self):
        for url in ("http://192.168.1.2:11434", "http://example.com", "https://127.0.0.1", "http://127.0.0.1.evil.com",
                    "http://0.0.0.0:1", "http://u:p@127.0.0.1:1", "http://127.0.0.1:1/x", "file:///etc", 5, "http://127.0.0.1:99999"):
            self.assertIsNone(self.check({"url": url}), url)
        for bad in ({"enabled": False}, {"enabled": "yes"}, {"model": "x y"}, {"model": "gpt-oss:120b-cloud"}, {"model": "glm:cloud"}):
            self.assertIsNone(self.check(bad), bad)
        with mock.patch.dict(os.environ, {"MODEX_AI_LOCAL": "0"}):
            self.assertIsNone(local_ai.settings({}))


class Turns(Base):
    def test_short_answer_is_local_and_uses_no_quota(self):
        ev = self.turn("what is a haiku", FakeModel(say("A short ", "poem.")), key=KEY)
        self.assertEqual(ev[0], {"type": "route", "model": "gemma4:e4b", "tier": "Local", "lang": "en"})
        self.assertEqual(of(ev, "response")[0]["text"], "A short poem.")
        self.assertEqual((of(ev, "quota"), self.cloud.calls), ([], []))

    def test_long_answer_streams_after_commit(self):
        ev = self.turn("tell me about rain", FakeModel(say("x" * 40, "y" * 40, "z", calls=[("ask_cloud", {"speed": "deep"})])))
        self.assertEqual("".join(e["text"] for e in of(ev, "delta")), "x" * 40 + "y" * 40 + "z")
        self.assertEqual(len(of(ev, "route")), 1)

    def test_escalation_shows_nothing_of_the_draft(self):
        model = FakeModel(say("Let me ", calls=[("ask_cloud", {"speed": "deep"})]))
        ev = self.turn("what happened today", model, key=KEY)
        self.assertEqual([e["tier"] for e in of(ev, "route")], ["Balanced"])
        self.assertNotIn("Let me", json.dumps(ev))
        self.assertEqual(self.cloud.calls[0]["model"], ai.MODEL_BALANCED)

    def test_escalation_without_key(self):
        ev = self.turn("what happened today", FakeModel(say(calls=[("ask_cloud", {"speed": "fast"})])))
        self.assertIn("online AI", of(ev, "response")[0]["text"])

    def test_disallowed_tool_or_text_call_runs_nothing(self):
        for chunks in (say(calls=[("run_shell_command", {"command": "ls", "reason": "x"})]),
                       say(calls=[("set_volume", {"percent": 5}), ("clipboard_read", {})]),
                       say(calls=[("set_volume", {"percent": 5}), ("ask_cloud", {"speed": "fast"})]),
                       say("focus_workspace(idx=3)"), say(""), say("cut off", reason="length"), [local_ai.LocalError("x")]):
            ev = self.turn("please do the thing", FakeModel(chunks))
            self.assertEqual(of(ev, "tool"), [])
            self.assertFalse(self.ran.called)
            self.assertNotIn("Local", [e["tier"] for e in of(ev, "route")])

    def test_tool_runs_validated_and_followup_calls_are_ignored(self):
        model = FakeModel(say(calls=[("set_volume", {"percent": 30})]), say("Done, 30%.", calls=[("toggle_mute", {})]))
        ev = self.turn("make it quieter, thirty", model, key=KEY)
        self.assertEqual(self.ran.call_count, 1)
        self.assertEqual(of(ev, "response")[0]["text"], "Done, 30%.")
        self.assertEqual(self.cloud.calls, [])
        names = {t["function"]["name"] for t in model.requests[0]["tools"]}
        self.assertEqual(names, local_ai.LOCAL_TOOLS | {"ask_cloud"})
        model = FakeModel(say(calls=[("set_volume", {"percent": 900})]), [local_ai.LocalError("gone")])
        ev = self.turn("louder please, a lot", model, key=KEY)
        self.assertIn("percent", of(ev, "response")[0]["text"])
        self.assertFalse(self.ran.called)
        self.assertEqual(self.cloud.calls, [])  # no way back to the cloud once a tool was tried

    def test_prefixes_and_long_requests(self):
        for p in ("/fast hello there", "/deep hello there", "analyze this problem", "x" * 401):
            model = FakeModel()
            self.turn(p, model, key=KEY)
            self.assertEqual(model.requests, [], p)
        model = FakeModel(say("ok"))
        ev = self.turn("/local analyze this", model, key=KEY)
        self.assertEqual(model.requests[0]["messages"][-1]["content"], "analyze this")
        self.assertNotIn("ask_cloud", [t["function"]["name"] for t in model.requests[0]["tools"]])
        self.assertEqual(of(ev, "route")[0]["tier"], "Local")
        ev = self.turn("/local hi again", FakeModel([local_ai.LocalError("x")]), key=KEY)
        self.assertTrue(of(ev, "error"))

    def test_cold_model_goes_to_cloud_and_warms(self):
        model = FakeModel()
        self.turn("hello my friend", model, key=KEY, loaded=False)
        self.assertEqual((model.requests, len(self.cloud.calls)), ([], 1))
        self.assertEqual(self.spawned.call_args[0][0][-1], "--warm")
        model = FakeModel(say("hi"))
        self.turn("hello my friend", model, loaded=False)  # no key: wait for the load instead
        self.assertEqual(model.requests[0]["first"], local_ai.PATIENT_TIMEOUT)

    def test_history_crosses_both_ways(self):
        self.turn("capital of Italy?", FakeModel(say("Rome.")), key=KEY)
        self.turn("and what happened there today", FakeModel(say(calls=[("ask_cloud", {"speed": "fast"})])), key=KEY)
        sent = self.cloud.calls[0]["input"]
        self.assertIn("Rome.", sent)
        self.assertTrue(sent.endswith("and what happened there today"))
        model = FakeModel(say("Sure."))
        self.turn("thanks, shorter", model, key=KEY)
        self.assertEqual([m["content"] for m in model.requests[0]["messages"][1:]],
                         ["capital of Italy?", "Rome.", "and what happened there today", "from the cloud", "thanks, shorter"])
        self.turn("/fast more", FakeModel(), key=KEY)
        sent = self.cloud.calls[1]["input"]  # only what the cloud has not seen yet
        self.assertIn("Sure.", sent)
        self.assertNotIn("Rome.", sent)
        model = FakeModel(say("Hi."))
        self.turn("/new hello you", model, key=KEY)
        self.assertEqual(len(model.requests[0]["messages"]), 2)

    def test_history_expires_and_is_clipped(self):
        for i in range(9):
            ai.remember_turn(f"q{i}" + "x" * 900, "a" * 900, cloud=False)
        turns = ai.load_history()
        self.assertEqual((len(turns), len(turns[0]["q"]), len(turns[0]["a"])), (6, 300, 600))
        with mock.patch.object(ai.time, "time", return_value=time.time() + 301):
            self.assertEqual(ai.load_history(), [])


class Server(unittest.TestCase):
    """The HTTP layer against a throwaway server on a random loopback port."""

    def serve(self, lines, delay=0.0):
        seen = []

        class H(BaseHTTPRequestHandler):
            def do_POST(self):
                seen.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
                self.send_response(200)
                self.end_headers()
                with contextlib.suppress(OSError):
                    for line in lines:
                        time.sleep(delay)
                        self.wfile.write((json.dumps(line) + "\n").encode())
                        self.wfile.flush()

            def log_message(self, *a):
                pass

        srv = ThreadingHTTPServer(("127.0.0.1", 0), H)
        srv.daemon_threads = True
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        self.addCleanup(srv.server_close)
        self.addCleanup(srv.shutdown)
        return local_ai.Settings("127.0.0.1", srv.server_address[1], "m"), seen

    def test_stream_and_request_options(self):
        s, seen = self.serve(say("hi"))
        self.assertEqual(len(list(local_ai.chat(s, [], [], 2, 2))), 2)
        self.assertEqual((seen[0]["think"], seen[0]["keep_alive"], seen[0]["stream"]), (False, "15m", True))
        self.assertTrue(local_ai.warm(s, 2))
        self.assertEqual(seen[1]["messages"], [])

    def test_deadlines_and_missing_server(self):
        for lines, delay in ((say("late"), 1.0), ([{"message": {"content": ""}}] * 100, 0.05)):
            s, _ = self.serve(lines, delay)
            t = time.monotonic()
            with self.assertRaises(local_ai.LocalError):
                list(local_ai.chat(s, [], [], 0.3, 5))
            self.assertLess(time.monotonic() - t, 1.5)
        with self.assertRaises(local_ai.LocalError):
            local_ai.is_loaded(local_ai.Settings("127.0.0.1", 1, "m"))


if __name__ == "__main__":
    unittest.main()
