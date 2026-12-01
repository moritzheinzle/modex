import _isolate  # noqa: F401  (first import: scratch HOME)
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SHELLS = ("quickshell", "quickshell-current")
NAMES = ("AiService", "AiInput", "Clock", "Suggest", "AiSettings")


class SharedTest(unittest.TestCase):
    def test_both_shells_load_the_one_copy(self):
        for shell in SHELLS:
            link = ROOT / shell / "shared"
            self.assertTrue(link.is_symlink(), shell)
            self.assertEqual(link.resolve(), (ROOT / "shared").resolve())
            qmldir = (ROOT / shell / "services" / "qmldir").read_text()
            for name in NAMES:
                self.assertIn(f"singleton {name} ../shared/{name}.qml", qmldir)
                self.assertFalse((ROOT / shell / "services" / f"{name}.qml").exists())

    def test_every_host_member_is_declared_by_both_shells(self):
        used = set()
        for f in (ROOT / "shared").glob("*.qml"):
            used |= set(re.findall(r"\bHost\.(\w+)", re.sub(r"//.*", "", f.read_text())))
        for shell in SHELLS:
            host = (ROOT / shell / "host" / "Host.qml").read_text()
            declared = set(re.findall(r"(?:property \w+|function) (\w+)", host))
            self.assertEqual(used - declared, set(), shell)

    def test_shared_files_import_no_shell_folder(self):
        for f in (ROOT / "shared").glob("*.qml"):
            for imp in re.findall(r'^import "([^"]+)"', f.read_text(), re.M):
                self.assertEqual(imp, "../host", f.name)


if __name__ == "__main__":
    unittest.main()
