import _isolate  # noqa: F401  (first import: scratch HOME)
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

CTL = Path(__file__).resolve().parents[1] / "scripts" / "modex-ctl"
RULE = 'KERNEL=="uinput", TAG+="uaccess", OPTIONS+="static_node=uinput"\n'


class FixYdotoolTest(unittest.TestCase):
    """Everything that could elevate is a fake on PATH; the fake elevators never run the real thing."""

    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.d = Path(t.name)
        self.bin = self.d / "bin"
        self.bin.mkdir()
        self.log = self.d / "log"
        self.dev = self.d / "uinput"
        self.dev.touch(mode=0o400)
        self.sock = self.d / "sock"
        self.sock.touch()
        self.fake("id", 'echo "${FAKE_UID:-1000}"')
        for n in ("ydotool", "systemctl", "modprobe"):
            self.fake(n, 'echo "%s $*" >> "$LOG"' % n)
        self.fake("udevadm", 'echo "udevadm $*" >> "$LOG"; chmod u+w "$MODEX_UINPUT"')
        # the "elevated" shell is the plain one, writing into the scratch rules folder with the fakes above
        for n in ("sudo", "pkexec"):
            self.fake(n, 'echo "elevate" >> "$LOG"; [ -z "${FAKE_DENY:-}" ] || exit 126; exec "$@"')

    def fake(self, name, body):
        f = self.bin / name
        f.write_text("#!/bin/sh\n" + body + "\n")
        f.chmod(0o755)

    def run_fix(self, **extra):
        env = dict(os.environ, PATH=f"{self.bin}:/usr/bin:/bin", LOG=str(self.log), MODEX_UINPUT=str(self.dev),
                   MODEX_UDEV_DIR=str(self.d / "rules.d"), YDOTOOL_SOCKET=str(self.sock), **extra)
        r = subprocess.run([str(CTL), "fix-ydotool"], env=env, capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=30)
        return r, self.log.read_text() if self.log.exists() else ""

    def test_root_is_refused(self):
        r, log = self.run_fix(FAKE_UID="0", SUDO_USER="someone")
        self.assertEqual(r.returncode, 1)
        self.assertIn("normal user", r.stderr)
        self.assertEqual(log, "")

    def test_installs_the_rule_once_then_restarts(self):
        r, log = self.run_fix()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual((self.d / "rules.d" / "70-uinput-uaccess.rules").read_text(), RULE)
        self.assertIn("udevadm control --reload-rules", log)
        self.assertIn("systemctl --user restart ydotool", log)
        self.log.unlink()
        r, log = self.run_fix()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertNotIn("elevate", log)

    def test_refused_password_changes_nothing(self):
        r, log = self.run_fix(FAKE_DENY="1")
        self.assertEqual(r.returncode, 1)
        self.assertIn("could not install", r.stderr)
        self.assertEqual(log.count("elevate"), 1)
        self.assertNotIn("systemctl", log)
        self.assertFalse((self.d / "rules.d").exists())


if __name__ == "__main__":
    unittest.main()
