"""Guard: every test module isolates HOME and the MODEX_* directories before it imports anything of ours."""
import _isolate  # noqa: I001  (must come first)
import ast
import sys
import unittest
from pathlib import Path

TESTS = Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS.parent / "ai"))
import modex_ai as ai  # noqa: E402


class Isolation(unittest.TestCase):
    def test_every_module_imports_isolate_first(self):
        for path in sorted(TESTS.glob("test_*.py")):
            names = []
            for node in ast.parse(path.read_text(encoding="utf-8")).body:
                if isinstance(node, ast.Import):
                    names += [a.name for a in node.names]
                elif isinstance(node, ast.ImportFrom) and node.module != "__future__":
                    names.append(node.module)
            self.assertEqual(names[:1], ["_isolate"], f"{path.name}: `import _isolate` must be its first import")

    def test_directories_are_not_the_users(self):
        for d in (ai.home(), ai.state_dir(), ai.config_dir()):
            self.assertFalse(d.resolve().is_relative_to(_isolate.REAL_HOME), d)


if __name__ == "__main__":
    unittest.main()
