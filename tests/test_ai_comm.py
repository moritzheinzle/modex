"""Tests for communication, calendar, and computer-use upgrades in Modex AI."""

from __future__ import annotations

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import os
import sys
import tempfile
import unittest
from datetime import date
from pathlib import Path
from unittest import mock

AI_DIR = Path(__file__).resolve().parent.parent / "ai"
if str(AI_DIR) not in sys.path:
    sys.path.insert(0, str(AI_DIR))

import comm_tools
import desktop_ctrl
import modex_ai as ai


class WhatsAppTests(unittest.TestCase):
    def test_phone_url_and_encoding(self):
        d = comm_tools.build_whatsapp_draft("Anna", "Bin in 10 Min da! 😊", phone="+43 660 123-4567")
        self.assertTrue(d["ok"])
        self.assertEqual(d["phone"], "436601234567")
        self.assertTrue(d["url"].startswith("https://web.whatsapp.com/send?phone=436601234567&text="))
        self.assertIn("Bin%20in%2010%20Min%20da", d["url"])

    def test_name_only_opens_whatsapp_web(self):
        d = comm_tools.build_whatsapp_draft("Anna", "Hello there")
        self.assertTrue(d["ok"])
        self.assertIsNone(d["phone"])
        self.assertEqual(d["url"], "https://web.whatsapp.com/")

    def test_invalid_inputs_rejected(self):
        self.assertFalse(comm_tools.build_whatsapp_draft("Anna", "hi", phone="123")["ok"])
        self.assertFalse(comm_tools.build_whatsapp_draft("", "hi")["ok"])
        self.assertFalse(comm_tools.build_whatsapp_draft("Anna", "")["ok"])


class EmailTests(unittest.TestCase):
    def test_valid_email_draft(self):
        d = comm_tools.build_email_draft(
            "anna@example.com, bob@example.org",
            "Meeting tomorrow",
            "Hi Anna,\nLet's meet at 3pm.",
            cc="team@example.com",
        )
        self.assertTrue(d["ok"])
        self.assertEqual(d["to"], ["anna@example.com", "bob@example.org"])
        self.assertEqual(d["cc"], ["team@example.com"])
        self.assertTrue(d["mailto"].startswith("mailto:anna@example.com,bob@example.org?"))
        self.assertIn("subject=Meeting%20tomorrow", d["mailto"])
        self.assertIn("to='anna@example.com,bob@example.org'", d["thunderbird_compose"])
        self.assertIn("Let''s meet", d["thunderbird_compose"])

    def test_bad_email_rejected(self):
        for bad in ("not-an-email", "a@b.com; rm -rf /", "a@b.com\nBcc:evil@x.com", "<script>@x.com"):
            self.assertFalse(comm_tools.build_email_draft(bad, "Hi", "Body")["ok"], bad)


class CalendarTests(unittest.TestCase):
    def test_add_list_remove_and_ics(self):
        with tempfile.TemporaryDirectory() as td:
            sd = Path(td)
            ref = date(2026, 12, 1)

            r1 = comm_tools.calendar_event(
                "add", sd, title="Dentist", event_date="2026-12-01", start_time="14:30",
                duration_min=45, location="Main St 5", notes="Bring card", today=ref,
            )
            self.assertTrue(r1["ok"])
            r2 = comm_tools.calendar_event(
                "add", sd, title="Conference", event_date="2026-12-02", today=ref,
            )
            self.assertTrue(r2["ok"])
            r3 = comm_tools.calendar_event(
                "add", sd, title="Far future", event_date="2027-01-15", today=ref,
            )
            self.assertTrue(r3["ok"])

            # List today / week / all
            lst_today = comm_tools.calendar_event("list", sd, range_name="today", today=ref)
            self.assertEqual([e["title"] for e in lst_today["events"]], ["Dentist"])
            lst_week = comm_tools.calendar_event("list", sd, range_name="week", today=ref)
            self.assertEqual([e["title"] for e in lst_week["events"]], ["Dentist", "Conference"])
            lst_all = comm_tools.calendar_event("list", sd, range_name="all", today=ref)
            self.assertEqual(lst_all["total"], 3)

            # Upcoming context
            ctx = comm_tools.upcoming_calendar_context(sd, today=ref)
            self.assertEqual(len(ctx), 2)
            self.assertEqual(ctx[0]["time"], "14:30")
            self.assertEqual(ctx[1]["time"], "all-day")

            # ICS generation (timed and all-day)
            ics1 = comm_tools.write_ics_file(r1["event"], sd).read_text(encoding="utf-8")
            self.assertIn("DTSTART:20261201T143000", ics1)
            self.assertIn("DTEND:20261201T151500", ics1)
            self.assertIn("SUMMARY:Dentist", ics1)
            self.assertIn("LOCATION:Main St 5", ics1)

            ics2 = comm_tools.write_ics_file(r2["event"], sd).read_text(encoding="utf-8")
            self.assertIn("DTSTART;VALUE=DATE:20261202", ics2)
            self.assertIn("DTEND;VALUE=DATE:20261203", ics2)

            # Remove
            rem = comm_tools.calendar_event("remove", sd, query="dentist", today=ref)
            self.assertTrue(rem["ok"])
            self.assertEqual(rem["removed"], ["Dentist"])

    def test_invalid_date_or_time(self):
        with tempfile.TemporaryDirectory() as td:
            sd = Path(td)
            self.assertFalse(comm_tools.calendar_event("add", sd, title="X", event_date="2026-02-30")["ok"])
            self.assertFalse(comm_tools.calendar_event("add", sd, title="X", event_date="2026-12-01", start_time="25:00")["ok"])


class ComputerUseTests(unittest.TestCase):
    def test_comm_and_everyday_requests_are_not_gui(self):
        for p in (
            "write a whatsapp message to Anna", "schreib Anna auf WhatsApp dass ich später komme",
            "send an email to bob@example.com", "check my mail", "reply to the telegram message", "what's on my calendar",
            "trag morgen um 15 Uhr einen Termin in den Kalender ein", "lock screen", "lock the screen", "sperr den Bildschirm",
            "take a screenshot", "mach einen Screenshot", "turn on the screen", "set screen brightness to 40",
            "Bildschirmhelligkeit auf 50", "close this window", "make firefox fullscreen", "what type of file is a pdf",
            "drück mir die Daumen", "gib mir einen Tipp", "what is a good mouse", "look at my calendar", "schau in meine Mails",
        ):
            self.assertFalse(ai.wants_gui(p), p)
            self.assertEqual(ai.route_model(p)[0], ai.MODEL_FAST, p)

    def test_screen_reading_and_control_are_gui(self):
        for p in (
            "click the save button", "double-click the icon", "what's on my screen", "what is on the screen right now",
            "look at my screen and explain the error", "read this dialog", "what does this window say", "what do you see",
            "move the mouse to the top left", "scroll down", "press enter", "press ctrl+s", "hit the OK button",
            "type hello world", "open firefox and type github.com", "fill in this form",
            "klicke auf Speichern", "doppelklick auf das Symbol", "was ist auf meinem Bildschirm", "schau auf meinen bildschirm",
            "lies mir das Fenster vor", "was steht da", "bewege die Maus nach links", "scrolle nach unten", "drück Enter",
            "drücke auf OK", "tippe Hallo", "schreib das ins Suchfeld",
        ):
            self.assertTrue(ai.wants_gui(p), p)
            self.assertEqual(ai.route_model(p)[0], ai.MODEL_BALANCED, p)

    def test_gui_tools_only_for_gui_requests(self):
        core = {t["name"] for t in ai.tool_schemas(False)}
        self.assertTrue({"compose_email", "compose_whatsapp", "calendar_event", "take_screenshot"} <= core)
        self.assertFalse(core & ai.GUI_TOOLS)
        self.assertEqual({t["name"] for t in ai.tool_schemas(True)} - core, ai.GUI_TOOLS)

    def test_wtype_press_keys_and_paste_mode(self):
        calls: list[list[str]] = []

        def fake_run(cmd, timeout=5.0, stdin_text=None):
            calls.append(cmd)
            return True, ""

        with mock.patch.object(desktop_ctrl, "run_cmd", side_effect=fake_run), \
             mock.patch.object(desktop_ctrl, "detect_input_backend", return_value=None), \
             mock.patch.object(desktop_ctrl.shutil, "which", side_effect=lambda x: f"/usr/bin/{x}" if x in ("wtype", "wl-copy") else None):
            res = desktop_ctrl.type_text("Grüße aus Wien!", paste=True, press_enter=True)
            self.assertTrue(res["ok"])
            self.assertTrue(res["pasted"])
            self.assertEqual(calls[0], ["wl-copy", "--"])
            self.assertEqual(calls[1], ["wtype", "-M", "ctrl", "-k", "v", "-m", "ctrl"])
            self.assertEqual(calls[2], ["wtype", "-k", "Return"])

    def test_terminal_guard_blocks_paste(self):
        with mock.patch.object(desktop_ctrl.shutil, "which", return_value="/usr/bin/wtype"):
            res = desktop_ctrl.type_text("rm -rf /", pre_check=lambda: "blocked in terminal", paste=True)
            self.assertFalse(res["ok"])
            self.assertIn("blocked", res["error"])

    def test_wait_clamped(self):
        with mock.patch.object(ai.time, "sleep") as sl, mock.patch.object(ai, "emit"):
            res = ai.tool_wait({"seconds": 99})
            self.assertTrue(res["ok"])
            self.assertEqual(res["waited"], 5.0)
            sl.assert_called_once_with(5.0)

    def test_find_ydotool_socket_permission_checks_and_env(self):
        with tempfile.TemporaryDirectory() as td:
            sock = Path(td) / ".ydotool_socket"
            sock.touch()
            with mock.patch.dict(os.environ, {"YDOTOOL_SOCKET": str(sock)}, clear=False), \
                 mock.patch.object(desktop_ctrl.os, "getuid", return_value=99999):
                sock.chmod(0o400)  # read-only -> not usable
                if os.geteuid() != 0:
                    self.assertIsNone(desktop_ctrl._find_ydotool_socket())
                sock.chmod(0o200)  # write-only -> not usable
                if os.geteuid() != 0:
                    self.assertIsNone(desktop_ctrl._find_ydotool_socket())
                sock.chmod(0o600)  # read + write -> usable
                self.assertEqual(desktop_ctrl._find_ydotool_socket(), str(sock))

                with mock.patch.object(desktop_ctrl, "get_focused_output_geometry", return_value={"width": 1000, "height": 800, "scale": 1.0, "name": ""}), \
                     mock.patch.object(desktop_ctrl, "run_cmd", return_value=(True, "")) as rc, \
                     mock.patch.object(desktop_ctrl.shutil, "which", side_effect=lambda x: "/usr/bin/ydotool" if x == "ydotool" else None):
                    res = desktop_ctrl.mouse_move(10, 20)
                self.assertTrue(res["ok"])
                self.assertEqual(rc.call_args.args[0], ["ydotool", "mousemove", "--absolute", "-x", "10", "-y", "20"])
                self.assertEqual(rc.call_args.kwargs["env"]["YDOTOOL_SOCKET"], str(sock))

        # Verify fallback order & os.access(R_OK | W_OK) check
        with mock.patch.dict(os.environ, {"YDOTOOL_SOCKET": "/bad/sock"}, clear=False), \
             mock.patch.object(desktop_ctrl.os, "getuid", return_value=1234), \
             mock.patch.object(desktop_ctrl.os.path, "isdir", return_value=False), \
             mock.patch.object(
                 desktop_ctrl.os,
                 "access",
                 side_effect=lambda p, m: p == "/tmp/.ydotool_socket" and m == (os.R_OK | os.W_OK),
             ):
            self.assertEqual(desktop_ctrl._find_ydotool_socket(), "/tmp/.ydotool_socket")

    def test_detect_keyboard_backend_and_extended_context(self):
        with mock.patch.object(desktop_ctrl, "detect_input_backend", return_value=None), \
             mock.patch.object(desktop_ctrl.shutil, "which", side_effect=lambda x: "/usr/bin/wtype" if x == "wtype" else None):
            self.assertEqual(desktop_ctrl.detect_keyboard_backend(), "wtype")
            with mock.patch.object(desktop_ctrl, "niri_json", return_value=[]):
                ctx = desktop_ctrl.get_extended_context()
            self.assertEqual(ctx["input_backend"], "wtype")

        with mock.patch.object(desktop_ctrl, "detect_input_backend", return_value="ydotool"), \
             mock.patch.object(desktop_ctrl.shutil, "which", return_value=None):
            self.assertEqual(desktop_ctrl.detect_keyboard_backend(), "ydotool")

        with mock.patch.object(desktop_ctrl, "detect_input_backend", return_value="dotool"), \
             mock.patch.object(desktop_ctrl.shutil, "which", return_value=None):
            self.assertEqual(desktop_ctrl.detect_keyboard_backend(), "dotool")

        with mock.patch.object(desktop_ctrl, "detect_input_backend", return_value=None), \
             mock.patch.object(desktop_ctrl.shutil, "which", return_value=None):
            self.assertIsNone(desktop_ctrl.detect_keyboard_backend())
            with mock.patch.object(desktop_ctrl, "niri_json", return_value=[]):
                ctx = desktop_ctrl.get_extended_context()
            self.assertEqual(ctx["input_backend"], "none")

    def test_ydotool_permission_error_hint(self):
        with mock.patch.object(desktop_ctrl.shutil, "which", side_effect=lambda x: "/usr/bin/ydotool" if x == "ydotool" else None), \
             mock.patch.object(desktop_ctrl, "_find_ydotool_socket", return_value=None), \
             mock.patch.object(desktop_ctrl.os, "access", return_value=False), \
             mock.patch.object(desktop_ctrl, "run_cmd") as rc:
            self.assertIsNone(desktop_ctrl.detect_input_backend())
            rc.assert_not_called()
            res = desktop_ctrl.mouse_click(10, 20)
            self.assertFalse(res["ok"])
            self.assertIn("/dev/uinput permission", res["error"])
            self.assertIn("modex-ctl fix-ydotool", res["error"])
            with mock.patch.object(desktop_ctrl.i18n, "LANG", "de"):
                german = desktop_ctrl.mouse_click(10, 20)["error"]
            self.assertIn("Berechtigung", german)
            self.assertIn("modex-ctl fix-ydotool", german)

        with mock.patch.object(desktop_ctrl.shutil, "which", return_value=None):
            self.assertIn("sudo pacman -S ydotool", desktop_ctrl._ydotool_error_hint())

    def test_ydotool_autostart_when_uinput_writable(self):
        with mock.patch.object(desktop_ctrl, "_ydotool_autostart_attempted", False), \
             mock.patch.object(desktop_ctrl.shutil, "which", side_effect=lambda x: "/usr/bin/ydotool" if x == "ydotool" else None), \
             mock.patch.object(desktop_ctrl.os, "access", side_effect=lambda p, m: p == "/dev/uinput" and m == os.W_OK), \
             mock.patch.object(desktop_ctrl, "_find_ydotool_socket", side_effect=[None, "/run/user/1000/.ydotool_socket"]), \
             mock.patch.object(desktop_ctrl, "run_cmd", return_value=(True, "")) as rc, \
             mock.patch.object(desktop_ctrl.time, "sleep") as sl:
            self.assertEqual(desktop_ctrl.detect_input_backend(), "ydotool")
            rc.assert_called_once_with(["systemctl", "--user", "start", "ydotool"], timeout=2.0)
            sl.assert_called_once_with(0.25)

    def test_ydotool_autostart_only_once_per_process_and_daemon_hint(self):
        with mock.patch.object(desktop_ctrl, "_ydotool_autostart_attempted", False), \
             mock.patch.object(desktop_ctrl.shutil, "which", side_effect=lambda x: "/usr/bin/ydotool" if x == "ydotool" else None), \
             mock.patch.object(desktop_ctrl.os, "access", side_effect=lambda p, m: p == "/dev/uinput" and m == os.W_OK), \
             mock.patch.object(desktop_ctrl, "_find_ydotool_socket", return_value=None), \
             mock.patch.object(desktop_ctrl, "run_cmd", return_value=(True, "")) as rc, \
             mock.patch.object(desktop_ctrl.time, "sleep") as sl:
            self.assertIsNone(desktop_ctrl.detect_input_backend())
            self.assertIsNone(desktop_ctrl.detect_input_backend())
            rc.assert_called_once_with(["systemctl", "--user", "start", "ydotool"], timeout=2.0)
            sl.assert_called_once_with(0.25)
            hint = desktop_ctrl._ydotool_error_hint()
            self.assertIn("modex-ctl fix-ydotool", hint)
            self.assertIn("socket", hint)

        # Falls back to dotool if ydotoold socket still unavailable
        with mock.patch.object(desktop_ctrl, "_ydotool_autostart_attempted", True), \
             mock.patch.object(desktop_ctrl.shutil, "which", side_effect=lambda x: f"/usr/bin/{x}" if x in ("ydotool", "dotool") else None), \
             mock.patch.object(desktop_ctrl.os, "access", side_effect=lambda p, m: p == "/dev/uinput" and m == os.W_OK), \
             mock.patch.object(desktop_ctrl, "_find_ydotool_socket", return_value=None):
            self.assertEqual(desktop_ctrl.detect_input_backend(), "dotool")


if __name__ == "__main__":
    unittest.main()
