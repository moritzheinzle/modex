"""Local fast path: German and English commands that never need a model. Pure parsing, no side effects.

match() returns a Plan (tool + args + how to word the answer) or None. modex_ai.py executes the plan."""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from typing import Any, Callable

import i18n
import math_engine
import tools_extra
import widgets_tools

DUR = widgets_tools.DURATION_RE
_POLITE = r"(?:(?:bitte|please|mal|kannst du|könntest du|can you|could you)\s+)*"


@dataclass
class Plan:
    tool: str
    args: dict[str, Any]
    reply: Callable[[dict[str, Any], str], str]
    pre: Any = None  # precomputed result (math): the tool is not run again


def _fixed(key: str, *fmt: Any) -> Callable[[dict[str, Any], str], str]:
    return lambda res, lang: i18n.t(key, lang, *fmt)


def _weather_reply(res: dict[str, Any], lang: str) -> str:
    place = res.get("location", "")
    if res.get("assumed"):
        place += " " + i18n.t("assumed", lang)
    return i18n.t("temp_now", lang, place, i18n.num(res["tempC"], lang), res.get("condition", ""))


def _system_reply(res: dict[str, Any], lang: str) -> str:
    parts = []
    if "ramUsedGb" in res:
        parts.append(f"RAM {i18n.num(res['ramUsedGb'], lang)}/{i18n.num(res['ramTotalGb'], lang)} GB ({res['ramPct']} %)")
    if "batteryPct" in res:
        parts.append(f"{'Akku' if lang == 'de' else 'Battery'} {res['batteryPct']} % ({res.get('batteryStatus', '')})")
    if "load1" in res:
        parts.append(f"{'Last' if lang == 'de' else 'Load'} {i18n.num(res['load1'], lang, 2)}")
    return " · ".join(parts) or ("Systemstatus bereit." if lang == "de" else "System status ready.")


def _version_reply(res: dict[str, Any], lang: str) -> str:
    name = res["name"][:1].upper() + res["name"][1:]
    return f"Du hast {name} {res['version']}." if lang == "de" else f"You have {name} {res['version']}."


def _clean_label(s: str) -> str:
    return s.strip(" -:,.").strip()


_ORDINALS = {word: i for i, words in enumerate((
    "first 1st erste ersten erster erstes", "second 2nd zweite zweiten zweiter zweites", "third 3rd dritte dritten dritter drittes",
    "fourth 4th vierte vierten vierter viertes", "fifth 5th fünfte fünften fünfter fünftes", "sixth 6th sechste sechsten sechster sechstes",
    "seventh 7th siebte siebten siebter siebtes", "eighth 8th achte achten achter achtes", "ninth 9th neunte neunten neunter neuntes"), 1)
    for word in words.split()}


_MEDIA = {
    "play": "play", "pause": "pause", "play pause": "play-pause", "play/pause": "play-pause", "wiedergabe": "play-pause",
    "next track": "next", "next song": "next", "next": "next", "skip": "next",
    "nächster titel": "next", "naechster titel": "next", "nächstes lied": "next", "nächster song": "next",
    "nächster track": "next", "nächstes stück": "next", "überspringen": "next", "weiter": "next",
    "previous track": "previous", "prev track": "previous", "previous song": "previous", "previous": "previous",
    "vorheriger titel": "previous", "voriger titel": "previous", "vorheriges lied": "previous", "vorheriger song": "previous",
    "zurück": "previous",
}
_NOT_APP_WORDS = {
    "hi", "hey", "hello", "help", "thanks", "thank", "yes", "no", "ok", "okay", "hallo", "danke", "ja", "nein", "hilfe",
    "weather", "wetter", "time", "date", "battery", "cpu", "ram", "disk", "status", "timer", "timers", "mute", "unmute",
    "pause", "play", "next", "prev", "previous", "overview", "screenshot", "wifi", "bluetooth", "volume", "theme", "bar",
    "workspace", "stumm", "akku", "uhrzeit", "datum", "lautstärke", "helligkeit", "notes", "todo", "todos", "tasks",
}
_CALC_PREFIX = re.compile(r"^(?:rechne|berechne|rechnen|calc(?:ulate)?|compute|was ist|wieviel ist|wie viel ist|what is|what's|whats)\s+", re.I)
_PLACE_STOP = {"today", "heute", "now", "jetzt", "tomorrow", "morgen", "currently", "gerade", "aktuell"}
_ALLOWED_PLACE = re.compile(r"[A-Za-zÀ-ÿ0-9 ,.'-]{2,60}")
# words that show the rest of a weather question is more than a place name: such questions go to a model
_NOT_PLACE = frozenset("""today tomorrow tonight now currently weekend week next this later like and or should will would can do i we it is be the
a rain jacket umbrella morning evening night noon monday tuesday wednesday thursday friday saturday sunday please
heute morgen übermorgen uebermorgen gestern jetzt gerade aktuell abend nacht früh mittag nachmittag vormittag wochenende woche
nächste nächsten naechste kommende kommenden diese diesem und oder soll sollte muss kann ich wir du mir mich es ob wenn weil wie was wann
bitte denn eigentlich noch auch so regen regnet jacke schirm brauche brauchen wird werden ist montag dienstag mittwoch donnerstag freitag
samstag sonntag draußen draussen dort hier""".split())


def _clean_place(place: str) -> bool:
    words = [w.strip(".,'-").lower() for w in place.split()]
    return bool(_ALLOWED_PLACE.fullmatch(place)) and len(words) <= 4 and not _NOT_PLACE.intersection(words) \
        and words[0] not in ("am", "an", "im", "in", "on", "at") and words[-1] not in ("am", "an", "im", "in", "on", "at")


def _decimal_comma(expr: str) -> str:
    """German decimal commas in math input: '2,5*2' -> '2.5*2' (but leave function arguments like max(1,2) alone)."""
    if re.search(r"[a-z]\s*\([^)]*\d,\d", expr, re.I):
        return expr
    return re.sub(r"(?<=\d),(?=\d)", ".", expr)


def match(raw: str, vocab: dict[str, tuple[str, ...]], is_app: Callable[[str], bool], lang: str) -> Plan | None:
    raw = raw.strip()
    low = re.sub(r"\s+", " ", raw.lower()).strip()
    low_np = low.rstrip("?!. ")  # no trailing punctuation
    themes = "|".join(re.escape(i) for i in vocab["themes"]) + "|glass light"
    bars = "|".join(re.escape(i) for i in vocab["bars"])
    presets = "|".join(re.escape(i) for i in vocab["presets"])

    m = re.fullmatch(rf"(?:theme|thema|design|switch to|use|wechsle (?:zu|auf)|wechsel (?:zu|auf))\s+({themes})", low_np)
    if m:
        t = m.group(1).replace(" ", "-")
        return Plan("set_theme", {"theme": t}, _fixed("theme", t))
    m = re.fullmatch(rf"(?:bar|bar style|layout|leiste|leistenstil)\s+({bars})", low_np)
    if m:
        return Plan("set_bar_style", {"style": m.group(1)}, _fixed("bar", m.group(1)))
    m = re.fullmatch(rf"(?:preset|voreinstellung|profil)\s+({presets})", low_np)
    if m:
        return Plan("set_preset", {"preset": m.group(1)}, _fixed("preset", m.group(1)))

    m = re.fullmatch(r"(?:vol|volume|lautstärke|lautstaerke|ton)\s*(?:auf|to|at|=)?\s*(\d{1,3})\s*(?:%|prozent)?", low_np)
    if m and int(m.group(1)) <= 100:
        return Plan("set_volume", {"percent": int(m.group(1))}, _fixed("volume", m.group(1)))
    if low_np in ("mute", "unmute", "toggle mute", "stumm", "stummschalten", "stumm schalten", "ton aus", "ton an", "ton stumm", "stummschaltung"):
        return Plan("toggle_mute", {}, _fixed("mute"))
    m = re.fullmatch(r"(?:brightness|helligkeit|bildschirmhelligkeit)\s*(?:auf|to|at|=)?\s*(\d{1,3})\s*(?:%|prozent)?", low_np)
    if m and 1 <= int(m.group(1)) <= 100:
        return Plan("set_brightness", {"percent": int(m.group(1))}, _fixed("brightness", m.group(1)))

    m = re.fullmatch(r"(?:(?:go|gehe|geh|wechsle|wechsel|switch)\s+(?:to|zu|auf|zum)\s+)?(?:workspace|ws|arbeitsbereich|arbeitsfläche|desktop)\s*(?:auf|to|nr\.?|nummer|number)?\s*(\d{1,2})", low_np)
    if m and 1 <= int(m.group(1)) <= 32:
        return Plan("focus_workspace", {"idx": int(m.group(1))}, _fixed("workspace", m.group(1)))
    m = re.fullmatch(r"(?:(?:go|gehe|geh|wechsle|wechsel|switch|focus)\s+(?:to|zu|auf|zum|in)?\s*)?(?:(?:the|den|die|das|der)\s+)?"
                     r"(\w+)\s+(?:workspace|arbeitsbereich|arbeitsfläche|desktop)", low_np)
    if m and m.group(1) in _ORDINALS:
        n = _ORDINALS[m.group(1)]
        return Plan("focus_workspace", {"idx": n}, _fixed("workspace", str(n)))
    if low_np in ("overview", "niri overview", "übersicht", "uebersicht", "übersicht öffnen", "show overview"):
        return Plan("toggle_overview", {}, _fixed("overview"))
    if low_np in ("focus mode", "focus", "fokusmodus", "fokus modus", "fokus", "focus mode toggle"):
        return Plan("focus_mode", {}, _fixed("focus"))
    if low_np in _MEDIA:
        act = _MEDIA[low_np]
        return Plan("media_control", {"action": act}, _fixed("media", act))

    # reminders before timers: "remind me in 20 minutes to ..." / "erinnere mich in 20 minuten an ..."
    m = re.fullmatch(rf"remind me (?:in\s+({DUR})\s*)?(?:to|about|that)\s+(.+?)(?:\s+in\s+({DUR}))?", low_np)
    if not m:
        m = re.fullmatch(rf"erinnere mich (?:in\s+({DUR})\s*)?(?:an\s+|daran,?\s*(?:dass\s+)?|dass\s+|,\s*)(.+?)(?:\s+in\s+({DUR}))?", low_np)
    if m:
        dur_text = m.group(1) or m.group(3)
        secs = widgets_tools.parse_duration_seconds(dur_text) if dur_text else None
        text = _clean_label(raw[raw.lower().find(m.group(2)):][: len(m.group(2))]) or _clean_label(m.group(2))
        if secs and text:
            return Plan("set_timer", {"duration_sec": secs, "label": text[:80], "message": text},
                        lambda res, lg, d=dur_text.strip(), tx=text: i18n.t("reminder", lg, tx, d))

    m = re.fullmatch(rf"(?:(?:set|stelle|stell|setze|starte|mach)\s+)?(?:(?:a|an|einen|ein)\s+)?(?:timer|wecker)\s+(?:(?:for|auf|für|fuer)\s+)?({DUR})\s*(.*)", raw, re.I)
    if m:
        secs = widgets_tools.parse_duration_seconds(m.group(1))
        if secs:
            label = _clean_label(m.group(2)) or "Timer"
            return Plan("set_timer", {"duration_sec": secs, "label": label},
                        lambda res, lg, lb=label, d=m.group(1).strip(): i18n.t("timer", lg, lb, d))

    # weather: "weather", "wetter in Wien", "wie ist das wetter in graz?"
    m = re.fullmatch(r"(?:(?:wie (?:ist|wird) (?:das )?|what(?:'s| is| will be)? (?:the )?|how'?s (?:the )?|zeig(?:e)? (?:mir )?(?:das )?|show (?:me )?(?:the )?)?)(?:weather|wetter)(?:\s+(?:in|for|für|fuer|bei|von|at))?(?:\s+(.+))?", raw.strip().rstrip("?!. "), re.I)
    if m:
        place = (m.group(1) or "").strip(" ,.")
        place = re.sub(r"^(?:in|for|für|fuer|bei|von|at)\s+", "", place, flags=re.I)
        if place.lower() in _PLACE_STOP:
            place = ""
        if not place or _clean_place(place):
            return Plan("get_weather", {"location": place} if place else {}, _weather_reply)

    if low_np in ("system", "system status", "systemstatus", "sysinfo", "battery", "akku", "batterie", "akkustand", "ram",
                  "memory", "speicher", "arbeitsspeicher", "cpu", "auslastung", "cpu auslastung"):
        return Plan("get_system_status", {}, _system_reply)

    # date / time / world clock
    if re.fullmatch(r"(?:time|date|what time is it|what'?s the time|what is the time|what day is it|what'?s the date|what is the date|today'?s date|"
                    r"uhrzeit|datum|wie spät(?: ist es)?|wie spaet(?: ist es)?|wie viel uhr(?: ist es)?|wieviel uhr(?: ist es)?|"
                    r"welcher tag ist (?:heute|es)|welches datum ist (?:heute|es)|der wievielte ist heute|welches datum haben wir)", low_np):
        return Plan("get_time", {}, lambda res, lg: res["text"])
    m = re.fullmatch(r"(?:what(?:'s| is) the time|what time is it|current time|time|uhrzeit|wie spät ist es|wie spät|wie viel uhr ist es|zeit|datum|date)\s+(?:in|at)\s+([a-zA-ZÀ-ÿ .'-]{2,40})", low_np)
    if m:
        return Plan("get_time", {"place": m.group(1).strip()}, lambda res, lg: res["text"])

    # installed versions: answered from the package database, only when the program is really found
    m = (re.fullmatch(r"(?:which|what)(?: version| vers)(?: of)? (.{2,40}?)(?: version)?(?: (?:do i have|have i got|is installed|am i (?:using|running)|is it))?(?: installed)?", low_np)
         or re.fullmatch(r"(?:which|what) (.{2,40}?) version(?: (?:do i have|is installed|am i (?:using|running)))?(?: installed)?", low_np)
         or re.fullmatch(r"(?:welche|was für eine) version (?:von |vom )?(.{2,40}?)(?: (?:habe ich|hab ich|ist|nutze ich|läuft))?(?: installiert)?", low_np)
         or re.fullmatch(r"welche (.{2,40}?)[ -]version (?:habe ich|hab ich|ist installiert|nutze ich)(?: installiert)?", low_np)
         or re.fullmatch(r"(.{2,30}?) version", low_np))
    if m:
        info = widgets_tools.package_info(re.sub(r"^(?:the|my|der|die|das|mein|meine) ", "", m.group(1).strip()))
        if info.get("ok") and info.get("installed"):
            return Plan("package_info", {"name": info["name"]}, _version_reply, pre=info)

    # to-do and memory
    if re.fullmatch(r"(?:todos?|to-?dos?|to-?do list|todo list|aufgaben|aufgabenliste|meine aufgaben|my todos?|my tasks|tasks|task list)", low_np):
        return Plan("todo", {"action": "list"}, lambda res, lg: ("Offen: " if lg == "de" else "Open: ") + str(res["open"]))
    m = re.fullmatch(r"(?:(?:todo|to-?do|task|aufgabe)\s+(?:done|erledigt|fertig)|erledigt|done|hake ab|check off)[: ]+(.+)", raw, re.I)
    if m:
        return Plan("todo", {"action": "done", "text": m.group(1).strip()}, lambda res, lg: "Erledigt." if lg == "de" else "Marked done.")
    m = re.fullmatch(r"(?:(?:todo|to-?do|task|aufgabe)\s+(?:remove|delete|lösche|entfernen)|lösche aufgabe|delete todo)[: ]+(.+)", raw, re.I)
    if m:
        return Plan("todo", {"action": "remove", "text": m.group(1).strip()}, lambda res, lg: "Entfernt." if lg == "de" else "Removed.")
    m = re.fullmatch(r"(?:add (?:a )?(?:todo|to-?do|task)[: ]+|(?:todo|to-?do|task|aufgabe)[: ]+(?:add |neu |hinzufügen )?|neue aufgabe[: ]+|füge aufgabe hinzu[: ]+)(.+)", raw, re.I)
    if m:
        return Plan("todo", {"action": "add", "text": m.group(1).strip()}, lambda res, lg: "Hinzugefügt." if lg == "de" else "Added.")
    m = re.fullmatch(r"(?:remember(?: that)?|merk dir(?:,? dass)?|merke dir(?:,? dass)?|notiere)[: ,]+(.+)", raw, re.I)
    if m:
        return Plan("remember", {"text": m.group(1).strip()}, lambda res, lg: "Gemerkt." if lg == "de" else "Noted.")
    m = re.fullmatch(r"(?:forget|vergiss)[: ]+(.+)", raw, re.I)
    if m:
        return Plan("forget", {"query": m.group(1).strip()}, lambda res, lg: "Vergessen." if lg == "de" else "Forgotten.")

    m = re.fullmatch(r"(?:find|search for|search|suche|finde|such)\s+(?:the\s+|die\s+|eine\s+|a\s+)?(?:files?|datei(?:en)?)\s+(.+)", raw, re.I)
    if m and len(m.group(1)) <= 80 and "/" not in m.group(1):
        return Plan("find_files", {"query": m.group(1).strip()},
                    lambda res, lg: (f"{res.get('count', 0)} Treffer." if lg == "de" else f"{res.get('count', 0)} matching files."))

    # calculator words are optional: "rechne 2,5*2", "what is 5 km in miles"
    body = _CALC_PREFIX.sub("", raw).strip() if _CALC_PREFIX.match(raw) else raw
    mu = re.fullmatch(r"(?:convert\s+|wandle\s+|rechne\s+)?(-?\d+(?:[.,]\d+)?)\s*([A-Za-z°²³µ/ ]{1,16}?)\s+(?:in|to|into|nach|zu|als)\s+([A-Za-z°²³µ/ ]{1,16})", body.rstrip("?!. "), re.I)
    if mu:
        val = i18n.parse_num(mu.group(1))
        probe = tools_extra.convert_units(val, mu.group(2), mu.group(3))
        if probe.get("ok"):
            return Plan("convert_units", {"value": val, "from_unit": mu.group(2).strip(), "to_unit": mu.group(3).strip()},
                        _conv_text)
    cand = _decimal_comma(body) if lang == "de" else body
    if math_engine.looks_like_math(cand):
        res = math_engine.solve_symbolic(cand)
        if res.get("ok"):
            def reply(r: dict[str, Any], lg: str) -> str:
                result = r["result"]
                suffix = f" (≈ {r['numeric']})" if r.get("numeric") and r["numeric"] != r["result"] else ""
                return (f"{result}{suffix}".replace(".", ",") if lg == "de" and re.fullmatch(r"-?\d+\.\d+", result) and not suffix else f"{result}{suffix}")
            return Plan("_math", {}, reply, pre=res)

    # open / launch an app or an address
    m = re.fullmatch(r"(?:open|launch|start|run|go to|öffne|oeffne|starte|gehe zu|geh auf)\s+(?:mir\s+)?(?:the\s+|die\s+|den\s+|das\s+)?(\S+(?: \S+){0,3})", low_np) \
        or re.fullmatch(r"mach\s+(.+?)\s+auf", low_np)
    if m:
        target = m.group(1).strip()
        if re.fullmatch(r"[a-z0-9][a-z0-9 ._+-]{0,60}", target) and is_app(target):
            return Plan("launch_app", {"app_name": target}, _fixed("launched", target))
        if " " not in target:
            from_raw = re.search(r"(\S+)$", raw.strip().rstrip("?!. ")).group(1) if m.group(1) == target else target
            url, err = tools_extra.check_url(from_raw)
            if url and not err:
                return Plan("open_url", {"url": from_raw}, _fixed("opened", from_raw))
    if (
        len(low) <= 40 and low not in _NOT_APP_WORDS
        and re.fullmatch(r"[a-z0-9][a-z0-9._+-]*(?: [a-z0-9._+-]+)?", low) and is_app(low)
    ):
        return Plan("launch_app", {"app_name": low}, _fixed("launched", low))
    return None


def _conv_text(res: dict[str, Any], lang: str) -> str:
    text = str(res.get("text", ""))
    return text.replace(".", ",") if lang == "de" else text
