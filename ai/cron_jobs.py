"""Persistent scheduled AI automations in $MODEX_STATE_DIR/ai-crons.json + systemd user timers."""

from __future__ import annotations

import os
import re
import secrets
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

import state_io

MAX_JOBS = 40
MAX_NAME_CHARS = 60
MAX_PROMPT_CHARS = 300
MAX_SCHEDULE_CHARS = 80

_JOB_ID_RE = re.compile(r"^[a-z0-9]{4,16}$")
_CTRL_RE = re.compile(r"[\x00-\x1f\x7f]")

_KEYWORDS = frozenset({
    "minutely", "hourly", "daily", "monthly", "weekly", "yearly", "annually", "quarterly", "semiannually",
})
_WDAY = r"(?:Mon|Tue|Wed|Thu|Fri|Sat|Sun)"
_WDAY_ITEM = rf"{_WDAY}(?:\.\.{_WDAY})?"
_WDAY_PART = rf"{_WDAY_ITEM}(?:,{_WDAY_ITEM})*"

_YEAR_ITEM = r"(?:\*|\d{4})(?:(?:\.\.|/)\d{1,4})?"
_YEAR_COMP = rf"{_YEAR_ITEM}(?:,{_YEAR_ITEM})*"
_MD_ITEM = r"(?:\*|\d{1,2})(?:(?:\.\.|/)\d{1,2})?"
_MD_COMP = rf"{_MD_ITEM}(?:,{_MD_ITEM})*"
_DAY_ITEM = r"~?(?:\*|\d{1,2})(?:(?:\.\.|/)\d{1,2})?"
_DAY_COMP = rf"{_DAY_ITEM}(?:,{_DAY_ITEM})*"
_DATE_PART = rf"{_YEAR_COMP}-{_MD_COMP}-{_DAY_COMP}"

_TIME_ITEM = r"(?:\*|\d{1,2})(?:(?:\.\.|/)\d{1,2})?"
_TIME_COMP = rf"{_TIME_ITEM}(?:,{_TIME_ITEM})*"
_TIME_PART = rf"{_TIME_COMP}:{_TIME_COMP}(?::{_TIME_COMP})?"

_ONCALENDAR_RE = re.compile(
    rf"^(?:(?P<wday>{_WDAY_PART})\s+)?(?:(?P<date>{_DATE_PART})(?:\s+(?P<time>{_TIME_PART}))?|(?P<time_only>{_TIME_PART}))$"
)

MODEX_AI_PATH = Path(__file__).resolve().parent / "modex_ai.py"


def _home() -> Path:
    return Path(os.environ.get("HOME") or os.path.expanduser("~"))


def _default_state_dir() -> Path:
    return Path(os.environ.get("MODEX_STATE_DIR") or (_home() / ".local/state/modex"))


def _default_systemd_dir() -> Path:
    return _home() / ".config/systemd/user"


def _crons_path(state_dir: Path) -> Path:
    return Path(state_dir) / "ai-crons.json"


def _check_field(field: str, lo: int, hi: int, *, allow_tilde: bool = False, max_step: int = 9999) -> bool:
    for item in field.split(","):
        if allow_tilde and item.startswith("~"):
            item = item[1:]
            if not item or item == "*":
                return False
        if ".." in item:
            a, b = item.split("..", 1)
            if not (a.isdigit() and b.isdigit()):
                return False
            ia, ib = int(a), int(b)
            if not (lo <= ia <= ib <= hi):
                return False
        elif "/" in item:
            base, step_s = item.split("/", 1)
            if not step_s.isdigit():
                return False
            step = int(step_s)
            if not (1 <= step <= max_step):
                return False
            if base != "*":
                if not base.isdigit() or not (lo <= int(base) <= hi):
                    return False
        elif item != "*":
            if not item.isdigit() or not (lo <= int(item) <= hi):
                return False
    return True


def validate_schedule(schedule: Any) -> tuple[str | None, str | None]:
    """Validate a systemd OnCalendar schedule string with a strict whitelist (no metachars/newlines)."""
    if not isinstance(schedule, str):
        return None, "schedule: string required"
    if _CTRL_RE.search(schedule):
        return None, "schedule: control characters and newlines are not allowed"
    clean = " ".join(schedule.strip().split())
    if not clean or len(clean) > MAX_SCHEDULE_CHARS:
        return None, f"schedule: 1..{MAX_SCHEDULE_CHARS} chars required"
    if clean.lower() in _KEYWORDS:
        return clean.lower(), None
    m = _ONCALENDAR_RE.fullmatch(clean)
    if not m:
        return None, "schedule: invalid systemd OnCalendar expression (e.g. 'daily', '*-*-* 08:00:00', 'Mon..Fri *-*-* 09:00:00', '*:0/30')"
    date_s = m.group("date")
    if date_s:
        y_s, mon_s, day_s = date_s.split("-")
        if not _check_field(y_s, 1970, 2999):
            return None, "schedule: invalid year in OnCalendar date"
        if not _check_field(mon_s, 1, 12, max_step=12):
            return None, "schedule: invalid month in OnCalendar date"
        if not _check_field(day_s, 1, 31, allow_tilde=True, max_step=31):
            return None, "schedule: invalid day in OnCalendar date"
    time_s = m.group("time") or m.group("time_only")
    if time_s:
        tparts = time_s.split(":")
        if not _check_field(tparts[0], 0, 23, max_step=24):
            return None, "schedule: invalid hour in OnCalendar time"
        if not _check_field(tparts[1], 0, 59, max_step=60):
            return None, "schedule: invalid minute in OnCalendar time"
        if len(tparts) == 3 and not _check_field(tparts[2], 0, 59, max_step=60):
            return None, "schedule: invalid second in OnCalendar time"
    return clean, None


def _clean_field(raw: Any, label: str, max_len: int) -> tuple[str | None, str | None]:
    if not isinstance(raw, str):
        return None, f"{label}: string required"
    if _CTRL_RE.search(raw):
        return None, f"{label}: control characters and newlines are not allowed"
    s = raw.strip()
    if not s or len(s) > max_len:
        return None, f"{label}: 1..{max_len} chars required"
    return s, None


def _load_jobs(state_dir: Path) -> list[dict[str, Any]]:
    data = state_io.read_json(_crons_path(state_dir), {})
    raw = data.get("jobs") if isinstance(data, dict) else (data if isinstance(data, list) else None)
    out: list[dict[str, Any]] = []
    for item in (raw or []):
        if not isinstance(item, dict):
            continue
        jid, name, sched, prompt = item.get("id"), item.get("name"), item.get("schedule"), item.get("prompt")
        if not (isinstance(jid, str) and _JOB_ID_RE.fullmatch(jid)):
            continue
        if not (isinstance(name, str) and name and isinstance(sched, str) and sched and isinstance(prompt, str) and prompt):
            continue
        out.append({
            "id": jid,
            "name": name,
            "schedule": sched,
            "prompt": prompt,
            "enabled": bool(item.get("enabled", True)),
            "created": int(item.get("created") or 0) if isinstance(item.get("created"), (int, float)) else 0,
            "last_run": int(item["last_run"]) if isinstance(item.get("last_run"), (int, float)) else None,
        })
    return out


def _systemd_quote(arg: str) -> str:
    if any(ch.isspace() or ch in "\"'\\" for ch in arg):
        return '"' + arg.replace("\\", "\\\\").replace('"', '\\"') + '"'
    return arg


def unit_names(job_id: str) -> tuple[str, str]:
    return f"modex-cron-{job_id}.service", f"modex-cron-{job_id}.timer"


def render_units(job: dict[str, Any]) -> tuple[str, str]:
    """Render (service_content, timer_content) for a cron job."""
    jid = job["id"]
    name = _CTRL_RE.sub(" ", str(job["name"])).strip().replace("%", "%%").rstrip("\\")
    sched = str(job["schedule"])
    svc_name, _ = unit_names(jid)
    exec_start = f"{_systemd_quote(sys.executable)} {_systemd_quote(str(MODEX_AI_PATH))} --cron-run {jid}"
    service = "\n".join([
        "[Unit]",
        f"Description=Modex AI Cron: {name}",
        "",
        "[Service]",
        "Type=oneshot",
        f"ExecStart={exec_start.replace('%', '%%').replace('$', '$$')}",
        "TimeoutStartSec=300",
        "",
    ])
    timer = "\n".join([
        "[Unit]",
        f"Description=Modex AI Cron Timer: {name}",
        "",
        "[Timer]",
        f"OnCalendar={sched}",
        "Persistent=true",
        f"Unit={svc_name}",
        "",
        "[Install]",
        "WantedBy=timers.target",
        "",
    ])
    return service, timer


def _write_units(job: dict[str, Any], sdir: Path) -> tuple[Path, Path]:
    sdir.mkdir(parents=True, exist_ok=True)
    svc_name, timer_name = unit_names(job["id"])
    svc_text, timer_text = render_units(job)
    svc_path = sdir / svc_name
    timer_path = sdir / timer_name
    state_io.atomic_write(svc_path, svc_text, mode=0o644)
    state_io.atomic_write(timer_path, timer_text, mode=0o644)
    return svc_path, timer_path


def _remove_units(job_id: str, sdir: Path) -> None:
    svc_name, timer_name = unit_names(job_id)
    for p in (sdir / timer_name, sdir / svc_name):
        try:
            p.unlink(missing_ok=True)
        except OSError:
            pass


def _systemctl(args: list[str]) -> tuple[bool, str]:
    """Run systemctl --user with an explicit argv list (never shell=True)."""
    try:
        res = subprocess.run(
            ["systemctl", "--user", *args],
            capture_output=True,
            text=True,
            timeout=5.0,
            stdin=subprocess.DEVNULL,
        )
        return res.returncode == 0, (res.stderr or res.stdout).strip()
    except Exception as exc:
        return False, str(exc)


def _find_job(jobs: list[dict[str, Any]], job_id: str | None, name: str | None) -> tuple[dict[str, Any] | None, str | None]:
    if isinstance(job_id, str) and job_id.strip():
        q = job_id.strip().lower()
        for j in jobs:
            if j["id"].lower() == q:
                return j, None
        for j in jobs:
            if j["name"].lower() == q:
                return j, None
        return None, f"No cron job matching id '{job_id.strip()}'"
    if isinstance(name, str) and name.strip():
        q = name.strip().lower()
        for j in jobs:
            if j["name"].lower() == q:
                return j, None
        hits = [j for j in jobs if q in j["name"].lower()]
        if len(hits) == 1:
            return hits[0], None
        if len(hits) > 1:
            return None, f"Multiple cron jobs match '{name.strip()}'; specify job_id."
        return None, f"No cron job matching '{name.strip()}'"
    return None, "job_id or name required"


def get_job(job_id: str, state_dir: Path | str | None = None) -> dict[str, Any] | None:
    if not isinstance(job_id, str) or not _JOB_ID_RE.fullmatch(job_id.strip()):
        return None
    sd = Path(state_dir) if state_dir is not None else _default_state_dir()
    for j in _load_jobs(sd):
        if j["id"] == job_id.strip():
            return j
    return None


def mark_ran(job_id: str, state_dir: Path | str | None = None) -> None:
    if not isinstance(job_id, str) or not _JOB_ID_RE.fullmatch(job_id.strip()):
        return
    sd = Path(state_dir) if state_dir is not None else _default_state_dir()
    path = _crons_path(sd)
    with state_io.locked(path):
        jobs = _load_jobs(sd)
        for j in jobs:
            if j["id"] == job_id.strip():
                j["last_run"] = int(time.time())
                state_io.write_json(path, {"jobs": jobs})
                return


SUGGESTIONS = [
    {"name": "Morning briefing", "schedule": "*-*-* 08:00:00",
     "prompt": "Give me a short morning briefing: today's weather, my calendar for today and my open to-dos."},
    {"name": "Evening summary", "schedule": "*-*-* 18:00:00",
     "prompt": "Give me a short evening summary: tomorrow's calendar, tomorrow's weather and the to-dos still open."},
]


def _runs_path(state_dir: Path) -> Path:
    return Path(state_dir) / "ai-routine-runs.json"


def runs_today(state_dir: Path) -> int:
    d = state_io.read_json(_runs_path(state_dir), {})
    if not isinstance(d, dict) or d.get("day") != time.strftime("%Y-%m-%d"):
        return 0
    return d["count"] if isinstance(d.get("count"), int) else 0


def claim_run(state_dir: Path, cap: int) -> bool:
    """Count one unattended run for today, or refuse when the cap is reached."""
    with state_io.locked(_runs_path(state_dir)):
        n = runs_today(state_dir)
        if n >= cap:
            return False
        state_io.write_json(_runs_path(state_dir), {"day": time.strftime("%Y-%m-%d"), "count": n + 1})
        return True


def cron_job(
    action: str,
    state_dir: Path | str | None = None,
    *,
    name: str | None = None,
    schedule: str | None = None,
    prompt: str | None = None,
    job_id: str | None = None,
    enabled: bool | None = None,
    systemd_dir: Path | str | None = None,
    run_systemctl: bool = True,
) -> dict[str, Any]:
    """Manage scheduled AI automations: add, list, remove, toggle."""
    sd = Path(state_dir) if state_dir is not None else _default_state_dir()
    sdir = Path(systemd_dir) if systemd_dir is not None else _default_systemd_dir()
    path = _crons_path(sd)

    with state_io.locked(path):
        jobs = _load_jobs(sd)

        if action == "list":
            return {"ok": True, "action": "list", "jobs": [dict(j) for j in jobs], "count": len(jobs)}

        if action == "add":
            clean_name, err = _clean_field(name, "name", MAX_NAME_CHARS)
            if err or clean_name is None:
                return {"ok": False, "error": err or "name required"}
            clean_sched, err = validate_schedule(schedule)
            if err or clean_sched is None:
                return {"ok": False, "error": err or "invalid schedule"}
            clean_prompt, err = _clean_field(prompt, "prompt", MAX_PROMPT_CHARS)
            if err or clean_prompt is None:
                return {"ok": False, "error": err or "prompt required"}
            if len(jobs) >= MAX_JOBS:
                return {"ok": False, "error": f"Cron job limit reached ({MAX_JOBS}); remove old jobs first."}
            jid = secrets.token_hex(3)
            while any(j["id"] == jid for j in jobs):
                jid = secrets.token_hex(3)
            is_enabled = True if enabled is None else bool(enabled)
            job: dict[str, Any] = {
                "id": jid,
                "name": clean_name,
                "schedule": clean_sched,
                "prompt": clean_prompt,
                "enabled": is_enabled,
                "created": int(time.time()),
                "last_run": None,
            }
            svc_path, timer_path = _write_units(job, sdir)
            jobs.append(job)
            state_io.write_json(path, {"jobs": jobs})
            sys_ok = True
            sys_err = ""
            if run_systemctl:
                _, timer_name = unit_names(jid)
                sys_ok, sys_err = _systemctl(["daemon-reload"])
                if sys_ok and is_enabled:
                    sys_ok, sys_err = _systemctl(["enable", "--now", timer_name])
            out: dict[str, Any] = {
                "ok": True,
                "action": "add",
                "job": dict(job),
                "service_file": str(svc_path),
                "timer_file": str(timer_path),
                "systemd_active": sys_ok if run_systemctl else False,
            }
            if run_systemctl and not sys_ok and sys_err:
                out["systemd_error"] = sys_err[:200]
            return out

        if action == "toggle":
            job, err = _find_job(jobs, job_id, name)
            if err or job is None:
                return {"ok": False, "error": err or "cron job not found"}
            new_enabled = (not bool(job.get("enabled", True))) if enabled is None else bool(enabled)
            job["enabled"] = new_enabled
            _write_units(job, sdir)
            state_io.write_json(path, {"jobs": jobs})
            sys_ok = True
            sys_err = ""
            if run_systemctl:
                _, timer_name = unit_names(job["id"])
                if new_enabled:
                    sys_ok, sys_err = _systemctl(["daemon-reload"])
                    if sys_ok:
                        sys_ok, sys_err = _systemctl(["enable", "--now", timer_name])
                else:
                    sys_ok, sys_err = _systemctl(["disable", "--now", timer_name])
            out = {
                "ok": True,
                "action": "toggle",
                "job": dict(job),
                "enabled": new_enabled,
                "systemd_active": (sys_ok and new_enabled) if run_systemctl else False,
            }
            if run_systemctl and not sys_ok and sys_err:
                out["systemd_error"] = sys_err[:200]
            return out

        if action == "remove":
            job, err = _find_job(jobs, job_id, name)
            if err or job is None:
                return {"ok": False, "error": err or "cron job not found"}
            jid = job["id"]
            if run_systemctl:
                _, timer_name = unit_names(jid)
                _systemctl(["disable", "--now", timer_name])
            _remove_units(jid, sdir)
            if run_systemctl:
                _systemctl(["daemon-reload"])
            kept = [j for j in jobs if j["id"] != jid]
            state_io.write_json(path, {"jobs": kept})
            return {"ok": True, "action": "remove", "removed": dict(job), "count": len(kept)}

    return {"ok": False, "error": "action must be add, list, remove, or toggle"}
