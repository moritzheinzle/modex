"""Failing actions give short errors with the fix; shared session across models; launching apps. All processes are mocked."""
import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import contextlib
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "ai"))
import desktop_ctrl  # noqa: E402
import i18n  # noqa: E402
import modex_ai as ai  # noqa: E402
import widgets_tools as wt  # noqa: E402


def quiet(fn, *a, **kw):
    with contextlib.redirect_stdout(io.StringIO()):
        return fn(*a, **kw)


def proc_result(code=1, out="", err=""):
    return subprocess.CompletedProcess([], code, out, err)


class Errors(unittest.TestCase):
    def setUp(self):
        ai.set_runtime("en", {})
        self.addCleanup(ai.set_runtime, "en", {})

    def tool(self, name, args, result):
        """Run a tool with subprocess.run (shared by both run_cmd helpers) answering `result`."""
        side = {"side_effect": result} if isinstance(result, BaseException) else {"return_value": result}
        with mock.patch.object(subprocess, "run", **side), \
                mock.patch.object(ai.shutil, "which", side_effect=lambda x: None if x == "brightnessctl" else f"/usr/bin/{x}"):
            return quiet(ai.execute_tool, name, args)[0]

    def check(self, name, args, result, *needles):
        res = self.tool(name, args, result)
        self.assertFalse(res["ok"], (name, res))
        for n in needles:
            self.assertIn(n, res["error"], name)
        self.assertLess(len(res["error"]), 250)

    def test_missing_programs(self):
        gone = FileNotFoundError(2, "No such file or directory")
        self.check("set_volume", {"percent": 5}, gone, "wpctl is not installed", "sudo pacman -S wireplumber")
        self.check("set_wifi", {"enabled": True}, gone, "sudo pacman -S networkmanager")
        self.check("set_bluetooth", {"enabled": True}, gone, "sudo pacman -S bluez-utils")
        self.check("focus_window", {"query": "x"}, gone, "sudo pacman -S niri")
        ai.set_runtime("de", {})
        self.check("toggle_mute", {}, gone, "nicht installiert", "sudo pacman -S wireplumber")

    def test_service_and_permission_problems(self):
        self.check("set_volume", {"percent": 5}, proc_result(err="Could not connect to PipeWire"), "restart pipewire")
        self.check("set_wifi", {"enabled": True}, proc_result(err="Error: NetworkManager is not running."), "enable --now NetworkManager")
        self.check("set_wifi", {"enabled": True}, proc_result(err="Error: not authorized"), "usermod -aG network")
        self.check("set_bluetooth", {"enabled": True}, proc_result(0, out="No default controller available"), "rfkill list")
        self.check("set_bluetooth", {"enabled": True}, proc_result(out="Failed to set power on: org.bluez.Error.Blocked"), "rfkill unblock")
        self.check("set_bluetooth", {"enabled": True}, subprocess.TimeoutExpired("bluetoothctl", 5), "enable --now bluetooth")
        self.check("media_control", {"action": "next"}, proc_result(err="No players found"), "No media player")
        self.check("window_action", {"action": "fullscreen", "query": "a"}, proc_result(err="error connecting to the niri socket"), "niri is not reachable")
        self.check("set_brightness", {"percent": 40}, proc_result(err="modex-ctl: no backlight found in /sys/class/backlight"), "backlight")
        self.check("set_brightness", {"percent": 40}, proc_result(err="modex-ctl: could not set brightness"), "brightnessctl")
        self.check("clipboard_read", {}, proc_result(err="Nothing is copied"), "clipboard holds no text")

    def test_media_status_without_player_is_not_a_failure(self):
        res = self.tool("media_control", {"action": "status"}, proc_result(err="No players found"))
        self.assertEqual((res["ok"], res["status"]), (True, "Stopped"))

    def test_ydotool_daemon_failure_names_the_fix(self):
        with mock.patch.object(desktop_ctrl, "detect_input_backend", return_value="ydotool"), \
                mock.patch.object(desktop_ctrl, "_clamp_coords", return_value=(1, 1, 10, 10)), \
                mock.patch.object(desktop_ctrl.shutil, "which", return_value="/usr/bin/ydotool"), \
                mock.patch.object(desktop_ctrl, "run_cmd", return_value=(False, "ydotool failed: failed to connect socket")):
            res = desktop_ctrl.mouse_move(1, 1)
        self.assertIn("modex-ctl fix-ydotool", res["error"])

    def test_failed_drag_releases_the_button(self):
        with mock.patch.object(desktop_ctrl, "detect_input_backend", return_value="ydotool"), \
                mock.patch.object(desktop_ctrl, "_clamp_coords", return_value=(1, 1, 10, 10)), \
                mock.patch.object(desktop_ctrl, "_run_ydotool", side_effect=[(True, ""), (True, ""), (False, "x"), (True, "")]) as run:
            self.assertFalse(desktop_ctrl.mouse_drag(1, 1, 2, 2)["ok"])
        self.assertEqual(run.call_args.args[0], ["ydotool", "click", "0x80"])

    def test_drag_button_is_validated(self):
        with mock.patch.object(desktop_ctrl, "detect_input_backend", return_value="dotool"), mock.patch.object(desktop_ctrl, "run_cmd") as run:
            self.assertFalse(desktop_ctrl.mouse_drag(1, 1, 2, 2, button="left\nkey enter")["ok"])
        run.assert_not_called()

    def test_whatsapp_that_did_nothing_is_a_failure(self):
        with mock.patch.object(wt, "clipboard_write", return_value={"ok": False, "error": "no wl-copy"}), \
                mock.patch.object(ai, "spawn_detached", return_value=(False, "no xdg-open")), mock.patch.object(ai, "niri_json", return_value=[]):
            res = quiet(ai.execute_tool, "compose_whatsapp", {"recipient": "Anna", "message": "hi"})[0]
        self.assertEqual((res["ok"], res["error"]), (False, "no wl-copy"))

    def test_clipboard_write_does_not_capture_wl_copy(self):
        with mock.patch.object(subprocess, "run", return_value=proc_result(0, None, None)) as run, \
                mock.patch.object(wt.shutil, "which", return_value="/usr/bin/wl-copy"):
            self.assertTrue(wt.clipboard_write("x")["ok"])
        self.assertEqual((run.call_args.kwargs["stdout"], run.call_args.kwargs["stderr"]), (subprocess.DEVNULL, subprocess.DEVNULL))

    def test_model_is_told_to_relay_errors(self):
        self.assertIn("tell the user that problem and the fix", ai.build_system("en", {}, None, None))


class Launch(unittest.TestCase):
    def launch(self, entry, which=lambda x: x):
        with tempfile.TemporaryDirectory() as d:
            apps = Path(d) / "applications"
            apps.mkdir()
            (apps / "org.x.App.desktop").write_text("[Desktop Entry]\nType=Application\nName=App\n" + entry)
            with mock.patch.dict(os.environ, {"XDG_DATA_HOME": d, "XDG_DATA_DIRS": "/nonexistent"}), \
                    mock.patch.object(ai.shutil, "which", side_effect=which), mock.patch.object(ai, "run_cmd", return_value=(True, "")) as run:
                res = quiet(ai.execute_tool, "launch_app", {"app_name": "app"})[0]
        return res, run

    def test_flatpak_keeps_its_arguments(self):
        res, run = self.launch("Exec=/usr/bin/flatpak run --file-forwarding org.x.App @@u %U @@\n")
        self.assertTrue(res["ok"])
        self.assertEqual(run.call_args.args[0][5:], ["/usr/bin/flatpak", "run", "--file-forwarding", "org.x.App"])

    def test_terminal_app_runs_in_a_terminal(self):
        _, run = self.launch("Exec=htop\nTerminal=true\n")
        self.assertEqual(run.call_args.args[0][5:], ["alacritty", "-e", "htop"])

    def test_missing_program_is_reported(self):
        res, run = self.launch("Exec=gone\n", which=lambda x: None)
        self.assertIn("gone is missing", res["error"])
        run.assert_not_called()


class SharedSession(unittest.TestCase):
    def test_follow_up_keeps_context_when_the_model_changes(self):
        calls = []

        def create(**kw):
            calls.append(kw)
            return SimpleNamespace(id=f"i{len(calls)}", steps=[], output_text="ok")

        client = SimpleNamespace(interactions=SimpleNamespace(create=create))
        with tempfile.TemporaryDirectory() as d, mock.patch.dict(os.environ, {"MODEX_STATE_DIR": d, "GEMINI_API_KEY": "test-key"}), \
                mock.patch.object(ai, "run_cmd", return_value=(True, "")), \
                mock.patch.object(desktop_ctrl, "run_cmd", return_value=(False, "")):
            for prompt in ("tell me about otters", "/deep and why", "thanks, shorter"):
                quiet(ai.main, [prompt], client_factory=lambda k: client)
            self.assertEqual([c["model"] for c in calls], [ai.MODEL_FAST, ai.MODEL_BALANCED, ai.MODEL_FAST])
            self.assertEqual([c.get("previous_interaction_id") for c in calls], [None, "i1", "i2"])
            ai.save_session("old", ai.MODEL_FAST)
            with mock.patch.object(ai.time, "time", return_value=ai.time.time() + ai.SESSION_TTL_SEC + 1):
                self.assertIsNone(ai.load_session())


if __name__ == "__main__":
    unittest.main()
