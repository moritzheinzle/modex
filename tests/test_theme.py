import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
THEME = ROOT / "scripts/modex-theme"
MIGRATE = ROOT / "scripts/modex-migrate"
IDS = json.loads((ROOT / "shared/ids.json").read_text(encoding="utf-8"))["themes"]
sys.path.insert(0, str(ROOT / "scripts"))
from importlib.machinery import SourceFileLoader  # noqa: E402

mt = SourceFileLoader("modex_theme", str(THEME)).load_module()
NIRI = shutil.which("niri")


def run(*cmd, env=None):
    e = dict(os.environ, MODEX_NO_GSETTINGS="1")
    e.update(env or {})
    return subprocess.run([str(c) for c in cmd], capture_output=True, text=True, env=e)


class ThemeFiles(unittest.TestCase):
    def test_ids_match_theme_files(self):
        files = {p.stem for p in (ROOT / "themes").glob("*.json")}
        self.assertEqual(len(IDS), len(set(IDS)))
        self.assertEqual(set(IDS), files)

    def test_schema_and_contrast(self):
        for i in IDS:
            t = mt.load_theme(i)
            base = "#808080"  # glass assumes a mid-tone wallpaper
            for s in ("surface", "surfaceAlt"):
                bg = mt.flatten(t[s], base)
                for k in ("text", "muted", "accent", "good", "warn", "bad"):
                    fg = mt.flatten(t[k], bg)
                    self.assertGreaterEqual(mt.contrast(fg, bg), 4.5, f"{i} {s}/{k}")

    def test_apply_all_out(self):
        with tempfile.TemporaryDirectory() as d:
            for i in IDS:
                r = run(THEME, "apply", i, "--out", Path(d) / i)
                self.assertEqual(r.returncode, 0, r.stderr)
                for f in ("theme.json", "niri.kdl", "alacritty.toml", "rofi.rasi", "gtk.css"):
                    self.assertTrue((Path(d) / i / f).is_file())
                self.assertEqual(json.loads((Path(d) / i / "theme.json").read_text())["id"], i)

    def test_layer_rule_for_every_theme(self):
        with tempfile.TemporaryDirectory() as d:
            for i in IDS:
                self.assertEqual(run(THEME, "apply", i, "--out", Path(d) / i).returncode, 0)
                kdl = (Path(d) / i / "niri.kdl").read_text()
                self.assertNotIn("blur true", kdl, i)
                self.assertNotIn("modex-notch", kdl, i)
                self.assertIn('match namespace="^modex-(bar|island|dock|panel)"', kdl, i)
                self.assertIn("background-effect { xray false; }", kdl, i)
                self.assertEqual(kdl.count("layer-rule"), 1, i)

    def test_niri_follows_shell_look(self):
        with tempfile.TemporaryDirectory() as d:
            cfg = Path(d) / "cfg"
            cfg.mkdir()
            (cfg / "shell.json").write_text(json.dumps({"shape": "rectangle", "borderWidth": 4, "material": "bevel"}))
            self.assertEqual(run(THEME, "apply", "retro-blue", "--out", Path(d) / "o", env={"MODEX_CONFIG_DIR": str(cfg)}).returncode, 0)
            kdl = (Path(d) / "o" / "niri.kdl").read_text()
            self.assertIn("width 4", kdl)
            self.assertIn("geometry-corner-radius 0", kdl)
            (cfg / "shell.json").write_text(json.dumps({"shape": "round", "borderWidth": 99, "material": "platinum"}))
            self.assertEqual(run(THEME, "apply", "retro-platinum", "--out", Path(d) / "p", env={"MODEX_CONFIG_DIR": str(cfg)}).returncode, 0)
            kdl = (Path(d) / "p" / "niri.kdl").read_text()
            self.assertIn("width 3", kdl)          # invalid width falls back to the material default
            self.assertIn("geometry-corner-radius 16", kdl)

    def test_unknown_id_and_bad_theme_leave_state(self):
        with tempfile.TemporaryDirectory() as d:
            out = Path(d) / "o"
            self.assertEqual(run(THEME, "apply", "obsidian", "--out", out).returncode, 0)
            before = {p.name: p.read_bytes() for p in out.iterdir() if p.is_file()}
            self.assertNotEqual(run(THEME, "apply", "apple", "--out", out).returncode, 0)
            bad = Path(d) / "themes"
            bad.mkdir()
            t = json.loads((ROOT / "themes/paper.json").read_text())
            t["radius"] = "x"
            (bad / "paper.json").write_text(json.dumps(t))
            r = run(THEME, "apply", "paper", "--out", out, env={"MODEX_THEMES_DIR": str(bad)})
            self.assertNotEqual(r.returncode, 0)
            self.assertEqual(before, {p.name: p.read_bytes() for p in out.iterdir() if p.is_file()})

    def test_dry_run_writes_nothing(self):
        with tempfile.TemporaryDirectory() as d:
            r = run(THEME, "apply", "sand", "--dry-run", "--out", Path(d) / "o")
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertFalse((Path(d) / "o").exists())

    def test_gtk_idempotent_symlink_backup(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            (d / "real").mkdir()
            (d / "out/gtk-3.0").mkdir(parents=True)
            orig = b"a { color: red }\r\n/* mine */"
            (d / "real/g.css").write_bytes(orig)
            os.symlink("../../real/g.css", d / "out/gtk-3.0/gtk.css")
            for _ in range(3):
                self.assertEqual(run(THEME, "apply", "paper", "--out", d / "out").returncode, 0)
            self.assertTrue((d / "out/gtk-3.0/gtk.css").is_symlink())
            data = (d / "real/g.css").read_bytes()
            self.assertEqual(data.count(b"modex:begin"), 1)
            self.assertTrue(data.endswith(orig))
            self.assertEqual((d / "real/g.css.modex-backup-orig").read_bytes(), orig)

    def test_state_symlink_target_not_clobbered(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            (d / "keep.kdl").write_text("keep")
            (d / "o").mkdir()
            os.symlink(d / "keep.kdl", d / "o/niri.kdl")
            self.assertEqual(run(THEME, "apply", "obsidian", "--out", d / "o").returncode, 0)
            self.assertEqual((d / "keep.kdl").read_text(), "keep")

    def test_current_shell_niri_follows_its_rest_setting(self):
        with tempfile.TemporaryDirectory() as d:
            cfg = Path(d) / "cfg"
            cfg.mkdir()
            for rest, strut in (("hidden", -10), ("minimal", 0), ("line", 0)):
                (cfg / "shell.json").write_text(json.dumps({"shell": "current", "current": {"rest": rest}}))
                self.assertEqual(run(THEME, "apply", "glass", "--out", Path(d) / rest, env={"MODEX_CONFIG_DIR": str(cfg)}).returncode, 0)
                kdl = (Path(d) / rest / "niri.kdl").read_text()
                self.assertIn("gaps 10", kdl)
                self.assertIn(f"struts {{ left {strut}; right {strut}; top {strut}; bottom {strut}; }}", kdl)
                self.assertIn("border { off; }", kdl)


@unittest.skipUnless(NIRI, "niri not installed")
class Config(unittest.TestCase):
    def assemble(self, d: Path) -> Path:
        n = d / "niri"
        n.mkdir()
        shutil.copy(ROOT / "config/niri/config.kdl", n / "config.kdl")
        os.symlink(ROOT / "config/niri", n / "modex")
        return n

    def test_full_config_validates_for_every_theme(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            n = self.assemble(d)
            for i in IDS:
                self.assertEqual(run(THEME, "apply", i, "--out", d / i).returncode, 0)
                if (n / "theme.kdl").is_symlink():
                    (n / "theme.kdl").unlink()
                os.symlink(d / i / "niri.kdl", n / "theme.kdl")
                r = run(NIRI, "validate", "-c", n / "config.kdl")
                self.assertEqual(r.returncode, 0, f"{i}: {r.stderr}")

    def test_no_duplicate_binds_no_bare_escape(self):
        keys = []
        for f in ("config.kdl", "modex-shell.kdl"):
            for line in (ROOT / "config/niri" / f).read_text().splitlines():
                m = re.match(r"^\s+([A-Za-z0-9_+]+)\s*(?:[a-z-]+=\S+\s*)*(?:hotkey-overlay-title=.*)?\{", line)
                if m and not line.lstrip().startswith("//"):
                    parts = m.group(1).replace("Super", "Mod").split("+")
                    keys.append("+".join(sorted(parts[:-1])) + "+" + parts[-1])
        self.assertGreater(len(keys), 100)
        dups = {k for k in keys if keys.count(k) > 1}
        self.assertEqual(dups, set())
        self.assertNotIn("+Escape", ["+" + k.split("+")[-1] for k in keys if k.startswith("+")])


@unittest.skipUnless(NIRI, "niri not installed")
class Migrate(unittest.TestCase):
    def env(self, d: Path):
        (d / "cfg/modex").mkdir(parents=True)
        (d / "niri").mkdir()
        shutil.copy(ROOT / "config/niri/config.kdl", d / "niri/config.kdl")
        os.symlink(ROOT / "config/niri", d / "niri/modex")
        (d / "old.kdl").write_text("// old theme\n")
        os.symlink(d / "old.kdl", d / "niri/theme.kdl")
        (d / "cfg/modex/shell.json").write_text('{"theme": "oled"}')
        return {"HOME": str(d / "home"), "MODEX_STATE_DIR": str(d / "state"), "MODEX_CONFIG_DIR": str(d / "cfg/modex"),
                "MODEX_NIRI_DIR": str(d / "niri"), "MODEX_BACKUP_ROOT": str(d / "bk")}

    def test_migrate_idempotent_and_rollback(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            env = self.env(d)
            r = run(MIGRATE, "--dry-run", env=env)
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertFalse((d / "state").exists())
            self.assertFalse((d / "bk").exists())
            for _ in range(2):
                r = run(MIGRATE, env=env)
                self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            self.assertEqual(os.readlink(d / "niri/theme.kdl"), str(d / "state/niri.kdl"))
            self.assertEqual(json.loads((d / "state/theme.json").read_text())["id"], "midnight")
            bk = sorted((d / "bk").iterdir())[0]
            self.assertEqual(run(MIGRATE, "--rollback", bk, env=env).returncode, 0)
            self.assertEqual(os.readlink(d / "niri/theme.kdl"), str(d / "old.kdl"))
            self.assertFalse((d / "state/niri.kdl").exists())

    def test_failed_validation_rolls_back(self):
        with tempfile.TemporaryDirectory() as d:
            d = Path(d)
            env = self.env(d)
            (d / "niri/config.kdl").write_text('include "theme.kdl"\nthis is { not valid\n')
            r = run(MIGRATE, env=env)
            self.assertNotEqual(r.returncode, 0)
            self.assertEqual(os.readlink(d / "niri/theme.kdl"), str(d / "old.kdl"))


class WallpaperPalette(unittest.TestCase):
    def test_missing_image_fails_cleanly(self):
        r = run(THEME, "wallpaper-palette", "--image", "/nonexistent/none.jpg")
        self.assertNotEqual(r.returncode, 0)
        self.assertEqual(r.stdout, "")

    def test_bad_usage(self):
        self.assertNotEqual(run(THEME, "wallpaper-palette", "--bogus", "x").returncode, 0)

    @unittest.skipUnless(shutil.which("matugen"), "matugen not installed")
    def test_palette_is_readable(self):
        with tempfile.TemporaryDirectory() as d:
            img = Path(d) / "w.ppm"
            img.write_bytes(b"P6 4 4 255\n" + bytes([40, 90, 160]) * 16)
            r = run(THEME, "wallpaper-palette", "--image", img)
            if r.returncode == 0:
                t = json.loads(r.stdout)
                self.assertGreaterEqual(mt.contrast(t["text"], t["surface"]), 4.5)


if __name__ == "__main__":
    unittest.main()
