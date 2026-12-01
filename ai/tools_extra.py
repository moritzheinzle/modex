"""Validated helpers for the extra tools: files, notes, to-dos, unit conversion, clocks, window matching.

Pure Python without side effects on the desktop: the command-running parts live in modex_ai.py."""

from __future__ import annotations

import fnmatch
import os
import re
import secrets
import time
from datetime import datetime
from pathlib import Path
from typing import Any

import state_io
from widgets_tools import _SENSITIVE_RE


def home() -> Path:
    return Path(os.environ.get("HOME") or os.path.expanduser("~"))


# ---------------------------------------------------------------- paths: find and open

_SKIP_DIRS = {"node_modules", "__pycache__", "venv", ".venv", "site-packages", "target", "build", "dist"}
_SCRIPT_EXT = {".sh", ".bash", ".zsh", ".fish", ".py", ".pl", ".rb", ".js", ".mjs", ".ts", ".lua", ".php", ".bat", ".cmd",
               ".ps1", ".run", ".appimage", ".desktop", ".jar", ".exe", ".msi", ".bin", ".so", ".command", ".service",
               ".timer", ".socket", ".scr", ".vbs", ".lnk", ".AppImage", ".out", ".elf", ".deb", ".rpm", ".pkg"}


def is_private_path(path: str | os.PathLike[str], home_dir: Path | None = None) -> bool:
    """Hidden entries anywhere below $HOME, credential-looking names and anything outside $HOME's normal files."""
    h = home_dir or home()
    p = str(path)
    try:
        rel = Path(p).relative_to(h)
        parts = rel.parts
    except ValueError:
        parts = Path(p).parts
    if any(part.startswith(".") and part not in (".", "..") for part in parts):
        return True
    return bool(_SENSITIVE_RE.search(p))


def _inside(child: Path, parent: Path) -> bool:
    return child == parent or parent in child.parents


def find_files(query: str, *, directory: str | None = None, limit: int = 30, max_scan: int = 40000,
               max_seconds: float = 3.0, max_depth: int = 7, home_dir: Path | None = None) -> dict[str, Any]:
    """File names under $HOME matching a substring or glob. Skips hidden/private dirs and never follows symlinks."""
    h = (home_dir or home()).resolve()
    q = (query or "").strip()
    if not q or len(q) > 80 or "/" in q or "\x00" in q:
        return {"ok": False, "error": "query: a file name or pattern (no slashes) up to 80 chars required"}
    root = h
    if directory:
        d = Path(os.path.expanduser(directory))
        d = d if d.is_absolute() else h / d
        try:
            d = d.resolve()
        except OSError:
            return {"ok": False, "error": "directory not found"}
        if not _inside(d, h) or is_private_path(d, h) or not d.is_dir():
            return {"ok": False, "error": "directory must be a normal folder inside the home directory"}
        root = d
    glob_mode = bool(re.search(r"[*?\[]", q))
    low = q.lower()
    tokens = low.split()

    def match(name: str) -> bool:
        n = name.lower()
        return fnmatch.fnmatch(n, low) if glob_mode else all(t in n for t in tokens)

    found: list[dict[str, Any]] = []
    scanned, truncated = 0, False
    deadline = time.monotonic() + max_seconds
    base_depth = len(root.parts)
    for dirpath, dirnames, filenames in os.walk(root, followlinks=False):
        dirnames[:] = sorted(d for d in dirnames if not d.startswith(".") and d not in _SKIP_DIRS
                             and not _SENSITIVE_RE.search(os.path.join(dirpath, d)))
        if len(Path(dirpath).parts) - base_depth >= max_depth:
            dirnames[:] = []
        for name in sorted(filenames):
            scanned += 1
            if scanned > max_scan or time.monotonic() > deadline:
                truncated = True
                break
            if name.startswith(".") or not match(name):
                continue
            full = os.path.join(dirpath, name)
            if _SENSITIVE_RE.search(full):
                continue
            try:
                st = os.lstat(full)
            except OSError:
                continue
            if not os.path.isfile(full) or os.path.islink(full):
                continue
            found.append({"name": name, "path": full, "dir": dirpath, "size": st.st_size, "mtime": int(st.st_mtime)})
        if truncated:
            break
    found.sort(key=lambda f: -f["mtime"])
    if len(found) > limit:
        truncated = True
    return {"ok": True, "query": q, "files": found[:limit], "count": min(len(found), limit), "truncated": truncated}


def check_openable(path: str, home_dir: Path | None = None) -> tuple[str | None, str | None]:
    """(resolved path, None) for an existing regular, non-private, non-executable file under $HOME; else (None, error)."""
    h = (home_dir or home()).resolve()
    if not isinstance(path, str) or not path.strip() or len(path) > 1000 or "\x00" in path:
        return None, "path: non-empty string required"
    p = Path(os.path.expanduser(path.strip()))
    if not p.is_absolute():
        p = h / p
    if is_private_path(p, h):  # check the name as given and what it really points to
        return None, "That file is private and will not be opened."
    try:
        real = p.resolve(strict=True)
    except (OSError, RuntimeError):
        return None, "No such file."
    if not _inside(real, h):
        return None, "Only files inside the home directory can be opened."
    if is_private_path(real, h):
        return None, "That file is private and will not be opened."
    try:
        st = real.stat()
    except OSError:
        return None, "No such file."
    import stat as _stat
    if not _stat.S_ISREG(st.st_mode):
        return None, "Only regular files can be opened."
    if st.st_mode & 0o111 or real.suffix.lower() in {e.lower() for e in _SCRIPT_EXT} or real.name.lower().endswith(".desktop"):
        return None, "Executables, scripts and launchers are never opened."
    try:
        with open(real, "rb") as f:
            if f.read(2) == b"#!":
                return None, "Executables, scripts and launchers are never opened."
    except OSError:
        return None, "The file cannot be read."
    return str(real), None


def check_url(url: str) -> tuple[str | None, str | None]:
    from urllib.parse import urlsplit
    if not isinstance(url, str):
        return None, "url: string required"
    u = url.strip()
    if not u or len(u) > 2000 or re.search(r"[\x00-\x20\x7f]", u):
        return None, "url: a single http or https address required"
    if "://" not in u and re.fullmatch(r"[A-Za-z0-9.-]+\.[A-Za-z]{2,}(?:[/:?#]\S*)?", u):
        u = "https://" + u
    try:
        p = urlsplit(u)
        host = p.hostname
    except ValueError:
        return None, "url: not a valid address"
    if p.scheme not in ("http", "https") or not host or p.username or p.password:
        return None, "Only plain http and https addresses can be opened."
    return u, None


# ---------------------------------------------------------------- notes (facts the user asked to remember)

MAX_FACTS, MAX_FACT_CHARS = 40, 200
_SECRETISH = re.compile(
    r"(?i)password|passwort|passwd|\bpin\b|api[ _-]?key|token|secret|private key|credit card|kreditkarte|\biban\b|"
    r"\bssn\b|bearer|AIza|\bsk-|ghp_|BEGIN [A-Z ]*KEY|\b\d{13,19}\b|[A-Za-z0-9+/_=-]{28,}")


def _facts_path(state_dir: Path) -> Path:
    return Path(state_dir) / "ai-notes.json"


def _load_facts(state_dir: Path) -> list[dict[str, Any]]:
    d = state_io.read_json(_facts_path(state_dir), {})
    items = d.get("facts") if isinstance(d, dict) else None
    return [f for f in (items or []) if isinstance(f, dict) and isinstance(f.get("text"), str) and isinstance(f.get("id"), str)]


def notes(action: str, text: str | None, state_dir: Path) -> dict[str, Any]:
    path = _facts_path(state_dir)
    t = (text or "").strip()
    with state_io.locked(path):
        facts = _load_facts(state_dir)
        if action == "list":
            return {"ok": True, "facts": [{"id": f["id"], "text": f["text"]} for f in facts]}
        if not t:
            return {"ok": False, "error": "text required"}
        if action == "remember":
            if len(t) > MAX_FACT_CHARS:
                return {"ok": False, "error": f"Keep a note under {MAX_FACT_CHARS} characters."}
            if _SECRETISH.search(t):
                return {"ok": False, "error": "I don't store passwords, keys or other secrets."}
            if any(f["text"].lower() == t.lower() for f in facts):
                return {"ok": True, "stored": t, "duplicate": True}
            if len(facts) >= MAX_FACTS:
                return {"ok": False, "error": "The notes list is full; forget something first."}
            facts.append({"id": secrets.token_hex(2), "text": t, "ts": int(time.time())})
            state_io.write_json(path, {"facts": facts})
            return {"ok": True, "stored": t}
        if action == "forget":
            q = t.lower()
            kept = [f for f in facts if q != f["id"] and q not in f["text"].lower()]
            if len(kept) == len(facts):
                return {"ok": False, "error": f"No note matching '{t}'"}
            state_io.write_json(path, {"facts": kept})
            return {"ok": True, "forgotten": len(facts) - len(kept)}
    return {"ok": False, "error": "action must be remember, forget or list"}


def facts_context(state_dir: Path, limit_chars: int = 700) -> list[str]:
    out, used = [], 0
    for f in _load_facts(state_dir):
        used += len(f["text"]) + 2
        if used > limit_chars:
            break
        out.append(f["text"])
    return out


# ---------------------------------------------------------------- to-do list

MAX_TODOS = 100


def todo(action: str, text: str | None, state_dir: Path) -> dict[str, Any]:
    """add / done / undo / remove / clear_done / list. `text` is the item text, a 1-based number or a substring."""
    path = Path(state_dir) / "ai-todos.json"
    t = (text or "").strip()
    with state_io.locked(path):
        d = state_io.read_json(path, {})
        items = [i for i in (d.get("items") if isinstance(d, dict) else None) or []
                 if isinstance(i, dict) and isinstance(i.get("text"), str)]

        def pick() -> list[dict[str, Any]]:
            if re.fullmatch(r"\d{1,3}", t) and 1 <= int(t) <= len(items):
                return [items[int(t) - 1]]
            return [i for i in items if t.lower() in i["text"].lower()] if t else []

        changed = False
        if action == "add":
            if not t or len(t) > 200:
                return {"ok": False, "error": "text: 1-200 chars required"}
            if len(items) >= MAX_TODOS:
                return {"ok": False, "error": "The to-do list is full."}
            if not any(i["text"].lower() == t.lower() and not i.get("done") for i in items):
                items.append({"text": t, "done": False, "ts": int(time.time())})
                changed = True
        elif action in ("done", "undo", "remove"):
            hits = pick()
            if len(hits) != 1:
                return {"ok": False, "error": f"{'No' if not hits else 'More than one'} to-do matches '{t}'"}
            if action == "remove":
                items.remove(hits[0])
            else:
                hits[0]["done"] = action == "done"
            changed = True
        elif action == "clear_done":
            items = [i for i in items if not i.get("done")]
            changed = True
        elif action != "list":
            return {"ok": False, "error": "action must be add, done, undo, remove, clear_done or list"}
        if changed:
            state_io.write_json(path, {"items": items})
    shown = [{"id": n + 1, "text": i["text"], "done": bool(i.get("done"))} for n, i in enumerate(items)]
    open_n = sum(1 for i in shown if not i["done"])
    return {"ok": True, "items": shown, "open": open_n, "done": len(shown) - open_n}


# ---------------------------------------------------------------- unit conversion (offline)

_LINEAR: dict[str, tuple[str, float]] = {}


def _reg(cat: str, factor: float, *names: str) -> None:
    for n in names:
        _LINEAR[n] = (cat, factor)


_reg("length", 0.001, "mm", "millimeter", "millimetre")
_reg("length", 0.01, "cm", "zentimeter", "centimeter", "centimetre")
_reg("length", 1, "m", "meter", "metre", "meters", "metres")
_reg("length", 1000, "km", "kilometer", "kilometre", "kilometers", "kilometres")
_reg("length", 0.0254, "in", "inch", "inches", "zoll")
_reg("length", 0.3048, "ft", "foot", "feet", "fuss", "fuß")
_reg("length", 0.9144, "yd", "yard", "yards")
_reg("length", 1609.344, "mi", "mile", "miles", "meile", "meilen")
_reg("length", 1852, "nmi", "seemeile", "seemeilen")
_reg("mass", 1e-6, "mg")
_reg("mass", 0.001, "g", "gram", "grams", "gramm")
_reg("mass", 1, "kg", "kilogram", "kilograms", "kilogramm", "kilo", "kilos")
_reg("mass", 1000, "t", "tonne", "tonnen", "ton")
_reg("mass", 0.028349523125, "oz", "ounce", "ounces", "unze", "unzen")
_reg("mass", 0.45359237, "lb", "lbs", "pound", "pounds")
_reg("mass", 0.5, "pfund")
_reg("mass", 6.35029318, "st", "stone")
_reg("volume", 0.001, "ml", "milliliter", "millilitre")
_reg("volume", 0.01, "cl")
_reg("volume", 0.1, "dl")
_reg("volume", 1, "l", "liter", "litre", "liters", "litres")
_reg("volume", 1000, "m3", "m³")
_reg("volume", 0.00492892159375, "tsp", "teaspoon", "teelöffel")
_reg("volume", 0.01478676478125, "tbsp", "tablespoon", "esslöffel")
_reg("volume", 0.0295735295625, "floz", "fl oz")
_reg("volume", 0.2365882365, "cup", "cups", "tasse", "tassen")
_reg("volume", 0.473176473, "pt", "pint", "pints")
_reg("volume", 3.785411784, "gal", "gallon", "gallons", "gallone", "gallonen")
_reg("speed", 1, "m/s")
_reg("speed", 1 / 3.6, "km/h", "kmh", "kph", "kmph")
_reg("speed", 0.44704, "mph")
_reg("speed", 0.514444444, "kn", "kt", "knot", "knots", "knoten")
_reg("area", 1, "m2", "m²")
_reg("area", 1e6, "km2", "km²")
_reg("area", 1e4, "ha", "hectare", "hektar")
_reg("area", 4046.8564224, "ac", "acre", "acres")
_reg("area", 0.09290304, "ft2", "ft²", "sqft")
_reg("area", 2.589988110336e6, "mi2", "mi²")
_reg("time", 0.001, "ms")
_reg("time", 1, "s", "sec", "second", "seconds", "sekunde", "sekunden")
_reg("time", 60, "min", "minute", "minutes", "minuten")
_reg("time", 3600, "h", "hr", "hour", "hours", "stunde", "stunden", "std")
_reg("time", 86400, "d", "day", "days", "tag", "tage", "tagen")
_reg("time", 604800, "wk", "week", "weeks", "woche", "wochen")
_reg("data", 0.125, "bit", "bits")
_reg("data", 1, "byte", "bytes")
for _i, _p in enumerate(("k", "m", "g", "t")):
    _reg("data", 1000 ** (_i + 1), f"{_p}b", f"{_p}byte", f"{_p}bytes")
    _reg("data", 1024 ** (_i + 1), f"{_p}ib")
_reg("pressure", 1, "pa")
_reg("pressure", 1000, "kpa")
_reg("pressure", 1e5, "bar")
_reg("pressure", 6894.757293168, "psi")
_reg("pressure", 101325, "atm")
_TEMP = {"c": "c", "celsius": "c", "°c": "c", "f": "f", "fahrenheit": "f", "°f": "f", "k": "k", "kelvin": "k"}
_CURRENCY = {"usd", "eur", "gbp", "chf", "jpy", "cny", "cad", "aud", "dollar", "euro", "pound sterling", "btc", "$", "€", "£"}


def _unit(u: str) -> str:
    return re.sub(r"\s+", " ", u.strip().lower().rstrip(".")).replace("°", "°")


def _fmt(x: float) -> str:
    if x == 0:
        return "0"
    if abs(x) >= 1e12 or abs(x) < 1e-6:
        return f"{x:.6g}"
    s = f"{x:.6g}"
    if "e" in s:
        s = f"{x:.10f}".rstrip("0").rstrip(".")
    return s


def convert_units(value: float, src: str, dst: str) -> dict[str, Any]:
    if isinstance(value, bool) or not isinstance(value, (int, float)) or value != value or abs(value) > 1e15:
        return {"ok": False, "error": "value: a finite number required"}
    a, b = _unit(src), _unit(dst)
    if a in _CURRENCY or b in _CURRENCY:
        return {"ok": False, "error": "Currency conversion needs live rates and is not available offline."}
    if a in _TEMP and b in _TEMP:
        ca, cb = _TEMP[a], _TEMP[b]
        c = value if ca == "c" else (value - 32) * 5 / 9 if ca == "f" else value - 273.15
        if c < -273.15:
            return {"ok": False, "error": "That is below absolute zero."}
        res = c if cb == "c" else c * 9 / 5 + 32 if cb == "f" else c + 273.15
    else:
        # case matters for data (kb vs KB are both treated as decimal; b vs B: bits vs bytes) - 'b' alone is ambiguous
        ua, ub = _LINEAR.get(a), _LINEAR.get(b)
        if ua is None or ub is None:
            return {"ok": False, "error": f"Unknown unit: {src if ua is None else dst}"}
        if ua[0] != ub[0]:
            return {"ok": False, "error": f"Cannot convert {ua[0]} to {ub[0]}."}
        res = value * ua[1] / ub[1]
    return {"ok": True, "value": value, "from": src.strip(), "to": dst.strip(), "result": float(f"{res:.10g}"), "text": f"{_fmt(value)} {src.strip()} = {_fmt(res)} {dst.strip()}"}


# ---------------------------------------------------------------- clocks

_TZ_ALIASES = {
    "tokio": "Asia/Tokyo", "tokyo": "Asia/Tokyo", "wien": "Europe/Vienna", "vienna": "Europe/Vienna",
    "moskau": "Europe/Moscow", "moscow": "Europe/Moscow", "peking": "Asia/Shanghai", "beijing": "Asia/Shanghai",
    "shanghai": "Asia/Shanghai", "new york": "America/New_York", "nyc": "America/New_York", "ny": "America/New_York",
    "la": "America/Los_Angeles", "los angeles": "America/Los_Angeles", "san francisco": "America/Los_Angeles",
    "sf": "America/Los_Angeles", "chicago": "America/Chicago", "kalifornien": "America/Los_Angeles",
    "rom": "Europe/Rome", "rome": "Europe/Rome", "zürich": "Europe/Zurich", "zurich": "Europe/Zurich", "genf": "Europe/Zurich",
    "kairo": "Africa/Cairo", "cairo": "Africa/Cairo", "delhi": "Asia/Kolkata", "mumbai": "Asia/Kolkata", "indien": "Asia/Kolkata",
    "singapur": "Asia/Singapore", "hongkong": "Asia/Hong_Kong", "hong kong": "Asia/Hong_Kong", "dubai": "Asia/Dubai",
    "athen": "Europe/Athens", "athens": "Europe/Athens", "lissabon": "Europe/Lisbon", "prag": "Europe/Prague",
    "warschau": "Europe/Warsaw", "kopenhagen": "Europe/Copenhagen", "köln": "Europe/Berlin", "münchen": "Europe/Berlin",
    "munich": "Europe/Berlin", "deutschland": "Europe/Berlin", "germany": "Europe/Berlin", "österreich": "Europe/Vienna",
    "austria": "Europe/Vienna", "uk": "Europe/London", "england": "Europe/London", "japan": "Asia/Tokyo",
    "china": "Asia/Shanghai", "korea": "Asia/Seoul", "brasilien": "America/Sao_Paulo", "brazil": "America/Sao_Paulo",
    "utc": "UTC", "gmt": "UTC",
}
_DE_DAYS = ("Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag")
_DE_MONTHS = ("Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember")
_EN_DAYS = ("Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday")
_EN_MONTHS = ("January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December")


def resolve_timezone(place: str) -> str | None:
    q = re.sub(r"\s+", " ", place.strip().lower())
    if q in _TZ_ALIASES:
        return _TZ_ALIASES[q]
    try:
        from zoneinfo import available_timezones
    except ImportError:
        return None
    key = q.replace(" ", "_")
    for z in sorted(available_timezones()):
        if z.lower() == q or z.split("/")[-1].lower() == key:
            return z
    return None


def clock(place: str | None = None, lang: str = "en", now: datetime | None = None) -> dict[str, Any]:
    """Local date/time, or the time in another city/timezone."""
    from zoneinfo import ZoneInfo
    if place and place.strip():
        tz = resolve_timezone(place)
        if not tz:
            return {"ok": False, "error": f"Unknown place or timezone: {place[:60]}"}
        base = now or datetime.now().astimezone()
        dt = base.astimezone(ZoneInfo(tz))
        label = place.strip().title() if tz != "UTC" else "UTC"
    else:
        dt = (now or datetime.now()).astimezone()
        tz, label = dt.tzname() or "local", ""
    days, months = (_DE_DAYS, _DE_MONTHS) if lang == "de" else (_EN_DAYS, _EN_MONTHS)
    off = dt.utcoffset()
    mins = int(off.total_seconds() // 60) if off else 0
    sign = "+" if mins >= 0 else "-"
    offset = f"UTC{sign}{abs(mins) // 60:02d}:{abs(mins) % 60:02d}"
    date_s = f"{days[dt.weekday()]}, {dt.day}. {months[dt.month - 1]} {dt.year}" if lang == "de" else f"{days[dt.weekday()]}, {months[dt.month - 1]} {dt.day}, {dt.year}"
    time_s = dt.strftime("%H:%M")
    return {"ok": True, "place": label, "timezone": tz, "iso": dt.isoformat(timespec="minutes"), "date": date_s, "time": time_s,
            "weekday": days[dt.weekday()], "utcOffset": offset,
            "text": f"{label + ': ' if label else ''}{time_s} Uhr, {date_s}" if lang == "de" else f"{label + ': ' if label else ''}{time_s}, {date_s}"}


# ---------------------------------------------------------------- window matching

def match_windows(windows: list[dict[str, Any]], query: str) -> list[dict[str, Any]]:
    q = (query or "").strip().lower()
    if not q:
        return []
    out = []
    for w in windows:
        if not isinstance(w.get("id"), int):
            continue
        app, title = str(w.get("app_id") or "").lower(), str(w.get("title") or "").lower()
        if q == app or q in app or q in title:
            out.append(w)
    return out
