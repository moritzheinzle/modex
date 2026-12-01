import _isolate  # noqa: F401  (first import: scratch HOME)
import contextlib
import io
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "ai"))
import cron_jobs  # noqa: E402
import memory_store  # noqa: E402
import modex_ai  # noqa: E402


def run(*argv):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = modex_ai.main(list(argv))
    return code, [json.loads(x) for x in out.getvalue().splitlines()]


class SettingsCommandsTest(unittest.TestCase):
    def test_remember_announces_and_undo_removes_only_that_line(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            modex_ai.tool_remember({"text": "Anna likes tea", "name": "Anna"})
            modex_ai.tool_remember({"text": "Anna lives in Graz", "name": "Anna"})
            modex_ai.tool_remember({"text": "Anna lives in Graz", "name": "Anna"})  # known already: no second notice
        saved = [e for e in map(json.loads, out.getvalue().splitlines()) if e["type"] == "remembered"]
        self.assertEqual([e["text"] for e in saved], ["Anna likes tea", "Anna lives in Graz"])
        path = next(memory_store.vault_dir({}).rglob("Anna.md"))
        path.write_text(path.read_text() + "my own line\n")
        _, events = run("--memory-forget", "Anna", saved[1]["mark"])
        self.assertTrue(events[-1]["ok"])
        self.assertIn("likes tea", path.read_text())
        self.assertNotIn("Graz", path.read_text())
        _, events = run("--memory-forget", "Anna")
        self.assertTrue(events[-1]["ok"])
        self.assertIn("my own line", path.read_text())
        _, events = run("--memory-forget", "Anna")
        self.assertFalse(events[-1]["ok"])
        _, events = run("--memory-forget", "../../etc")
        self.assertFalse(events[-1]["ok"])

    def test_routine_toggle_and_remove(self):
        job = cron_jobs.cron_job("add", modex_ai.state_dir(), name="x", schedule="*-*-* 08:00", prompt="hi", run_systemctl=False)["job"]
        self.assertTrue(run("--routine", "toggle", job["id"])[1][-1]["ok"])
        self.assertFalse(run("--routines")[1][-1]["jobs"][0]["enabled"])
        self.assertTrue(run("--routine", "remove", job["id"])[1][-1]["ok"])
        self.assertEqual(run("--routines")[1][-1]["jobs"], [])
        self.assertFalse(run("--routine", "remove", "nothing")[1][-1]["ok"])


if __name__ == "__main__":
    unittest.main()
