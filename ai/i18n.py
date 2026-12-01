"""German/English detection, number formatting (decimal comma) and the few fixed strings."""

from __future__ import annotations

import re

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
    "weather_fail": ("Could not fetch weather.", "Wetter konnte nicht abgerufen werden."),
    "system_fail": ("Could not read system status.", "Systemstatus konnte nicht gelesen werden."),
    "focus": ("Toggled focus mode.", "Fokusmodus umgeschaltet."),
    "preset": ("Preset: {0}.", "Preset: {0}."),
    "temp_now": ("{0}: {1} °C, {2}.", "{0}: {1} °C, {2}."),
    "assumed": ("(assumed from your timezone)", "(aus deiner Zeitzone angenommen)"),
    "quota_day": ("Daily AI limit reached. It resets at midnight.", "Tageslimit der KI erreicht. Es wird um Mitternacht zurückgesetzt."),
    "quota_min": ("Slow down: AI limit reached. Try again in {0} s.", "Bitte langsamer: KI-Limit erreicht. Versuche es in {0} s erneut."),
    "offline": ("I can't reach the network right now.", "Ich komme gerade nicht ins Netz."),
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
    "compose_whatsapp": ("Preparing WhatsApp message", "WhatsApp-Nachricht wird vorbereitet"),
    "compose_email": ("Preparing email draft", "E-Mail-Entwurf wird vorbereitet"),
    "calendar_event": ("Updating calendar", "Kalender wird aktualisiert"),
    "wait": ("Waiting for app", "Warte auf App"),
}


def status_text(tool: str, lang: str) -> str | None:
    p = STATUS.get(tool)
    return None if p is None else (p[1] if lang == "de" else p[0])
