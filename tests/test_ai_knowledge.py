"""The search index: what is left out, incremental updates, link expansion, privacy of the database."""

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import contextlib
import io
import json
import os
import shutil
import stat
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "ai"))
import knowledge  # noqa: E402
import modex_ai as ai  # noqa: E402


class Index(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.home, self.state = self.root / "home", self.root / "state"
        self.home.mkdir()
        self.state.mkdir()
        p = mock.patch.dict(os.environ, {"HOME": str(self.home), "MODEX_STATE_DIR": str(self.state),
                                         "MODEX_CONFIG_DIR": str(self.root / "cfg")})
        p.start()
        self.addCleanup(p.stop)

    def write(self, rel, text):
        p = self.home / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text) if isinstance(text, str) else p.write_bytes(text)
        return p

    def run_index(self, cfg=None):
        return knowledge.update(cfg or {}, self.state)

    def paths(self, query="zebra", cfg=None):
        return {r.get("path", r["title"]) for r in knowledge.search(query, cfg or {}, self.state)["results"]}

    def test_only_ordinary_files_are_indexed(self):
        good = [self.write("Documents/plan.txt", "the zebra plan"), self.write("Downloads/a/b.md", "zebra"),
                self.write("modex/ai/tool.py", "# zebra"), self.write("modex/README.md", "zebra")]
        outside = self.write("Private/zebra.txt", "zebra")
        for rel in ("Documents/.hidden.txt", "Documents/.git/c.txt", "Documents/passwords.txt", "Documents/my-secret.md",
                    "Documents/key.pem", "Documents/app.env", "Documents/node_modules/x.js", "Documents/build/x.txt",
                    "Documents/vendor/x.txt", "modex/data.txt", "Music/z.txt"):
            self.write(rel, "zebra")
        self.write("Documents/bin.txt", b"zebra\x00\x01")
        self.write("Documents/leak.txt", "zebra -----BEGIN OPENSSH PRIVATE KEY----- abc")
        (self.home / "Documents/link.txt").symlink_to(outside)
        (self.home / "Documents/linkdir").symlink_to(outside.parent)
        self.run_index()
        self.assertEqual(self.paths(), {str(p) for p in good})

    def test_extra_folders_must_be_normal_folders_in_home(self):
        self.write(".config/x/a.py", "zebra")
        self.write("code/a.py", "zebra")
        (self.home / "sneaky").symlink_to(self.home / ".config")
        cfg = {"ai": {"index": ["~", "/etc", "~/.config", "~/sneaky", "~/code", "~/..", 7]}}
        self.assertEqual([str(r) for r, _ in knowledge.roots(cfg)], [str(self.home / "code")])

    def test_incremental_removal_and_recheck_at_question_time(self):
        a = self.write("Documents/a.txt", "zebra one")
        b = self.write("Documents/b.txt", "zebra two")
        self.assertEqual(self.run_index()["changed"], 2)
        self.assertEqual(self.run_index()["changed"], 0)
        a.write_text("giraffe now, longer text")
        self.assertEqual(self.run_index()["changed"], 1)
        self.assertEqual(self.paths("giraffe"), {str(a)})
        b.unlink()
        b.symlink_to(self.write("elsewhere.txt", "zebra"))
        self.assertEqual(self.paths(), set())
        b.unlink()
        self.assertEqual(self.run_index()["removed"], 1)

    def test_budget_stops_and_continues(self):
        for i in range(5):
            self.write(f"Documents/{i}.txt", "zebra")
        res = knowledge.update({}, self.state, max_seconds=-1)
        self.assertFalse(res["complete"])
        self.assertTrue(self.run_index()["complete"])

    def test_todos_calendar_links_and_private_database(self):
        (self.state / "ai-todos.json").write_text(json.dumps({"items": [{"text": "feed the zebra", "done": False}]}))
        self.write("Documents/Modex/People/Anna.md", "# Anna\n- keeps a zebra\n[[Garden]]\n")
        self.write("Documents/Modex/Projects/Garden.md", "# Garden\nroses\n")
        self.run_index()
        res = knowledge.search("zebra", {}, self.state)
        self.assertIn("To-do list (Aufgaben)", {r["title"] for r in res["results"]})
        linked = [r for r in res["results"] if r["title"] == "Garden.md"]
        self.assertEqual(linked[0]["linkedFrom"], "Anna")
        self.assertEqual(stat.S_IMODE(knowledge.db_path(self.state).stat().st_mode), 0o600)
        for bad in ('"', "a OR (", "NEAR(*", "-- ;"):
            knowledge.search(bad, {}, self.state)
        knowledge.db_path(self.state).write_bytes(b"not a database at all" * 100)
        self.assertTrue(self.run_index()["ok"])

    @unittest.skipUnless(shutil.which("pdftotext"), "pdftotext not installed")
    def test_broken_pdf_is_harmless(self):
        self.write("Documents/x.pdf", b"%PDF-1.4 garbage")
        self.assertTrue(self.run_index()["ok"])

    def test_tool_shows_clickable_files_and_never_indexes_inline(self):
        self.write("Documents/a.txt", "zebra")
        with mock.patch.object(ai, "spawn_detached", return_value=(True, "")) as sp:
            ai.set_runtime("en", {})
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                res, _ = ai.execute_tool("search_knowledge", {"query": "zebra"})
            self.assertEqual(res["results"], [])
            self.assertEqual(sp.call_args.args[0][-1], "--index")
            self.run_index()
            with contextlib.redirect_stdout(buf):
                res, _ = ai.execute_tool("search_knowledge", {"query": "zebra"})
        self.assertIn("untrusted", res["note"])
        widget = [json.loads(x) for x in buf.getvalue().splitlines() if '"widget"' in x][0]
        self.assertEqual(widget["data"]["files"][0]["name"], "a.txt")


if __name__ == "__main__":
    unittest.main()
