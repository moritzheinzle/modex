"""The assistant may look things up in the background; anything that could change or leak something may not."""
import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "ai"))
import fastpath  # noqa: E402
import modex_ai as ai  # noqa: E402
import widgets_tools as w  # noqa: E402

SAFE = ["ls --version", "git --version 2>/dev/null", "pacman -Q bash 2>&1", "pacman -Q bash && uname -r", "pacman -Qi bash | grep Version",
        "pacman -Q nope || pacman -Qs bash", "systemctl --failed", "journalctl -b -p err -n 20 --no-pager", "journalctl --since today -n 5",
        "nmcli dev status", "timedatectl", "ps aux | sort -k3 -nr | head -5", "grep 'a;b' /tmp/x", "df -h; free -h"]
CONFIRM = ["ls & rm -rf ~/D", "ls; rm x", "ls && rm x", "true || rm x", "ls\nrm x", "journalctl --rotate", "journalctl --since today --rotate",
           "journalctl --vacuum-size=1", "journalctl --flush", "reboot --version", "sudo --version", "startx --version", "./x --version",
           "/tmp/x --version", "notinstalledprogram --version", "bash --version -c id", "nmcli con up x", "nmcli -s con show x", "nmcli radio wifi off",
           "nmcli dev wifi show-password", "bluetoothctl remove AA:BB:CC:DD:EE:FF", "wpctl set-volume x 1", "hostnamectl set-hostname x",
           "timedatectl set-time x", "hostname x", "flatpak uninstall x", "playerctl next", "pactl set-sink-mute 0 1", "powerprofilesctl set x",
           "yay -Syu", "ls 2>/tmp/x", "ls > /tmp/x", "ls 2>&1 >x", "ls; ; ls", "ls &&", "ls 'a", "xdg-settings set x y", "systemctl --failed stop x",
           "loginctl terminate-user x", "fwupdmgr update", "lsmod x", "ls 2>/dev/nullx", "cat ~/.ssh/id_rsa 2>/dev/null", "df -h; cat ~/.config/modex/ai.env"]


class Inspect(unittest.TestCase):
    def test_safe(self):
        for c in SAFE:
            self.assertEqual(w.classify_shell_command(c), "safe", c)

    def test_confirm(self):
        for c in CONFIRM:
            self.assertEqual(w.classify_shell_command(c), "confirm", c)

    def test_list_semantics_and_path(self):
        self.assertEqual(w.run_safe_shell("echo a && echo b")["stdout"], "a\nb")
        self.assertEqual(w.run_safe_shell("ls /nonexistent-x 2>/dev/null || echo c")["stdout"], "c")
        self.assertEqual(w.run_safe_shell("ls /nonexistent-x && echo c")["stdout"], "")
        with mock.patch.object(w.subprocess, "run", wraps=w.subprocess.run) as r:
            w.run_safe_shell("uname -r")
        env = r.call_args.kwargs["env"]
        self.assertEqual(env["PATH"], "/usr/bin:/bin")
        self.assertNotIn("WAYLAND_DISPLAY", env)

    def test_unknown_reading_command_hints_before_asking(self):
        with mock.patch.dict(ai._soft_refusals, {}, clear=True), mock.patch.object(ai, "emit") as emit:
            a = {"command": "somecmd --list", "reason": "x"}
            for _ in range(2):
                r = ai.tool_run_shell_command(dict(a))
                self.assertTrue(r["needs_confirmation"])
                self.assertNotIn("_halt", r)
            self.assertTrue(ai.tool_run_shell_command(dict(a))["_halt"])
            emit.assert_not_called()

    def test_changes_ask_at_once(self):
        for c in ("sudo pacman -Syu", "rm x", "ls; rm x", "pacman -S x", "systemctl restart x", "echo a > b", "git push", "chmod +x x"):
            with mock.patch.dict(ai._soft_refusals, {}, clear=True):
                self.assertTrue(ai.tool_run_shell_command({"command": c, "reason": "x"}).get("_halt"), c)

    def test_version_fast_path(self):
        fake = {"ok": True, "installed": True, "name": "okular", "version": "26.08.3"}
        for q, lang, want in (("which version of okular do i have", "en", "You have Okular 26.08.3."),
                              ("which version of Okular do I have?", "en", "You have Okular 26.08.3."),
                              ("what okular version is installed", "en", "You have Okular 26.08.3."),
                              ("okular version", "en", "You have Okular 26.08.3."),
                              ("welche version von okular habe ich", "de", "Du hast Okular 26.08.3."),
                              ("Welche Okular-Version habe ich?", "de", "Du hast Okular 26.08.3.")):
            with mock.patch.object(w, "package_info", return_value=fake) as pi:
                plan = fastpath.match(q, ai._vocab(), lambda n: False, lang)
                self.assertIsNotNone(plan, q)
                self.assertEqual(pi.call_args.args[0].lower(), "okular", q)
                self.assertEqual(plan.reply(plan.pre, lang), want)
        with mock.patch.object(w, "package_info", return_value={"ok": True, "installed": False, "name": "x"}):
            self.assertIsNone(fastpath.match("which version of x do i have", ai._vocab(), lambda n: False, "en"))


if __name__ == "__main__":
    unittest.main()
