import _isolate  # noqa: F401  (first import: scratch HOME)
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SHELLS = ("quickshell", "quickshell-current")
NAMES = ("AiService", "AiInput", "Clock", "Suggest", "AiSettings")
ALLOWED_SHARED_IMPORTS = {"../host", "ids.js", "rim.js"}
EXPECTED_IDS_KEYS = {
    "themes",
    "barStyles",
    "layouts",
    "hiddenLayouts",
    "layoutAliases",
    "presets",
    "materials",
    "shapes",
    "densities",
    "gauges",
    "splitKinds",
    "suggestKinds",
    "gaugeLabels",
    "splitLabels",
    "suggestLabels",
}
EXPECTED_IPC = {
    "setTheme": ("string",),
    "cycleTheme": (),
    "setBarStyle": ("string",),
    "cycleBarStyle": (),
    "setLayout": ("string",),
    "cycleLayout": (),
    "setPreset": ("string",),
    "cyclePreset": (),
    "setMode": ("string",),
    "setRest": ("string",),
    "setMaterial": ("string",),
    "toggleCalendar": (),
    "toggleHub": (),
    "toggleMedia": (),
    "toggleClipboard": (),
    "toggleNotes": (),
    "togglePower": (),
    "toggleThemes": (),
    "toggleControlCenter": ("string",),
    "toggleSettings": (),
    "toggleLauncher": (),
    "toggleSpotlight": (),
    "toggleAssistant": ("string",),
    "openAssistant": ("string",),
    "toggleVoice": (),
    "askSelection": (),
    "askScreen": (),
    "toggleFocus": (),
    "dismiss": (),
    "showCustom": ("string", "string", "string", "int"),
    "showOsd": ("string", "real"),
    "islandState": (),
    "layoutState": (),
    "layoutCheck": (),
}


def _extract_ipc_functions(qml_path: Path) -> tuple[str | None, dict[str, tuple[tuple[str, ...], str | None]]]:
    text = qml_path.read_text(encoding="utf-8")
    m = re.search(r"\bIpcHandler\s*\{", text)
    if not m:
        return None, {}
    i = m.end() - 1
    depth = 0
    in_str = None
    in_line_comment = False
    in_block_comment = False
    start = i + 1
    end = len(text)
    while i < len(text):
        ch = text[i]
        nxt = text[i : i + 2]
        if in_line_comment:
            if ch == "\n":
                in_line_comment = False
        elif in_block_comment:
            if nxt == "*/":
                in_block_comment = False
                i += 1
        elif in_str:
            if ch == "\\":
                i += 1
            elif ch == in_str:
                in_str = None
        else:
            if nxt == "//":
                in_line_comment = True
                i += 1
            elif nxt == "/*":
                in_block_comment = True
                i += 1
            elif ch in ('"', "'"):
                in_str = ch
            elif ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    end = i
                    break
        i += 1

    body = text[start:end]
    target_m = re.search(r'\btarget\s*:\s*"([^"]+)"', body)
    target = target_m.group(1) if target_m else None

    # Scan functions declared at top level (depth == 0 relative to IpcHandler body)
    funcs: dict[str, tuple[tuple[str, ...], str | None]] = {}
    depth = 0
    in_str = None
    in_line_comment = False
    in_block_comment = False
    fn_re = re.compile(r"function\s+(\w+)\s*\(([^)]*)\)\s*(?::\s*(\w+))?\s*\{")
    i = 0
    while i < len(body):
        ch = body[i]
        nxt = body[i : i + 2]
        if in_line_comment:
            if ch == "\n":
                in_line_comment = False
        elif in_block_comment:
            if nxt == "*/":
                in_block_comment = False
                i += 1
        elif in_str:
            if ch == "\\":
                i += 1
            elif ch == in_str:
                in_str = None
        else:
            if nxt == "//":
                in_line_comment = True
                i += 1
            elif nxt == "/*":
                in_block_comment = True
                i += 1
            elif ch in ('"', "'"):
                in_str = ch
            elif depth == 0 and body.startswith("function", i) and (i == 0 or not body[i - 1].isalnum()):
                fm = fn_re.match(body, i)
                if fm:
                    name, raw_params, ret_type = fm.groups()
                    params: tuple[str, ...] = ()
                    if raw_params.strip():
                        params = tuple(
                            p.split(":", 1)[1].strip() if ":" in p else ""
                            for p in raw_params.split(",")
                        )
                    funcs[name] = (params, ret_type)
                    i = fm.end() - 1
                    depth += 1
            elif ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
        i += 1
    return target, funcs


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
                self.assertIn(imp, ALLOWED_SHARED_IMPORTS, f"{f.name}: {imp}")

    def test_ids_json_and_js_match(self):
        json_path = ROOT / "shared" / "ids.json"
        js_path = ROOT / "shared" / "ids.js"
        self.assertTrue(json_path.is_file(), "shared/ids.json missing")
        self.assertTrue(js_path.is_file(), "shared/ids.js missing")
        data = json.loads(json_path.read_text(encoding="utf-8"))
        self.assertEqual(set(data.keys()), EXPECTED_IDS_KEYS)
        js_text = js_path.read_text(encoding="utf-8")
        self.assertTrue(js_text.lstrip().startswith(".pragma library"), "shared/ids.js must start with .pragma library")
        m = re.search(r"\bvar\s+DATA\s*=\s*(\{.*\})\s*;?\s*$", js_text, re.S)
        self.assertIsNotNone(m, "shared/ids.js must define var DATA = <json>")
        js_data = json.loads(m.group(1))
        self.assertEqual(js_data, data)
        # Basic structural checks
        self.assertEqual(len(data["presets"]), 17)
        self.assertEqual(len({p["id"] for p in data["presets"]}), 17)
        self.assertTrue(set(data["hiddenLayouts"]).issubset(set(data["layouts"])))
        self.assertEqual(set(data["gaugeLabels"].keys()), set(data["gauges"]))
        self.assertEqual(set(data["splitLabels"].keys()), set(data["splitKinds"]))
        self.assertEqual(set(data["suggestLabels"].keys()), set(data["suggestKinds"]))

    def test_ipc_handlers_match_across_shells(self):
        shells = {
            "islands": ROOT / "quickshell" / "ModexIpc.qml",
            "current": ROOT / "quickshell-current" / "Ipc.qml",
        }
        parsed = {}
        for label, path in shells.items():
            target, funcs = _extract_ipc_functions(path)
            self.assertEqual(target, "modex", f"{label}: IpcHandler target must be 'modex'")
            for name, expected_params in EXPECTED_IPC.items():
                self.assertIn(name, funcs, f"{label} ({path.name}) missing IPC function {name}")
                params, ret = funcs[name]
                self.assertEqual(params, expected_params, f"{label}.{name} params mismatch")
                self.assertEqual(ret, "string", f"{label}.{name} return type must be string")
            self.assertIn("testWidget", funcs, f"{label} missing testWidget")
            self.assertEqual(funcs["testWidget"], (("string",), "string"), f"{label}.testWidget signature mismatch")
            parsed[label] = funcs
        # Production IPC functions must match identically across both shells
        for name in EXPECTED_IPC:
            self.assertEqual(parsed["islands"][name], parsed["current"][name], name)


if __name__ == "__main__":
    unittest.main()
