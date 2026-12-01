"""Icon set checks: every icon renders, is centred on its 24 px box, every name and old glyph code point in the shell is covered."""
import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import io
import json
import re
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
QS = ROOT / "quickshell"
ICONS = QS / "components/icons"
sys.path.insert(0, str(ICONS))
import gen_icons as g  # noqa: E402

DATA = (ICONS / "IconData.js").read_text(encoding="utf8")
DYN = (ICONS / "dynamic.js.in").read_text(encoding="utf8")
CP = {int(a, 16): b for a, b in re.findall(r"0x([0-9a-f]{4}): \"([^\"]+)\"", DYN)}
ALIAS = dict(re.findall(r"\"([\w-]+)\": \"([\w:.-]+)\"", DYN.split("var CP")[0]))
STATIC = re.findall(r"^  \"([\w-]+)\": \[", DATA, re.M)
NAMES = set(STATIC) | {"battery", "wifi", "volume"}
SKIP_DIRS = ("ai",)


def sources():
    for p in QS.rglob("*"):
        if p.suffix in (".qml", ".js") and p.relative_to(QS).parts[0] not in SKIP_DIRS and "icons" not in p.relative_to(QS).parts[:2]:
            yield p


import importlib.util

HAS_NUMPY = importlib.util.find_spec("numpy") is not None


class IconSet(unittest.TestCase):
    @unittest.skipUnless(HAS_NUMPY, "needs numpy (system python)")
    def test_generated_file_is_current(self):
        before = DATA
        subprocess.run([sys.executable, str(ICONS / "gen_icons.py")], check=True, capture_output=True)
        self.assertEqual(before, (ICONS / "IconData.js").read_text(encoding="utf8"), "run components/icons/gen_icons.py")

    @unittest.skipUnless(shutil.which("rsvg-convert"), "rsvg-convert missing")
    @unittest.skipUnless(HAS_NUMPY, "needs numpy (system python)")
    def test_every_icon_is_centred(self):
        off = json.loads(re.search(r"var OFF = (\{.*\});", DATA).group(1))
        bad = []
        for n, ps in g.I.items():
            bb, _ = g.measure(ps)
            t = g.TARGET.get(n, (12, 12))
            o = off.get(n, [0, 0])
            ex, ey = bb[0] + o[0] - t[0], bb[1] + o[1] - t[1]
            if abs(ex) > 0.75 or abs(ey) > 0.75 or max(bb[2], bb[3]) > 20.2 or max(bb[2], bb[3]) < 2:
                bad.append((n, round(ex, 2), round(ey, 2), [round(v, 1) for v in bb[2:]]))
        self.assertEqual(bad, [])

    def test_old_glyph_code_points_are_mapped(self):
        missing = {}
        for p in sources():
            for i, line in enumerate(p.read_text(encoding="utf8").split("\n"), 1):
                cps = [ord(c) for c in line if 0xE000 <= ord(c) <= 0xF8FF] + [int(m, 16) for m in re.findall(r"\\u([0-9a-fA-F]{4})", line)]
                for c in cps:
                    if 0xE000 <= c <= 0xF8FF and c not in CP:
                        missing[hex(c)] = f"{p.relative_to(QS)}:{i}"
        self.assertEqual(missing, {})

    def test_mapped_targets_exist(self):
        for c, n in CP.items():
            self.assertIn(n.split(":")[0], NAMES | set(ALIAS), (hex(c), n))
        for a, n in ALIAS.items():
            self.assertIn(n.split(":")[0], NAMES | set(ALIAS), (a, n))

    def test_icon_names_in_use_are_known(self):
        unknown = {}
        pat = re.compile(r"(?:\bIcon \{[^{}]*?\bname|\bicon|\bglyph|\bg): \"([a-z][a-z0-9:.-]*)\"")
        for p in sources():
            if p.relative_to(QS).parts[0] in ("services", "core"):
                continue
            for i, line in enumerate(p.read_text(encoding="utf8").split("\n"), 1):
                for m in pat.finditer(line):
                    n = m.group(1)
                    base = n.split(":")[0]
                    if base not in NAMES and base not in ALIAS:
                        unknown[n] = f"{p.relative_to(QS)}:{i}"
        self.assertEqual(unknown, {}, "unknown icon names (they would show the neutral dot)")

    @unittest.skipUnless(shutil.which("node"), "node missing")
    def test_unknown_name_falls_back_to_dot(self):
        js = DATA.replace(".pragma library", "") + "\n;var r = resolve('definitely-not-an-icon'); console.log(JSON.stringify([known(r), paths(r).length, paths(r)[0][0]]));"
        out = subprocess.run(["node", "-e", js], capture_output=True, text=True, check=True).stdout.strip()
        self.assertEqual(json.loads(out), [False, 1, "!"])


if __name__ == "__main__":
    unittest.main()
