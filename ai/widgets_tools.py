"""Rich widget data fetchers, timers, system status, media, clipboard, web search, and safe shell runner."""

from __future__ import annotations

import fcntl
import glob
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

from desktop_ctrl import run_cmd

# ---------------------------------------------------------------- weather (Open-Meteo, no API key)

_WMO_CODES: dict[int, tuple[str, str]] = {
    0: ("Clear sky", "clear"),
    1: ("Mainly clear", "partly-cloudy"),
    2: ("Partly cloudy", "partly-cloudy"),
    3: ("Overcast", "cloudy"),
    45: ("Fog", "fog"),
    48: ("Rime fog", "fog"),
    51: ("Light drizzle", "rain"),
    53: ("Drizzle", "rain"),
    55: ("Dense drizzle", "rain"),
    61: ("Slight rain", "rain"),
    63: ("Rain", "rain"),
    65: ("Heavy rain", "rain"),
    71: ("Slight snow", "snow"),
    73: ("Snow", "snow"),
    75: ("Heavy snow", "snow"),
    80: ("Rain showers", "rain"),
    81: ("Moderate showers", "rain"),
    82: ("Heavy showers", "rain"),
    95: ("Thunderstorm", "thunderstorm"),
    96: ("Thunderstorm with hail", "thunderstorm"),
    99: ("Severe thunderstorm", "thunderstorm"),
}


def _http_json(url: str, timeout: float = 6.0) -> Any:
    req = urllib.request.Request(url, headers={"User-Agent": "ModexAI/1.0"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8", errors="replace"))


def _detect_location(state_dir: Path) -> tuple[str, float, float] | None:
    cache = state_dir / "ai-geo-cache.json"
    try:
        if cache.exists():
            d = json.loads(cache.read_text(encoding="utf-8"))
            if time.time() - float(d.get("ts", 0)) < 3600 * 6:
                return str(d["city"]), float(d["lat"]), float(d["lon"])
    except Exception:
        pass
    try:
        d = _http_json("http://ip-api.com/json/?fields=status,city,country,lat,lon", timeout=4.0)
        if d.get("status") == "success":
            city = f"{d.get('city', '')}, {d.get('country', '')}".strip(", ")
            lat, lon = float(d["lat"]), float(d["lon"])
            try:
                state_dir.mkdir(parents=True, exist_ok=True)
                cache.write_text(json.dumps({"city": city, "lat": lat, "lon": lon, "ts": time.time()}))
            except OSError:
                pass
            return city, lat, lon
    except Exception:
        pass
    return None


def get_weather(location: str | None, state_dir: Path) -> dict[str, Any]:
    """Fetch real current weather & forecast via Open-Meteo (zero API keys)."""
    try:
        if location and location.strip():
            q = urllib.parse.quote(location.strip())
            geo = _http_json(f"https://geocoding-api.open-meteo.com/v1/search?name={q}&count=1&language=en&format=json")
            results = geo.get("results") or []
            if not results:
                return {"ok": False, "error": f"Location not found: {location}"}
            r = results[0]
            name = f"{r.get('name', location)}, {r.get('country_code', '')}".strip(", ")
            lat, lon = float(r["latitude"]), float(r["longitude"])
        else:
            det = _detect_location(state_dir)
            if not det:
                return {"ok": False, "error": "Could not detect location; please specify a city."}
            name, lat, lon = det

        url = (
            f"https://api.open-meteo.com/v1/forecast?latitude={lat:.4f}&longitude={lon:.4f}"
            "&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code"
            "&daily=temperature_2m_max,temperature_2m_min,weather_code,precipitation_probability_max"
            "&timezone=auto&forecast_days=4"
        )
        data = _http_json(url)
        cur = data.get("current") or {}
        daily = data.get("daily") or {}
        code = int(cur.get("weather_code", 0))
        cond, icon = _WMO_CODES.get(code, ("Unknown", "cloudy"))

        forecast = []
        dates = daily.get("time") or []
        highs = daily.get("temperature_2m_max") or []
        lows = daily.get("temperature_2m_min") or []
        codes = daily.get("weather_code") or []
        rain_p = daily.get("precipitation_probability_max") or []
        for i in range(min(4, len(dates))):
            c_code = int(codes[i]) if i < len(codes) else 0
            c_cond, c_icon = _WMO_CODES.get(c_code, ("Unknown", "cloudy"))
            forecast.append({
                "date": dates[i],
                "highC": highs[i] if i < len(highs) else None,
                "lowC": lows[i] if i < len(lows) else None,
                "condition": c_cond,
                "icon": c_icon,
                "rainPct": rain_p[i] if i < len(rain_p) else None,
            })

        widget_data = {
            "location": name,
            "tempC": cur.get("temperature_2m"),
            "feelsLikeC": cur.get("apparent_temperature"),
            "humidityPct": cur.get("relative_humidity_2m"),
            "windKmh": cur.get("wind_speed_10m"),
            "condition": cond,
            "icon": icon,
            "highC": highs[0] if highs else None,
            "lowC": lows[0] if lows else None,
            "forecast": forecast,
        }
        return {"ok": True, "widget": widget_data}
    except Exception as exc:
        return {"ok": False, "error": f"Weather lookup failed: {exc}"}


# ---------------------------------------------------------------- timers

def parse_duration_seconds(text: str) -> int | None:
    """Parse '5m', '1h 30m', '45s', '2 minutes 10 seconds' into total seconds."""
    s = text.strip().lower()
    if re.fullmatch(r"\d+", s):
        return int(s) * 60
    total = 0
    matched = False
    for val, unit in re.findall(r"(\d+(?:\.\d+)?)\s*(h|hr|hrs|hour|hours|m|min|mins|minute|minutes|s|sec|secs|second|seconds)\b", s):
        matched = True
        n = float(val)
        if unit.startswith("h"):
            total += int(round(n * 3600))
        elif unit.startswith("m"):
            total += int(round(n * 60))
        else:
            total += int(round(n))
    return total if matched and total > 0 else None


def _timers_path(state_dir: Path) -> Path:
    return state_dir / "ai-timers.json"


def _load_timers_locked(path: Path) -> list[dict[str, Any]]:
    now = time.time()
    try:
        items = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(items, list):
            return []
        return [t for t in items if float(t.get("endsAt", 0)) > now]
    except Exception:
        return []


def _save_timers_locked(path: Path, items: list[dict[str, Any]]) -> None:
    tmp = path.with_name(f".{path.name}.{os.getpid()}.tmp")
    tmp.write_text(json.dumps(items), encoding="utf-8")
    os.replace(tmp, path)


def set_timer(duration_sec: int, label: str, state_dir: Path, spawn_notifier: bool = True) -> dict[str, Any]:
    if duration_sec < 1 or duration_sec > 86400 * 7:
        return {"ok": False, "error": "duration_sec must be between 1 and 604800"}
    label = (label or "Timer").strip()[:80]
    now = int(time.time())
    ends_at = now + duration_sec
    tid = f"t-{now}-{os.getpid()}"
    pid = None

    if spawn_notifier:
        notifier_code = (
            "import subprocess, time, sys; "
            "time.sleep(int(sys.argv[1])); "
            "subprocess.run(['notify-send', '-u', 'critical', 'Modex Timer', sys.argv[2]], check=False)"
        )
        try:
            proc = subprocess.Popen(
                [sys.executable, "-c", notifier_code, str(duration_sec), f"{label} finished!"],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
            pid = proc.pid
        except Exception:
            pid = None

    entry = {
        "id": tid,
        "label": label,
        "durationSec": duration_sec,
        "startedAt": now,
        "endsAt": ends_at,
        "pid": pid,
        "status": "running",
    }

    path = _timers_path(state_dir)
    path.parent.mkdir(parents=True, exist_ok=True)
    with open(path.with_suffix(".lock"), "a+") as lf:
        fcntl.flock(lf, fcntl.LOCK_EX)
        items = _load_timers_locked(path)
        items.append(entry)
        _save_timers_locked(path, items)

    return {"ok": True, "timer": {k: v for k, v in entry.items() if k != "pid"}}


def list_timers(state_dir: Path) -> dict[str, Any]:
    path = _timers_path(state_dir)
    if not path.exists():
        return {"ok": True, "timers": []}
    with open(path.with_suffix(".lock"), "a+") as lf:
        fcntl.flock(lf, fcntl.LOCK_EX)
        items = _load_timers_locked(path)
        _save_timers_locked(path, items)
    now = int(time.time())
    out = [{**{k: v for k, v in t.items() if k != "pid"}, "remainingSec": max(0, int(t["endsAt"]) - now)} for t in items]
    return {"ok": True, "timers": out}


def cancel_timer(query: str, state_dir: Path) -> dict[str, Any]:
    path = _timers_path(state_dir)
    if not path.exists():
        return {"ok": False, "error": "No active timers"}
    q = query.strip().lower()
    cancelled = []
    with open(path.with_suffix(".lock"), "a+") as lf:
        fcntl.flock(lf, fcntl.LOCK_EX)
        items = _load_timers_locked(path)
        kept = []
        for t in items:
            if q in ("all", "*", "") or q in t.get("id", "").lower() or q in t.get("label", "").lower():
                pid = t.get("pid")
                if isinstance(pid, int):
                    try:
                        os.kill(pid, signal.SIGTERM)
                    except OSError:
                        pass
                cancelled.append(t.get("label", t.get("id")))
            else:
                kept.append(t)
        _save_timers_locked(path, kept)
    if not cancelled:
        return {"ok": False, "error": f"No active timer matching '{query}'"}
    return {"ok": True, "cancelled": cancelled}


# ---------------------------------------------------------------- system status

def get_system_status() -> dict[str, Any]:
    info: dict[str, Any] = {}
    # Load & uptime
    try:
        load1, load5, load15 = os.getloadavg()
        info["load1"] = round(load1, 2)
        info["cpuCount"] = os.cpu_count() or 1
    except OSError:
        pass
    try:
        up = float(Path("/proc/uptime").read_text().split()[0])
        info["uptimeSec"] = int(up)
    except OSError:
        pass
    # Memory
    try:
        mem: dict[str, int] = {}
        for line in Path("/proc/meminfo").read_text().splitlines():
            parts = line.split()
            if len(parts) >= 2 and parts[0].rstrip(":") in ("MemTotal", "MemAvailable"):
                mem[parts[0].rstrip(":")] = int(parts[1])  # kB
        if "MemTotal" in mem and "MemAvailable" in mem:
            tot_gb = mem["MemTotal"] / (1024 * 1024)
            used_gb = (mem["MemTotal"] - mem["MemAvailable"]) / (1024 * 1024)
            info["ramUsedGb"] = round(used_gb, 1)
            info["ramTotalGb"] = round(tot_gb, 1)
            info["ramPct"] = int(round(100 * used_gb / max(0.01, tot_gb)))
    except OSError:
        pass
    # Disk (root)
    try:
        du = shutil.disk_usage("/")
        info["diskUsedGb"] = round(du.used / (1024 ** 3), 1)
        info["diskTotalGb"] = round(du.total / (1024 ** 3), 1)
        info["diskPct"] = int(round(100 * du.used / max(1, du.total)))
    except OSError:
        pass
    # Battery
    try:
        ps_dir = Path("/sys/class/power_supply")
        if ps_dir.exists():
            for bat in sorted(ps_dir.glob("BAT*")):
                cap = bat / "capacity"
                stat = bat / "status"
                if cap.exists():
                    info["batteryPct"] = int(cap.read_text().strip())
                    info["batteryStatus"] = stat.read_text().strip() if stat.exists() else "Unknown"
                    break
    except Exception:
        pass
    return {"ok": True, "system": info}


# ---------------------------------------------------------------- media & clipboard

def media_control(action: str) -> dict[str, Any]:
    if action not in ("play-pause", "play", "pause", "next", "previous", "status"):
        return {"ok": False, "error": "action must be play-pause, play, pause, next, previous, or status"}
    if not shutil.which("playerctl"):
        return {"ok": False, "error": "playerctl is not installed"}
    if action == "status":
        ok_s, st = run_cmd(["playerctl", "status"])
        _, meta = run_cmd(["playerctl", "metadata", "--format", "{{artist}} - {{title}}"])
        return {"ok": ok_s, "status": st or "Stopped", "track": meta}
    ok, out = run_cmd(["playerctl", action])
    return {"ok": ok, "action": action, **({} if ok else {"error": out[:200]})}


def clipboard_read() -> dict[str, Any]:
    if not shutil.which("wl-paste"):
        return {"ok": False, "error": "wl-paste is not installed"}
    ok, out = run_cmd(["wl-paste", "--no-newline"], timeout=2.0)
    return {"ok": ok, "text": out[:2000]} if ok else {"ok": False, "error": out[:200] or "clipboard empty"}


def clipboard_write(text: str) -> dict[str, Any]:
    if not shutil.which("wl-copy"):
        return {"ok": False, "error": "wl-copy is not installed"}
    ok, out = run_cmd(["wl-copy"], stdin_text=text, timeout=2.0)
    return {"ok": ok, "length": len(text)} if ok else {"ok": False, "error": out[:200]}


# ---------------------------------------------------------------- lightweight web search

def web_search(query: str, max_results: int = 5) -> dict[str, Any]:
    """Zero-key DuckDuckGo Instant Answer + HTML lite search."""
    q = query.strip()
    if not q:
        return {"ok": False, "error": "empty query"}
    results: list[dict[str, str]] = []
    try:
        enc = urllib.parse.quote_plus(q)
        ia = _http_json(f"https://api.duckduckgo.com/?q={enc}&format=json&no_html=1&skip_disambig=1", timeout=5.0)
        if ia.get("AbstractText"):
            results.append({
                "title": ia.get("Heading") or q,
                "snippet": ia["AbstractText"][:400],
                "url": ia.get("AbstractURL") or "",
            })
        for topic in (ia.get("RelatedTopics") or [])[:max_results]:
            if isinstance(topic, dict) and topic.get("Text"):
                results.append({
                    "title": topic["Text"].split(" - ")[0][:100],
                    "snippet": topic["Text"][:300],
                    "url": topic.get("FirstURL") or "",
                })
        if len(results) < 2:
            req = urllib.request.Request(
                f"https://html.duckduckgo.com/html/?q={enc}",
                headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) ModexAI/1.0"},
            )
            with urllib.request.urlopen(req, timeout=6.0) as resp:
                html = resp.read().decode("utf-8", errors="replace")
            links = re.findall(r'class="result__a"[^>]*href="([^"]+)"[^>]*>(.*?)</a>', html, re.S)
            snips = re.findall(r'class="result__snippet"[^>]*>(.*?)</a>', html, re.S)
            for i, (href, title_html) in enumerate(links[:max_results]):
                title = re.sub(r"<[^>]+>", "", title_html).strip()
                snip = re.sub(r"<[^>]+>", "", snips[i]).strip() if i < len(snips) else ""
                results.append({"title": title[:120], "snippet": snip[:300], "url": href})
        return {"ok": True, "query": q, "results": results[:max_results]}
    except Exception as exc:
        return {"ok": False, "error": f"Web search failed: {exc}"}


# ---------------------------------------------------------------- tiered shell command classifier

_CATASTROPHIC_RE = re.compile(
    r"(?:"
    r"\brm\s+-[^\s]*r[^\s]*\s+/(?:\s|$|\*)|"
    r"\brm\s+-[^\s]*f[^\s]*\s+/(?:\s|$|\*)|"
    r"\bmkfs\b|\bwipefs\b|\bdd\s+.*\bof=/dev/(?:sd|nvme|vd|hd)|"
    r":\(\)\s*\{\s*:\s*\|\s*:\s*&\s*\}\s*;\s*:"
    r")",
    re.I,
)

# Commands that only read. Everything not provably read-only asks the user; harmless look-ups stay instant.
# Auto-run commands never go through a shell: the parsed argv is executed directly, so `;`, `&`, newlines,
# substitutions and redirections have no meaning there.
_PLAIN_READ = {
    "ls", "dir", "pwd", "whoami", "id", "uname", "uptime", "cal", "cat", "head", "tail", "wc", "stat", "which",
    "whereis", "readlink", "realpath", "df", "du", "free", "lsblk", "lscpu", "lspci", "lsusb", "pgrep", "echo",
    "printf", "grep", "egrep", "fgrep", "cut", "tr", "basename", "dirname",
}
_FLAG_RULES = {  # command -> regex every argument that starts with "-" must match
    "ps": r"-(?:e|ef|A|f|u|C|p|o|eo|Ao)|--sort=[\w%,+-]+|--no-headers",
    "ss": r"-[tulnpaxsH46]+",
    "date": r"-[uIR]|-I\w+|--utc",
    "sort": r"-[bdfghnruVk0-9,.t:]+|--(?:reverse|numeric-sort|human-numeric-sort|unique)",
    "file": r"-[bihL]+|--mime-type|--brief",
    "tree": r"-[adfhspDLC0-9]+",
    "rg": r"-[inwlcSFoNHvA-C0-9]+|--(?:files|count|no-heading|line-number|ignore-case)",
    "fd": r"-[etdHIaipg0-9fl]+|--(?:hidden|type|extension|max-depth)",
    "jq": r"-[rcSse]+",
    "uniq": r"-[cdui]+",
    "tail": r"-[nqcv0-9+]+",
    "pgrep": r"-[alfuxcin]+",
}
_FIND_OK = {"-name", "-iname", "-type", "-maxdepth", "-mindepth", "-size", "-mtime", "-mmin", "-path", "-ipath",
            "-not", "-o", "-a", "-empty", "-newer", "-print"}
_FILE_ARGS = {"ls", "cat", "head", "tail", "wc", "stat", "file", "du"}
_SENSITIVE_RE = re.compile(
    r"(?:^|/)(?:\.ssh|\.gnupg|\.aws|\.kube|\.docker|\.netrc|\.pgpass|\.git-credentials|\.password-store|\.pki|"
    r"\.mozilla|\.thunderbird|vivaldi|chromium|google-chrome|firefox|thunderbird|Bitwarden|keyrings?|kwalletd?|"
    r"rclone|wireguard[^/]*|gh|shadow|gshadow|sudoers[^/]*|environ|mem|\.(?:bash|zsh|python|node)_history|fish_history)(?:/|$)"
    r"|/etc/NetworkManager|\.env(?:\.|$)|\.(?:pem|key|p12|pfx|kdbx|ovpn)$|id_(?:rsa|dsa|ecdsa|ed25519)"
    r"|secret|credential|password|passwd-|token|cookie|login.?data|api.?key", re.I)
_SECRET_ENV_RE = re.compile(r"key|token|secret|passw|credential|auth|cookie", re.I)


def _parse_pipeline(cmd: str) -> list[list[str]] | None:
    """argv lists of a plain `a | b` pipeline, or None if it uses any other shell feature."""
    if re.search(r"[\x00-\x1f\x7f`$\\]", cmd):
        return None
    lex = shlex.shlex(cmd, posix=True, punctuation_chars="|&;<>(){}")
    lex.whitespace_split = True
    lex.commenters = ""
    # A quoted operator and a bare one look alike after tokenizing: only accept a lone "|" that is bare.
    try:
        tokens = list(lex)
        bare = re.sub(r"'[^']*'|\"[^\"]*\"", "q", cmd)
    except ValueError:
        return None
    if re.search(r"[&;<>(){}]|\|\|", bare) or tokens.count("|") != bare.count("|"):
        return None
    segs: list[list[str]] = [[]]
    for t in tokens:
        if t == "|":
            segs.append([])
        else:
            segs[-1].append(t)
    return segs if all(segs) and len(segs) <= 5 else None


def _touches_secret(tok: str) -> bool:
    val = tok.split("=", 1)[1] if tok.startswith("-") and "=" in tok else tok
    p = os.path.expanduser(val)
    return bool(_SENSITIVE_RE.search(p) or _SENSITIVE_RE.search(os.path.realpath(p)))


def _broad_dir(tok: str) -> bool:
    """A directory whose recursive contents may include secrets."""
    p = os.path.realpath(os.path.expanduser(tok))
    home = os.path.realpath(os.path.expanduser("~"))
    return (p == "/" or home == p or home.startswith(p.rstrip("/") + "/")
            or any(p == d or p.startswith(d + "/") for d in
                   (home + "/.config", home + "/.local", home + "/.cache", "/etc", "/proc", "/root", "/var", "/run")))


def _segment_ok(argv: list[str], first: bool) -> bool:
    exe, args = argv[0], argv[1:]
    if "/" in exe:
        return False
    flags = [a for a in args if a.startswith("-") and a != "-"]
    plain = [a for a in args if not a.startswith("-")]
    grep_like = exe in ("grep", "egrep", "fgrep")
    # grep's first plain argument is the search text, not a file, unless the pattern came from an option
    pattern_opt = any(re.match(r"-[a-zA-Z]*[ef]|--(?:regexp|file)|--$", f) for f in flags)
    checked = [a for a in args if not (grep_like and not pattern_opt and plain and a is plain[0])]
    if any(_touches_secret(a) for a in checked):
        return False
    if exe in _FLAG_RULES and not all(re.fullmatch(_FLAG_RULES[exe], f) for f in flags):
        return False
    if grep_like:
        rec = any(re.match(r"-[a-zA-Z]*[rR]", f) or "recursive" in f for f in flags) or any(f.startswith("-d") for f in flags)
        if any(re.match(r"-[a-zA-Z]*f|--(?:file|exclude-from)", f) for f in flags):
            return False
        return not rec or (len(plain) >= 2 and not any(_broad_dir(a) for a in plain[1:]))
    if exe == "rg":
        return not first or (len(plain) >= 2 and not any(_broad_dir(a) for a in plain[1:])) or "--files" in flags
    if exe == "du" or exe == "wc":
        return not any("files0" in f for f in flags)
    if exe == "ps":
        return all(re.fullmatch(r"aux|ax|ux|\d+|[\w,%-]+", a) and (a in ("aux", "ax", "ux") or "e" not in a or flags) for a in plain) and "axe" not in plain
    if exe == "date":
        return all(a.startswith("+") for a in plain)
    if exe == "uniq":
        return len(plain) <= 1
    if exe == "jq":
        return not any(re.search(r"\benv\b|\$ENV|input|import|include", a) for a in plain)
    if exe in _PLAIN_READ or exe in _FLAG_RULES:
        return True
    if exe == "find":
        return all(f in _FIND_OK for f in flags)
    if exe == "git":
        sub, rest = (args[0], args[1:]) if args else ("", [])
        if sub == "remote":
            return rest in ([], ["-v"])
        if sub == "branch":
            return all(r in ("-a", "-r", "-v", "-vv", "--list", "--show-current") for r in rest)
        return sub in ("status", "log", "diff", "show", "rev-parse") and all(
            re.fullmatch(r"-\d+|-n\d*|-s|-p|-b|--(?:stat|oneline|short|graph|all|name-only|name-status|cached|staged|no-color|porcelain|branch|abbrev-ref|show-toplevel)", r)
            for r in rest if r.startswith("-"))
    if exe == "pacman":
        return bool(args) and bool(re.fullmatch(r"-Q[a-z]*|-Ss|-Si", args[0])) and all(not a.startswith("-") for a in args[1:])
    if exe == "systemctl":
        rest = [a for a in args if a != "--user" and a != "--no-pager"]
        return bool(rest) and rest[0] in ("status", "is-active", "is-enabled", "list-units", "list-timers") and all(not a.startswith("-") for a in rest)
    if exe == "ip":
        return bool(plain) and not flags and plain[0] in ("a", "addr", "address", "r", "route", "link") and (len(plain) == 1 or plain[1] in ("show", "list"))
    if exe == "niri":
        rest = [a for a in args if a not in ("-j", "--json")]
        return len(rest) == 2 and rest[0] == "msg" and rest[1] in ("outputs", "windows", "workspaces", "focused-window", "focused-output", "layers", "version", "keyboard-layouts")
    return False


def classify_shell_command(cmd: str) -> str:
    """Return 'blocked', 'safe', or 'confirm'. 'safe' means provably read-only and not reading secrets."""
    s = cmd.strip()
    if not s or _CATASTROPHIC_RE.search(s):
        return "blocked"
    segs = _parse_pipeline(s)
    if segs is None or not all(_segment_ok(a, i == 0) for i, a in enumerate(segs)):
        return "confirm"
    # wildcards may reach private files: look at what they really match
    if any(_touches_secret(t) for a in segs if a[0] in _FILE_ARGS for t in _expand(a)[1:]):
        return "confirm"
    return "safe"


def _expand(argv: list[str]) -> list[str]:
    out = [argv[0]]
    for a in argv[1:]:
        e = os.path.expanduser(a) if a.startswith("~") else a
        hits = sorted(glob.glob(e))[:200] if argv[0] in _FILE_ARGS and not e.startswith("-") and re.search(r"[*?\[]", e) else []
        out += hits or [e]
    if argv[0] == "git":
        out[1:1] = ["-c", "core.fsmonitor=false", "-c", "diff.external=", "--no-pager"]
        if out[6] in ("diff", "log", "show"):
            out[7:7] = ["--no-ext-diff", "--no-textconv"]
    return out


def run_safe_shell(cmd: str, timeout: float = 8.0) -> dict[str, Any]:
    """Execute a command classified as 'safe', without a shell. Checked again here, after expansion."""
    segs = _parse_pipeline(cmd.strip())
    if classify_shell_command(cmd) != "safe" or segs is None:
        return {"ok": False, "error": "Command needs confirmation."}
    argvs = [_expand(a) for a in segs]
    if any(_touches_secret(t) for a in argvs if a[0] in _FILE_ARGS for t in a[1:]):
        return {"ok": False, "error": "That would read private data; propose the command so the user can confirm."}
    env = {k: v for k, v in os.environ.items() if not _SECRET_ENV_RE.search(k)}
    data, code, err = b"", 0, ""
    end = time.monotonic() + timeout
    try:
        for a in argvs:
            res = subprocess.run(a, input=data, capture_output=True, env=env, timeout=max(0.1, end - time.monotonic()))
            data, code = res.stdout[:4_000_000], res.returncode
            err += res.stderr.decode("utf-8", "replace")
        return {"ok": code == 0, "exit_code": code, "stdout": data.decode("utf-8", "replace").strip()[:3000], "stderr": err.strip()[:1000]}
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": f"Command timed out after {timeout}s"}
    except Exception as exc:
        return {"ok": False, "error": f"Execution failed: {exc}"}
