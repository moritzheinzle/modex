"""The memory vault: safe names, links and index, secrets, user edits kept, import, daily notes, clipped context."""

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import json
import os
import stat
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "ai"))
import memory_store as ms  # noqa: E402


class Vault(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        self.v, self.s = self.root / "vault", self.root / "state"
        self.s.mkdir()

    def add(self, text, **kw):
        return ms.remember(self.v, self.s, text, **kw)

    def test_note_per_subject_links_and_index_keeping_user_text(self):
        res = self.add("Birthday is 3 May", name="Anna", kind="person", links=["Garden", "../x"])
        note = Path(res["path"])
        self.assertEqual(note, self.v / "People/Anna.md")
        self.assertIn("[[Garden]] [[x]]", note.read_text())
        self.assertEqual(stat.S_IMODE(note.stat().st_mode), 0o600)
        index = self.v / "Modex.md"
        self.assertIn("[[Anna]]", index.read_text())
        index.write_text("my own intro\n" + index.read_text() + "my own end\n")
        note.write_text(note.read_text() + "I wrote this myself about tea\n")
        self.add("Likes tea", name="anna", kind="fact")
        self.assertEqual([n for _, n, _ in ms.notes(self.v)], ["Anna"])
        self.assertTrue(self.add("Likes tea", name="Anna").get("duplicate"))
        for text in (index.read_text(),):
            self.assertIn("my own intro", text)
            self.assertIn("my own end", text)
        self.assertIn("I wrote this myself", note.read_text())

    def test_names_cannot_escape(self):
        for name in ("../../etc/passwd", "/tmp/x", ".hidden", "a\nb", "..", "x" * 300, "[[y]]|z"):
            res = self.add("some fact here", name=name)
            if res["ok"]:
                p = Path(res["path"])
                self.assertEqual(p.parent, self.v / "Facts", name)
                self.assertFalse(p.name.startswith("."), name)
        self.assertFalse((self.root / "etc").exists())
        self.assertFalse(self.add("x", name="Modex")["ok"])

    def test_symlinks_are_never_written_through(self):
        outside = self.root / "outside.md"
        outside.write_text("keep")
        (self.v / "Facts").mkdir(parents=True)
        (self.v / "Facts/Trap.md").symlink_to(outside)
        self.assertFalse(self.add("new line", name="Trap")["ok"])
        (self.v / "People").symlink_to(self.root)
        self.assertFalse(self.add("new line", name="Bob", kind="person")["ok"])
        self.assertEqual(outside.read_text(), "keep")
        self.assertFalse((self.root / "Bob.md").exists())

    def test_secrets_are_refused(self):
        for s in ("my password is hunter2", "api key AIzaSyFAKEFAKEFAKEFAKEFAKE", "card 4111111111111111",
                  "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEYabcd"):
            self.assertFalse(self.add(s)["ok"], s)
            self.assertFalse(ms.add_daily(self.v, self.s, "q", s) and s in "".join(p.read_text() for p in self.v.rglob("*.md")), s)
        self.assertFalse(ms.add_daily(self.v, self.s, "what is my password", "hunter2"))

    def test_forget_removes_only_untouched_own_lines(self):
        note = Path(self.add("Likes green tea", name="Anna", kind="person")["path"])
        self.add("Drinks tea daily", name="Anna")
        note.write_text(note.read_text().replace("Drinks tea daily", "Drinks tea twice daily") + "my tea line\n")
        res = ms.forget(self.v, self.s, "tea")
        self.assertEqual(res["forgotten"], 1)
        self.assertIn("kept", res)
        self.assertIn("twice daily", note.read_text())
        self.assertIn("my tea line", note.read_text())
        self.assertFalse(ms.forget(self.v, self.s, "twice")["ok"])
        self.assertFalse(ms.forget(self.v, self.s, "te")["ok"])

    def test_forgetting_a_whole_own_note_deletes_it(self):
        note = Path(self.add("Uses Rust", name="Engine", kind="project", links=["Anna"])["path"])
        self.assertTrue(ms.forget(self.v, self.s, "engine")["ok"])
        self.assertFalse(note.exists())
        self.assertNotIn("[[Engine]]", (self.v / "Modex.md").read_text())

    def test_context_is_relevant_and_clipped(self):
        self.add("Lives in Graz", name="Anna", kind="person")
        self.add("Prefers metric units", name="Units", kind="preference")
        for i in range(60):
            self.add(f"unrelated entry number {i} about gardening", name=f"G{i}")
        ctx = ms.context(self.v, "where does Anna live?")
        self.assertIn("Anna", ctx[0])
        self.assertTrue(any("metric" in c for c in ctx))
        self.assertFalse(any("gardening" in c for c in ctx))
        self.assertLessEqual(len(" | ".join(ms.context(self.v, "gardening"))), 800)
        self.assertEqual(ms.recall(self.v, "graz")["notes"][0]["note"], "Anna")

    def test_old_notes_are_imported_once(self):
        (self.s / "ai-notes.json").write_text(json.dumps({"facts": [{"id": "a", "text": "I am vegetarian"}]}))
        self.assertEqual(ms.import_notes(self.v, self.s), 1)
        self.assertEqual(ms.import_notes(self.v, self.s), 0)
        self.assertTrue((self.s / "ai-notes.json").exists())
        self.assertEqual(ms.recall(self.v, "vegetarian")["count"], 1)

    def test_daily_notes_and_settings(self):
        self.assertTrue(ms.add_daily(self.v, self.s, "q one", "answer\nsecond", now=0))
        ms.add_daily(self.v, self.s, "q two", "a2", now=60)
        text = next((self.v / "Daily").glob("*.md")).read_text()
        self.assertIn("q one", text)
        self.assertIn("> second", text)
        self.assertIn("q two", text)
        self.assertFalse(ms.history_enabled({"ai": {"history": False}}))
        self.assertTrue(ms.history_enabled({}))

    def test_vault_setting_stays_in_a_normal_home_folder(self):
        home = self.root / "home"
        home.mkdir()
        with mock.patch.dict(os.environ, {"HOME": str(home)}):
            default = home / "Documents/Modex"
            self.assertEqual(ms.vault_dir({"ai": {"vault": "~/notes/m"}}), home / "notes/m")
            for bad in ("/etc", "~", "~/.ssh/v", "~/../x", 5, ""):
                self.assertEqual(ms.vault_dir({"ai": {"vault": bad}}), default, bad)


if __name__ == "__main__":
    unittest.main()
