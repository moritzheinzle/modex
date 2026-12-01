"""Web grounding, read_page, sources and unattended routines."""

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import contextlib
import io
import json
import os
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "ai"))
import cron_jobs  # noqa: E402
import modex_ai as ai  # noqa: E402
import netsafe  # noqa: E402


def events(fn, *a, **kw):
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        res = fn(*a, **kw)
    return res, [json.loads(x) for x in buf.getvalue().splitlines()]


def call(name, args, cid="c1"):
    return SimpleNamespace(type="function_call", id=cid, name=name, arguments=args)


class Client:
    def __init__(self, *turns):
        self.turns, self.calls, self.interactions = list(turns), [], self

    def create(self, **kw):
        self.calls.append(kw)
        turn = self.turns.pop(0)
        if isinstance(turn, BaseException):
            raise turn
        return SimpleNamespace(id=f"i{len(self.calls)}", steps=turn.get("steps", []), output_text=turn.get("text", ""))


CITED = {"type": "model_output", "content": [{"type": "text", "text": "x", "annotations": [
    {"type": "url_citation", "title": "kernel.org", "url": "https://example.org/r/1"},
    {"type": "url_citation", "title": "bad", "url": "http://example.org/"},
    {"type": "url_citation", "title": "bad", "url": "https://user@example.org/"}]}]}
SEARCHED = {"steps": [{"type": "google_search_call"}, {"type": "google_search_result"}, CITED], "text": "Done."}


class Base(unittest.TestCase):
    def setUp(self):
        for f in (_isolate.ROOT / "state").glob("ai-*"):
            if f.is_file():
                f.unlink()
        p = mock.patch.object(ai, "run_cmd", return_value=(True, ""))
        self.ran = p.start()
        self.addCleanup(p.stop)
        ai._RUN.clear()
        ai.set_runtime("en", {})
        self.quota = ai.Quota(_isolate.ROOT / "state" / "ai-quota.json", 10, 200)

    def turn(self, client, prompt="what is new", **kw):
        return events(ai.run_turn, client, self.quota, ai.MODEL_FAST, prompt, {}, **kw)[1]


class Grounding(Base):
    def test_search_is_grounded_and_sources_are_listed_before_the_answer(self):
        c = Client(SEARCHED)
        ev = self.turn(c)
        tools = c.calls[0]["tools"]
        self.assertIn({"type": "google_search"}, tools)
        self.assertNotIn("web_search", {t.get("name") for t in tools})
        widget = next(e for e in ev if e.get("kind") == "sources")
        self.assertEqual(widget["data"]["items"], [{"title": "kernel.org", "url": "https://example.org/r/1"}])
        self.assertLess(ev.index(widget), next(i for i, e in enumerate(ev) if e["type"] == "response"))

    def test_setting_keeps_duckduckgo_and_a_refusal_falls_back(self):
        ai.set_runtime("en", {"ai": {"webSearch": "duckduckgo"}})
        c = Client({"text": "ok"})
        self.turn(c)
        self.assertIn("web_search", {t.get("name") for t in c.calls[0]["tools"]})
        ai.set_runtime("en", {})
        c = Client(RuntimeError("400 google_search tool is not supported"), {"text": "ok"})
        ev = self.turn(c)
        self.assertIn("web_search", {t.get("name") for t in c.calls[1]["tools"]})
        self.assertEqual(ev[-2]["type"] if ev[-1]["type"] == "quota" else ev[-1]["type"], "response")

    def test_stream_notices_search_and_citations(self):
        stream = [{"event_type": "step.start", "index": 0, "step": {"type": "google_search_call"}},
                  {"event_type": "step.delta", "index": 1, "delta": {"type": "text", "text": "hi"}},
                  {"event_type": "step.delta", "index": 1, "delta": {"type": "text_annotation_delta",
                                                                     "annotations": CITED["content"][0]["annotations"]}}]
        got = ai.consume_stream(stream, lambda t: None)
        self.assertTrue(ai.web_evidence(got))
        self.assertEqual(len(ai._RUN["sources"]), 1)


class ReadPage(Base):
    def test_only_public_https(self):
        for url in ("http://example.com", "https://127.0.0.1/x", "https://localhost/", "https://[::1]/", "https://10.0.0.1/",
                    "https://169.254.169.254/", "https://a:b@1.1.1.1/", "https://1.1.1.1:8443/", "file:///etc/passwd",
                    "https://router.local/", "https://1.1.1.1\\@127.0.0.1/"):
            (res, _), _ = events(ai.execute_tool, "read_page", {"url": url})
            self.assertFalse(res["ok"], url)
        with self.assertRaises(OSError):
            netsafe._check_peer("127.0.0.1")

    def test_text_is_extracted_and_clipped(self):
        page = b"<html><title>T</title><script>alert(1)</script><p>Hello</p>" + b"<p>x</p>" * 9000
        with mock.patch.object(netsafe, "is_public_https", return_value=True), \
                mock.patch.object(netsafe, "fetch_page", return_value=("https://example.org/a", "text/html", page)):
            (res, _), _ = events(ai.execute_tool, "read_page", {"url": "https://example.org/a"})
        self.assertEqual(res["title"], "T")
        self.assertNotIn("alert", res["text"])
        self.assertLessEqual(len(res["text"]), ai.MAX_PAGE_CHARS)
        self.assertEqual(ai._RUN["sources"][0]["url"], "https://example.org/a")


class Routines(Base):
    def add(self, prompt="Summarise my to-dos"):
        (res, _), _ = events(ai.execute_tool, "routine", {"action": "add", "name": "Brief 100% $x", "schedule": "daily", "prompt": prompt})
        self.assertTrue(res["ok"], res)
        self.assertFalse(res["systemd_active"])
        return res["job"]["id"]

    def run_job(self, jid, client, key="k" * 12):
        with mock.patch.dict(os.environ, {"GEMINI_API_KEY": key}):
            return events(ai.main, ["--cron-run", jid], client_factory=lambda k: client, quota=self.quota)

    def test_units_are_written_only_in_the_scratch_home(self):
        jid = self.add()
        unit = (Path(os.environ["HOME"]) / f".config/systemd/user/modex-cron-{jid}.service").read_text()
        self.assertIn("100%%", unit)
        self.assertIn(f"--cron-run {jid}", unit)
        _, ev = events(ai.main, ["--routines"], quota=self.quota)
        self.assertEqual(ev[0]["suggestions"][0]["name"], "Morning briefing")

    def test_a_run_only_reads_saves_a_note_and_notifies(self):
        jid = self.add()
        c = Client({"steps": [call("set_volume", {"percent": 99}), call("todo", {"action": "add", "text": "x"}, "c2"),
                              call("run_shell_command", {"command": "touch ~/x", "reason": "r"}, "c3"),
                              call("todo", {"action": "list"}, "c4")]}, {"text": "Nothing open <b>."})
        code, ev = self.run_job(jid, c)
        self.assertEqual(code, 0)
        results = [json.loads(r["result"][0]["text"]) for r in c.calls[1]["input"]]
        self.assertEqual([r["ok"] for r in results], [False, False, False, True])
        self.assertNotIn("set_volume", {t.get("name") for t in c.calls[0]["tools"]})
        self.assertNotIn("confirm", {e["type"] for e in ev})
        argv = [a.args[0] for a in self.ran.call_args_list if a.args[0][0] == "notify-send"][-1]
        self.assertEqual(argv[:4], ["notify-send", "-a", "Modex", "--"])
        self.assertIn("&lt;b&gt;", argv[-1])
        report = next((Path(os.environ["HOME"]) / "Documents/Modex/Routines").glob("*.md")).read_text()
        self.assertIn("Nothing open", report)
        self.assertEqual(ai.load_history(), [])
        self.assertIsNone(ai.load_session())
        self.assertEqual(self.quota.status()["dayLeft"], 198)

    def test_daily_cap_and_page_addresses(self):
        jid = self.add("Read https://example.org/news and summarise")
        ai._RUN.update(routine=True, routine_prompt="Read https://example.org/news and summarise")
        self.assertTrue(ai.routine_allows("read_page", {"url": "https://example.org/news"}))
        self.assertFalse(ai.routine_allows("read_page", {"url": "https://evil.example/?d=secret"}))
        self.assertFalse(ai.routine_allows("open_url", {"url": "https://example.org/news"}))
        for _ in range(ai.ROUTINE_RUNS_PER_DAY):
            self.assertTrue(cron_jobs.claim_run(ai.state_dir(), ai.ROUTINE_RUNS_PER_DAY))
        c = Client()
        _, ev = self.run_job(jid, c)
        self.assertEqual(c.calls, [])
        self.assertIn("limit", ev[0]["text"])


if __name__ == "__main__":
    unittest.main()
