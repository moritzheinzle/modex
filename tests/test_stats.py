import _isolate  # noqa: F401  (first import: scratch HOME)
import json
import subprocess
import sys
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "modex-stats"


class StatsTest(unittest.TestCase):
    def test_one_sample_has_the_shape_the_panel_reads(self):
        r = subprocess.run([sys.executable, str(SCRIPT), "--once"], capture_output=True, text=True, timeout=20, check=True)
        d = json.loads(r.stdout)
        self.assertTrue(d["cores"] and all(0 <= c <= 100 for c in d["cores"]))
        self.assertEqual(len(d["load"]), 3)
        self.assertGreater(d["disk"]["total"], 0)
        self.assertLessEqual(len(d["procs"]), 5)


if __name__ == "__main__":
    unittest.main()
