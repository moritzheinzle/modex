"""German/English detection, number formatting (decimal comma) and the few fixed strings."""

from __future__ import annotations

import os
import re

LANG = "en"  # language of the current request, for error texts raised deep inside tools


def set_lang(lang: str) -> None:
    global LANG
    LANG = "de" if lang == "de" else "en"


_DE_WORDS = frozenset("""
wetter wie wo was wann warum wer welche welcher welches ist sind bitte mir mich dir dich ich du uns kannst kann
mach mache stelle stell starte öffne oeffne schalte schließe schliesse zeige zeig lautstärke lautstaerke stumm
helligkeit arbeitsbereich nächster nächste nächstes naechster vorheriger titel lied rechne berechne akku
erinnere erinnerung minuten minute stunde stunden sekunden uhrzeit datum spät spaet heute morgen gestern und
nicht auf nach für fuer von dem den der die das ein eine einen im in aus mit zu zum zur suche finde datei dateien
merk merke vergiss aufgabe aufgaben fokus bildschirm klicke übersicht uebersicht wecker sag sage gib pfund
""".split())
_DE_CHARS = re.compile(r"[äöüßÄÖÜ]")
_EN_WORDS = frozenset("the what is how please open set show my me to of and for with in on weather timer remind".split())


def detect_lang(text: str) -> str:
    low = text.lower()
    words = re.findall(r"[a-zäöüß]+", low)
    de = sum(1 for w in words if w in _DE_WORDS)
    if _DE_CHARS.search(low):
        de += 2
    if re.search(r"\d,\d(?!\d{3}\b)", low):
        de += 1  # decimal comma
    en = sum(1 for w in words if w in _EN_WORDS)
    return "de" if de > en else "en"


def num(x: float | int, lang: str = "en", digits: int = 1) -> str:
    """Format a number: integers plain, others rounded; German gets a decimal comma."""
    if isinstance(x, float) and x.is_integer():
        x = int(x)
    s = str(x) if isinstance(x, int) else f"{x:.{digits}f}".rstrip("0").rstrip(".")
    return s.replace(".", ",") if lang == "de" else s


def parse_num(s: str) -> float:
    """'2,5' -> 2.5, '1.5' -> 1.5, '1.000,5' -> 1000.5, '1,000.5' -> 1000.5"""
    s = s.strip().replace(" ", "")
    if "," in s and "." in s:
        s = s.replace(".", "").replace(",", ".") if s.rfind(",") > s.rfind(".") else s.replace(",", "")
    elif "," in s:
        s = s.replace(",", ".")
    return float(s)


_STR: dict[str, tuple[str, str]] = {  # key: (en, de)
    "theme": ("Switched theme to {0}.", "Theme gewechselt: {0}."),
    "bar": ("Switched bar style to {0}.", "Leistenstil gewechselt: {0}."),
    "volume": ("Volume set to {0}%.", "Lautstärke auf {0} % gestellt."),
    "mute": ("Toggled audio mute.", "Stummschaltung umgeschaltet."),
    "brightness": ("Brightness set to {0}%.", "Helligkeit auf {0} % gestellt."),
    "workspace": ("Switched to workspace {0}.", "Arbeitsbereich {0} aktiv."),
    "overview": ("Toggled overview.", "Übersicht umgeschaltet."),
    "media": ("Media: {0}.", "Medien: {0}."),
    "timer": ("Timer '{0}' set for {1}.", "Timer '{0}' gestellt: {1}."),
    "reminder": ("I'll remind you in {1}: {0}", "Ich erinnere dich in {1}: {0}"),
    "launched": ("Launched {0}.", "{0} gestartet."),
    "opened": ("Opening {0}.", "Öffne {0}."),
    "rec_missing": ("pw-record is missing, so voice input does not work. Fix: sudo pacman -S pipewire",
                    "pw-record fehlt, die Spracheingabe geht daher nicht. Lösung: sudo pacman -S pipewire"),
    "rec_failed": ("Could not record. Check that PipeWire runs and a microphone is connected.",
                   "Aufnahme nicht möglich. Prüfe, ob PipeWire läuft und ein Mikrofon angeschlossen ist."),
    "rec_silent": ("I did not hear anything. Check the microphone.", "Ich habe nichts gehört. Prüfe das Mikrofon."),
    "transcribing": ("Transcribing", "Wird verschriftlicht"),
    "pick_failed": ("Could not open niri's screenshot tool.", "Das Screenshot-Werkzeug von niri ließ sich nicht öffnen."),
    "pick_large": ("That picture is too large.", "Das Bild ist zu groß."),
    "sel_missing": ("wl-paste is missing. Fix: sudo pacman -S wl-clipboard", "wl-paste fehlt. Lösung: sudo pacman -S wl-clipboard"),
    "sel_empty": ("Nothing is selected.", "Es ist nichts markiert."),
    "no_runtime": ("XDG_RUNTIME_DIR is not usable, so nothing was captured.",
                   "XDG_RUNTIME_DIR ist nicht nutzbar, es wurde nichts aufgenommen."),
    "input_bad": ("That file cannot be used. Please try again.", "Diese Datei kann nicht verwendet werden. Bitte erneut versuchen."),
    "input_size": ("That file is empty or too large.", "Die Datei ist leer oder zu groß."),
    "image_bad": ("That picture could not be read.", "Das Bild konnte nicht gelesen werden."),
    "weather_fail": ("Could not fetch weather.", "Wetter konnte nicht abgerufen werden."),
    "system_fail": ("Could not read system status.", "Systemstatus konnte nicht gelesen werden."),
    "focus": ("Toggled focus mode.", "Fokusmodus umgeschaltet."),
    "preset": ("Preset: {0}.", "Preset: {0}."),
    "temp_now": ("{0}: {1} °C, {2}.", "{0}: {1} °C, {2}."),
    "assumed": ("(assumed from your timezone)", "(aus deiner Zeitzone angenommen)"),
    "quota_day": ("Daily AI limit reached. It resets at midnight.", "Tageslimit der KI erreicht. Es wird um Mitternacht zurückgesetzt."),
    "quota_min": ("Slow down: AI limit reached. Try again in {0} s.", "Bitte langsamer: KI-Limit erreicht. Versuche es in {0} s erneut."),
    "offline": ("The online AI is unavailable: I can't reach the network right now.", "Die Online-KI ist nicht verfügbar: Ich komme gerade nicht ins Netz."),
    "no_cloud": ("That needs the online AI, which is not available: no GEMINI_API_KEY is set in ~/.config/modex/ai.env.",
                 "Dafür braucht es die Online-KI, die nicht verfügbar ist: In ~/.config/modex/ai.env ist kein GEMINI_API_KEY gesetzt."),
    "local_off": ("The local model is off: {0}.", "Das lokale Modell ist aus: {0}."),
    "local_down": ("The local model did not answer. Check it with modex-ctl doctor.",
                   "Das lokale Modell hat nicht geantwortet. Prüfe es mit modex-ctl doctor."),
    "no_key": ("No GEMINI_API_KEY set. Add GEMINI_API_KEY=... to ~/.config/modex/ai.env.",
               "Kein GEMINI_API_KEY gesetzt. Trage GEMINI_API_KEY=... in ~/.config/modex/ai.env ein."),
    "crash": ("Something went wrong in the assistant. Please try again.", "Im Assistenten ist etwas schiefgelaufen. Bitte versuche es erneut."),
    "stale": ("The earlier conversation expired. Please ask again.", "Das frühere Gespräch ist abgelaufen. Bitte frage erneut."),
    "maxhops": ("Stopped after the maximum number of tool steps.", "Nach der maximalen Anzahl an Werkzeugschritten gestoppt."),
    "declined": ("Okay, I did not run it.", "Okay, ich habe es nicht ausgeführt."),
}


def t(key: str, lang: str, *args: object) -> str:
    en, de = _STR[key]
    return (de if lang == "de" else en).format(*args)


STATUS: dict[str, tuple[str, str]] = {
    "get_weather": ("Looking up weather", "Wetter wird abgerufen"),
    "web_search": ("Searching the web", "Suche im Web"),
    "solve_math": ("Calculating", "Rechne"),
    "capture_screen": ("Looking at the screen", "Schaue auf den Bildschirm"),
    "find_files": ("Searching files", "Suche Dateien"),
    "read_page": ("Reading the page", "Lese die Seite"),
    "search_knowledge": ("Searching your files", "Suche in deinen Dateien"),
    "compose_whatsapp": ("Preparing WhatsApp message", "WhatsApp-Nachricht wird vorbereitet"),
    "compose_email": ("Preparing email draft", "E-Mail-Entwurf wird vorbereitet"),
    "calendar_event": ("Updating calendar", "Kalender wird aktualisiert"),
    "wait": ("Waiting for app", "Warte auf App"),
}


def status_text(tool: str, lang: str) -> str | None:
    p = STATUS.get(tool)
    return None if p is None else (p[1] if lang == "de" else p[0])


# ---------------------------------------------------------------- errors of actions: short, specific, with the fix

_ERR: dict[str, tuple[str, str]] = {  # key: (en, de)
    "missing": ("{0} is not installed. Fix: sudo pacman -S {1}", "{0} ist nicht installiert. Lösung: sudo pacman -S {1}"),
    "denied": ("No permission to run {0}.", "Keine Berechtigung, {0} auszuführen."),
    "timeout": ("{0} did not answer in time.", "{0} hat nicht rechtzeitig geantwortet."),
    "failed": ("{0} failed: {1}", "{0} ist fehlgeschlagen: {1}"),
    "niri_down": ("niri is not reachable, so windows and screenshots do not work. Check: niri msg version",
                  "niri ist nicht erreichbar, Fenster und Screenshots gehen daher nicht. Prüfen: niri msg version"),
    "no_audio": ("The audio service is not reachable. Fix: systemctl --user restart pipewire wireplumber",
                 "Der Audiodienst ist nicht erreichbar. Lösung: systemctl --user restart pipewire wireplumber"),
    "nm_down": ("NetworkManager is not running. Fix: sudo systemctl enable --now NetworkManager",
                "NetworkManager läuft nicht. Lösung: sudo systemctl enable --now NetworkManager"),
    "wifi_denied": ("No permission to switch Wi-Fi. Fix: sudo usermod -aG network $USER, then log in again.",
                    "Keine Berechtigung, WLAN zu schalten. Lösung: sudo usermod -aG network $USER, dann neu anmelden."),
    "bt_down": ("The Bluetooth service is not answering. Fix: sudo systemctl enable --now bluetooth",
                "Der Bluetooth-Dienst antwortet nicht. Lösung: sudo systemctl enable --now bluetooth"),
    "bt_none": ("No Bluetooth adapter found. Check: rfkill list, and systemctl status bluetooth",
                "Kein Bluetooth-Adapter gefunden. Prüfen: rfkill list und systemctl status bluetooth"),
    "bt_blocked": ("Bluetooth could not be switched; it may be blocked. Fix: rfkill unblock bluetooth",
                   "Bluetooth ließ sich nicht schalten, eventuell ist es blockiert. Lösung: rfkill unblock bluetooth"),
    "no_player": ("No media player is running. Start one first.", "Es läuft kein Medienplayer. Bitte zuerst einen starten."),
    "no_backlight": ("This screen has no controllable backlight; use the monitor's own buttons.",
                     "Dieser Bildschirm hat keine steuerbare Hintergrundbeleuchtung; nutze die Tasten am Monitor."),
    "brightness": ("Brightness could not be set. Fix: sudo pacman -S brightnessctl",
                   "Die Helligkeit ließ sich nicht setzen. Lösung: sudo pacman -S brightnessctl"),
    "clipboard_empty": ("The clipboard holds no text.", "Die Zwischenablage enthält keinen Text."),
    "ydotool_perm": ("ydotool lacks /dev/uinput permission, so mouse and keyboard control do not work. Fix: modex-ctl fix-ydotool",
                     "ydotool fehlt die Berechtigung für /dev/uinput, Maus- und Tastatursteuerung gehen daher nicht. Lösung: modex-ctl fix-ydotool"),
    "ydotool_socket": ("The ydotool service has no usable socket, so mouse and keyboard control do not work. Fix: modex-ctl fix-ydotool",
                       "Der ydotool-Dienst hat keinen nutzbaren Socket, Maus- und Tastatursteuerung gehen daher nicht. Lösung: modex-ctl fix-ydotool"),
    "no_input": ("ydotool is not installed, so mouse and keyboard control do not work. Fix: sudo pacman -S ydotool, then modex-ctl fix-ydotool",
                 "ydotool ist nicht installiert, Maus- und Tastatursteuerung gehen daher nicht. Lösung: sudo pacman -S ydotool, dann modex-ctl fix-ydotool"),
    "pillow": ("Pillow is missing, so the screen cannot be read. Fix: uv sync --project {0}",
               "Pillow fehlt, der Bildschirm kann nicht gelesen werden. Lösung: uv sync --project {0}"),
    "shot_missing": ("niri did not write the screenshot in time. Please try again.",
                     "niri hat den Screenshot nicht rechtzeitig gespeichert. Bitte erneut versuchen."),
    "app_broken": ("{0} cannot start: its program {1} is missing. Reinstall the app.",
                   "{0} kann nicht starten: Das Programm {1} fehlt. Installiere die App neu."),
    "no_terminal": ("{0} runs in a terminal, and alacritty is not installed. Fix: sudo pacman -S alacritty",
                    "{0} läuft im Terminal, aber alacritty ist nicht installiert. Lösung: sudo pacman -S alacritty"),
}

_PACKAGES = {"wpctl": "wireplumber", "nmcli": "networkmanager", "bluetoothctl": "bluez-utils", "wl-copy": "wl-clipboard",
             "wl-paste": "wl-clipboard", "xdg-open": "xdg-utils"}


def err(key: str, *args: object) -> str:
    en, de = _ERR[key]
    return (de if LANG == "de" else en).format(*args)


def cmd_error(argv: list[str], out: str) -> str:
    """Turn the raw output of a failed command into a message the user can act on."""
    prog = os.path.basename(argv[0]) if argv else "command"
    low = (out or "").lower()
    if "[errno 2]" in low:
        return err("missing", prog, _PACKAGES.get(prog, prog))
    if "[errno 13]" in low:
        return err("denied", prog)
    if prog == "bluetoothctl":
        if "timed out" in low:
            return err("bt_down")
        if "no default controller" in low:
            return err("bt_none")
        if "blocked" in low or "failed to set" in low:
            return err("bt_blocked")
    if "timed out after" in low:
        return err("timeout", prog)
    if prog == "niri" and ("socket" in low or "connect" in low):
        return err("niri_down")
    if prog == "wpctl" and "connect" in low:
        return err("no_audio")
    if prog == "nmcli":
        if "not running" in low:
            return err("nm_down")
        if "not authorized" in low or "insufficient privileges" in low:
            return err("wifi_denied")
    if prog == "playerctl" and ("no players" in low or "no player could" in low):
        return err("no_player")
    if prog == "wl-paste" and ("nothing is copied" in low or "no suitable type" in low or "clipboard content is not available" in low):
        return err("clipboard_empty")
    return err("failed", prog, (out or "").strip()[:160] or "?")
