import _isolate  # noqa: F401,I001  (first import: scratch HOME)
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CTL = ROOT / "scripts" / "modex-ctl"


class DoctorTest(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.d = Path(t.name).resolve()
        self.home = self.d / "home"
        self.xdg_cfg = self.home / ".config"
        self.cfg = self.d / "modex-cfg"
        self.state = self.d / "modex-state"
        self.niri_dir = self.d / "niri-cfg"
        self.ai_dir = self.d / "ai"
        self.runtime = self.d / "run"
        self.bin = self.d / "bin"
        for p in (self.home, self.xdg_cfg / "quickshell", self.cfg, self.state, self.niri_dir, self.ai_dir / ".venv" / "bin", self.runtime, self.bin):
            p.mkdir(parents=True)

        self.ysock = self.runtime / "ydotool.sock"
        self.ysock.touch()
        self.ysock.chmod(0o600)

        self.mock_qs = self.bin / "mock-qs"
        self.mock_qs.write_text(
            "#!/bin/sh\n"
            "if [ \"${1:-}\" = \"--version\" ]; then echo 'quickshell 0.3.2 (mock)'; exit 0; fi\n"
            "if [ \"${1:-}\" = \"-c\" ] && [ \"${2:-}\" = \"modex\" ]; then echo 'rest|eDP-1|none'; exit 0; fi\n"
            "exit 1\n",
            encoding="utf-8",
        )
        self.mock_qs.chmod(0o755)

        fake_niri = self.bin / "niri"
        fake_niri.write_text("#!/bin/sh\necho 'niri 26.04 (mock)'\n", encoding="utf-8")
        fake_niri.chmod(0o755)

        fake_ydotool = self.bin / "ydotool"
        fake_ydotool.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
        fake_ydotool.chmod(0o755)

        fake_py = self.ai_dir / ".venv" / "bin" / "python"
        fake_py.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
        fake_py.chmod(0o755)

        (self.cfg / "shell.json").write_text(json.dumps({"version": 3, "theme": "glass"}) + "\n", encoding="utf-8")
        (self.state / "theme.json").write_text(json.dumps({"id": "glass"}) + "\n", encoding="utf-8")
        (self.state / "niri.kdl").write_text("// theme\n", encoding="utf-8")

        os.symlink(ROOT / "quickshell", self.xdg_cfg / "quickshell" / "modex")
        os.symlink(ROOT / "config" / "niri", self.niri_dir / "modex")
        os.symlink(self.state / "niri.kdl", self.niri_dir / "theme.kdl")
        os.symlink(ROOT / "themes", self.cfg / "themes")

    def run_doctor(self, **env_overrides):
        env = dict(
            os.environ,
            HOME=str(self.home),
            XDG_CONFIG_HOME=str(self.xdg_cfg),
            MODEX_CONFIG_DIR=str(self.cfg),
            MODEX_STATE_DIR=str(self.state),
            MODEX_NIRI_DIR=str(self.niri_dir),
            MODEX_AI_DIR=str(self.ai_dir),
            MODEX_QS=str(self.mock_qs),
            XDG_RUNTIME_DIR=str(self.runtime),
            YDOTOOL_SOCKET=str(self.ysock),
            PATH=f"{self.bin}:/usr/bin:/bin",
        )
        for k, v in env_overrides.items():
            if v is None:
                env.pop(k, None)
            else:
                env[k] = v
        return subprocess.run([str(CTL), "doctor"], env=env, capture_output=True, text=True, timeout=15)

    def test_doctor_exits_zero_and_has_no_stale_warnings(self):
        r = self.run_doctor()
        out = r.stdout + r.stderr
        self.assertEqual(r.returncode, 0, out)
        self.assertNotIn("FAIL", out)
        self.assertIn("quickshell 0.3.2 (mock)", out)
        self.assertIn("niri 26.04 (mock)", out)
        self.assertIn("running: islands (rest|eDP-1|none)", out)
        self.assertNotIn("modex-shell.kdl", out)
        self.assertNotIn(".local/bin/modex-ctl", out)
        self.assertNotIn("Re-run the installer", out)
        self.assertNotIn("neither ~/modex/ai/.venv", out)
        for link in (
            self.xdg_cfg / "quickshell" / "modex",
            self.niri_dir / "modex",
            self.niri_dir / "theme.kdl",
            self.cfg / "themes",
        ):
            self.assertIn(str(link), out)

    def test_doctor_respects_modex_ai_dir_and_repo_relative_ai_dir(self):
        r = self.run_doctor()
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        line = next((l for l in r.stdout.splitlines() if "assistant:" in l), "")
        self.assertIn("ok", line)
        self.assertIn(".venv/bin/python", line)

        # Empty MODEX_AI_DIR (without .venv) must not fall back to repo or ~/modex venv
        empty_ai = self.d / "empty-ai"
        empty_ai.mkdir()
        r_empty = self.run_doctor(MODEX_AI_DIR=str(empty_ai))
        line_empty = next((l for l in r_empty.stdout.splitlines() if "assistant:" in l), "")
        self.assertNotIn(".venv/bin/python", line_empty)

        # Unset MODEX_AI_DIR: doctor should check repo-relative <repo>/ai/.venv/bin/python, not $HOME/modex/ai/.venv
        r_repo = self.run_doctor(MODEX_AI_DIR=None)
        self.assertEqual(r_repo.returncode, 0, r_repo.stdout + r_repo.stderr)
        if (ROOT / "ai" / ".venv" / "bin" / "python").is_file():
            line_repo = next((l for l in r_repo.stdout.splitlines() if "assistant:" in l), "")
            self.assertIn("ok", line_repo)
            self.assertIn(".venv/bin/python", line_repo)
        self.assertNotIn("~/modex/ai/.venv", r_repo.stdout)

    def test_doctor_dangling_link_uses_fix_hint_not_installer(self):
        (self.niri_dir / "theme.kdl").unlink()
        os.symlink(self.d / "missing-target", self.niri_dir / "theme.kdl")
        r = self.run_doctor()
        out = r.stdout + r.stderr
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("FAIL", out)
        self.assertIn("Fix: ln -sfn", out)
        self.assertNotIn("Re-run the installer", out)

    def test_doctor_invalid_shell_json_fails_cleanly_without_traceback(self):
        (self.cfg / "shell.json").write_text("{broken json", encoding="utf-8")
        r = self.run_doctor()
        out = r.stdout + r.stderr
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("FAIL", r.stdout)
        self.assertNotIn("Traceback", out)
        self.assertNotIn("JSONDecodeError", out)


if __name__ == "__main__":
    unittest.main()
