import _isolate  # noqa: F401  (first import: scratch HOME)
import importlib.machinery
import importlib.util
import json
import os
import time
import unittest
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
loader = importlib.machinery.SourceFileLoader("modex_suggest", str(ROOT / "scripts" / "modex-suggest"))
S = importlib.util.module_from_spec(importlib.util.spec_from_loader("modex_suggest", loader))
loader.exec_module(S)


class SuggestTest(unittest.TestCase):
    def test_links_that_look_secret_are_ignored(self):
        self.assertIsNotNone(S.link_offer("https://example.org/a/page?q=cats"))
        for bad in ("hunter2", "Xk9#mP2$vLq8", "https://u:pw@example.org/", "https://example.org/?token=abc",
                    "https://example.org/#access_token=abc", "https://example.org/r/aB3dE6gH9jK2mN5pQ8sT1vW4",
                    "https://example.org/" + "0f" * 20, "file:///etc/passwd", "see https://example.org", "https://localhost/x",
                    "https://example.org/" + "a" * 2000):
            self.assertIsNone(S.link_offer(bad), bad)

    def test_actions_are_argv_lists_and_text_is_clipped(self):
        path = Path("/tmp/$(rm -rf x);\n" + "n" * 300 + ".png")
        o = S.screenshot_offer(path)
        self.assertLessEqual(len(o["detail"]), 120)
        self.assertNotIn("\n", o["detail"])
        for a in o["actions"]:
            self.assertTrue(all(isinstance(x, str) for x in a["argv"]))
            if a["argv"][0] == "sh":
                self.assertNotIn("rm -rf", a["argv"][2])

    def test_battery_only_when_low_and_discharging(self):
        none = lambda _: None
        self.assertIsNone(S.battery_offer(50, "Discharging", "d", none))
        self.assertIsNone(S.battery_offer(10, "Charging", "d", none))
        a, b, c = (S.battery_offer(n, "Discharging", "d", none) for n in (15, 12, 4))
        self.assertEqual(a["id"], b["id"])
        self.assertNotEqual(a["id"], c["id"])

    def test_calendar_only_soon_and_survives_junk(self):
        now = datetime(2026, 12, 1, 10, 0)
        data = {"events": [{"title": "Call", "date": "2026-12-01", "start_time": "10:05", "location": "https://meet.example.org/x"},
                           {"title": "Later", "date": "2026-12-01", "start_time": "12:00"}, {"title": 3}, "x",
                           {"title": "Bad", "date": "no", "start_time": "10:01"}]}
        out = S.calendar_offers(data, now)
        self.assertEqual([o["title"] for o in out], ["Call in 5 min"])
        self.assertEqual(out[0]["actions"][0]["label"], "Join")
        self.assertEqual(S.calendar_offers(None, now), [])

    def test_watcher_offers_new_things_once(self):
        downloads = Path(os.environ["HOME"]) / "Downloads"
        downloads.mkdir(exist_ok=True)
        clip = ["https://old.example.org/"]
        w = S.Watcher(time.time() - 1, clipboard=lambda: clip[0])
        self.assertEqual(w.poll(("link", "download")), [])
        clip[0] = "https://new.example.org/"
        (downloads / "a.pdf").write_text("x")
        (downloads / "b.zip").write_text("x")
        (downloads / "b.zip.part").write_text("x")
        (downloads / "run.sh").write_text("x")
        self.assertEqual([o["kind"] for o in w.poll(("link", "download"))], ["link"])
        got = {o["detail"]: [a["label"] for a in o["actions"]] for o in w.poll(("link", "download"))}
        self.assertEqual(got, {"a.pdf": ["Open", "Folder"], "run.sh": ["Folder"]})
        self.assertEqual(w.poll(("link", "download")), [])
        again = S.Watcher(0, clipboard=lambda: clip[0])
        again.poll(("download",))
        self.assertEqual([o["detail"] for o in again.poll(("download",))], [])
        seen = json.loads((Path(os.environ["MODEX_STATE_DIR"]) / "suggest-seen.json").read_text())
        self.assertNotIn("new.example.org", " ".join(seen))

    def test_kinds_come_from_the_settings(self):
        cfg = Path(os.environ["MODEX_CONFIG_DIR"]) / "shell.json"
        cfg.write_text('{"suggest": ["battery", "nonsense"]}')
        self.assertEqual(S.enabled(), ("battery",))
        cfg.unlink()
        self.assertEqual(S.enabled(), S.KINDS)


if __name__ == "__main__":
    unittest.main()
