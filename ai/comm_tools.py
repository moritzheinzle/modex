"""Validated communication and calendar helpers: WhatsApp, email drafts, and local/ICS calendar.

Pure Python + atomic state I/O without spawning processes directly (spawning lives in modex_ai.py).
"""

from __future__ import annotations

import re
import secrets
import time
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from typing import Any
from urllib.parse import quote

import state_io

MAX_EVENTS = 200
_EMAIL_RE = re.compile(r"^[A-Za-z0-9._%+\-]{1,64}@[A-Za-z0-9.\-]{1,253}\.[A-Za-z]{2,24}$")
_DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
_TIME_RE = re.compile(r"^([01]\d|2[0-3]):([0-5]\d)$")


# ---------------------------------------------------------------- WhatsApp

def clean_phone(phone: str | None) -> str | None:
    """Normalize a phone number to international digits only (7..15 digits), or None."""
    if not isinstance(phone, str) or not phone.strip():
        return None
    s = phone.strip()
    if s.startswith("00"):
        s = s[2:]
    digits = re.sub(r"[^0-9]", "", s)
    if 7 <= len(digits) <= 15:
        return digits
    return None


def build_whatsapp_draft(recipient: str, message: str, phone: str | None = None) -> dict[str, Any]:
    """Validate and build a WhatsApp Web compose URL + card metadata."""
    rec = (recipient or "").strip()[:80]
    msg = (message or "").strip()[:2000]
    if not rec and not phone:
        return {"ok": False, "error": "recipient or phone required"}
    if not msg:
        return {"ok": False, "error": "message required"}
    digits = clean_phone(phone)
    if phone and not digits:
        return {"ok": False, "error": "phone must contain 7-15 digits (include country code, e.g. +43...)"}
    if digits:
        url = f"https://web.whatsapp.com/send?phone={digits}&text={quote(msg, safe='')}"
    else:
        url = "https://web.whatsapp.com/"
    return {
        "ok": True,
        "recipient": rec or f"+{digits}",
        "phone": digits,
        "message": msg,
        "url": url,
    }


# ---------------------------------------------------------------- Email

def _validate_emails(raw: str | None) -> tuple[list[str], str | None]:
    if not raw or not raw.strip():
        return [], None
    addrs = [p.strip() for p in re.split(r"[,;]+", raw) if p.strip()]
    if not addrs or len(addrs) > 10:
        return [], "between 1 and 10 email addresses required"
    for a in addrs:
        if re.search(r"[\x00-\x20\x7f<>\"'\\]", a) or not _EMAIL_RE.fullmatch(a):
            return [], f"invalid email address: {a[:40]}"
    return addrs, None


def build_email_draft(to: str, subject: str, body: str, cc: str | None = None) -> dict[str, Any]:
    """Validate and build a mailto: URI and Thunderbird -compose argument string."""
    to_list, err = _validate_emails(to)
    if err or not to_list:
        return {"ok": False, "error": err or "valid recipient email address required"}
    cc_list, err = _validate_emails(cc)
    if err:
        return {"ok": False, "error": f"cc: {err}"}
    subj = (subject or "").replace("\r", " ").replace("\n", " ").strip()[:200]
    text = (body or "").strip()[:4000]
    if not subj and not text:
        return {"ok": False, "error": "subject or body required"}

    to_str = ",".join(to_list)
    params = []
    if cc_list:
        params.append(f"cc={quote(','.join(cc_list), safe='@,')}")
    if subj:
        params.append(f"subject={quote(subj, safe='')}")
    if text:
        params.append(f"body={quote(text, safe='')}")
    mailto = f"mailto:{to_str}" + ("?" + "&".join(params) if params else "")

    # Thunderbird -compose uses single-quoted values; escape single quotes safely
    def _tb_val(v: str) -> str:
        return "'" + v.replace("'", "''") + "'"

    tb_parts = [f"to={_tb_val(to_str)}"]
    if cc_list:
        tb_parts.append(f"cc={_tb_val(','.join(cc_list))}")
    if subj:
        tb_parts.append(f"subject={_tb_val(subj)}")
    if text:
        tb_parts.append(f"body={_tb_val(text)}")

    return {
        "ok": True,
        "to": to_list,
        "cc": cc_list,
        "subject": subj,
        "body": text,
        "mailto": mailto,
        "thunderbird_compose": ",".join(tb_parts),
    }


# ---------------------------------------------------------------- Calendar

def _cal_path(state_dir: Path) -> Path:
    return Path(state_dir) / "ai-calendar.json"


def _load_events(state_dir: Path) -> list[dict[str, Any]]:
    d = state_io.read_json(_cal_path(state_dir), {})
    raw = d.get("events") if isinstance(d, dict) else None
    out = []
    for ev in (raw or []):
        if isinstance(ev, dict) and isinstance(ev.get("title"), str) and isinstance(ev.get("date"), str):
            out.append(ev)
    return out


def _sort_key(ev: dict[str, Any]) -> tuple[str, str, str]:
    return (ev.get("date", ""), ev.get("start_time") or "00:00", ev.get("title", "").lower())


def _ics_escape(text: str) -> str:
    return text.replace("\\", "\\\\").replace(";", "\\;").replace(",", "\\,").replace("\r\n", "\\n").replace("\n", "\\n")


def write_ics_file(ev: dict[str, Any], state_dir: Path) -> Path:
    """Write a standards-compliant RFC 5545 .ics file for one event."""
    cal_dir = Path(state_dir) / "calendar"
    cal_dir.mkdir(parents=True, exist_ok=True)
    eid = re.sub(r"[^a-zA-Z0-9_-]", "", str(ev.get("id") or secrets.token_hex(4))) or "event"
    d_obj = date.fromisoformat(ev["date"])
    st = ev.get("start_time")
    dur = int(ev.get("duration_min") or 60)
    now_utc = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")

    lines = [
        "BEGIN:VCALENDAR",
        "VERSION:2.0",
        "PRODID:-//Modex//AI Calendar//EN",
        "BEGIN:VEVENT",
        f"UID:modex-{eid}@local",
        f"DTSTAMP:{now_utc}",
    ]
    if st and _TIME_RE.fullmatch(st):
        hh, mm = map(int, st.split(":"))
        start_dt = datetime(d_obj.year, d_obj.month, d_obj.day, hh, mm)
        end_dt = start_dt + timedelta(minutes=dur)
        lines.append(f"DTSTART:{start_dt.strftime('%Y%m%dT%H%M%S')}")
        lines.append(f"DTEND:{end_dt.strftime('%Y%m%dT%H%M%S')}")
    else:
        next_d = d_obj + timedelta(days=1)
        lines.append(f"DTSTART;VALUE=DATE:{d_obj.strftime('%Y%m%d')}")
        lines.append(f"DTEND;VALUE=DATE:{next_d.strftime('%Y%m%d')}")

    lines.append(f"SUMMARY:{_ics_escape(ev['title'])}")
    if ev.get("location"):
        lines.append(f"LOCATION:{_ics_escape(ev['location'])}")
    if ev.get("notes"):
        lines.append(f"DESCRIPTION:{_ics_escape(ev['notes'])}")
    lines += ["END:VEVENT", "END:VCALENDAR", ""]

    out = cal_dir / f"{eid}.ics"
    state_io.atomic_write(out, "\r\n".join(lines), mode=0o600)
    return out


def calendar_event(
    action: str,
    state_dir: Path,
    *,
    title: str | None = None,
    event_date: str | None = None,
    start_time: str | None = None,
    duration_min: int = 60,
    location: str | None = None,
    notes: str | None = None,
    range_name: str | None = None,
    query: str | None = None,
    today: date | None = None,
) -> dict[str, Any]:
    """Manage local calendar events: add, list, remove."""
    path = _cal_path(state_dir)
    ref_day = today or date.today()

    with state_io.locked(path):
        events = _load_events(state_dir)

        if action == "add":
            t = (title or "").strip()[:120]
            if not t:
                return {"ok": False, "error": "title required"}
            ds = (event_date or "").strip()
            if not _DATE_RE.fullmatch(ds):
                return {"ok": False, "error": "date must be YYYY-MM-DD"}
            try:
                date.fromisoformat(ds)
            except ValueError:
                return {"ok": False, "error": f"invalid calendar date: {ds}"}
            st = (start_time or "").strip() or None
            if st is not None and not _TIME_RE.fullmatch(st):
                return {"ok": False, "error": "start_time must be HH:MM (24h)"}
            dur = max(5, min(1440, int(duration_min or 60)))
            loc = (location or "").strip()[:120]
            nt = (notes or "").strip()[:400]
            if len(events) >= MAX_EVENTS:
                return {"ok": False, "error": "Calendar event list is full; remove old events first."}
            ev: dict[str, Any] = {
                "id": secrets.token_hex(3),
                "title": t,
                "date": ds,
                "start_time": st,
                "duration_min": dur,
                "location": loc,
                "notes": nt,
                "created": int(time.time()),
            }
            events.append(ev)
            events.sort(key=_sort_key)
            state_io.write_json(path, {"events": events})
            return {"ok": True, "action": "add", "event": ev}

        if action == "remove":
            q = (query or title or "").strip().lower()
            if not q:
                return {"ok": False, "error": "query (title substring or id) required"}
            events.sort(key=_sort_key)
            if re.fullmatch(r"\d{1,3}", q) and 1 <= int(q) <= len(events):
                removed = [events.pop(int(q) - 1)]
            else:
                removed = [e for e in events if q == str(e.get("id", "")).lower() or q in e["title"].lower()]
                events = [e for e in events if e not in removed]
            if not removed:
                return {"ok": False, "error": f"No calendar event matching '{q}'"}
            state_io.write_json(path, {"events": events})
            return {"ok": True, "action": "remove", "removed": [e["title"] for e in removed], "count": len(removed)}

        if action == "list":
            events.sort(key=_sort_key)
            rng = (range_name or "week").strip().lower()
            if event_date and _DATE_RE.fullmatch(event_date.strip()):
                want = event_date.strip()
                filtered = [e for e in events if e["date"] == want]
            elif rng == "today":
                want = ref_day.isoformat()
                filtered = [e for e in events if e["date"] == want]
            elif rng == "tomorrow":
                want = (ref_day + timedelta(days=1)).isoformat()
                filtered = [e for e in events if e["date"] == want]
            elif rng == "all":
                filtered = events
            else:
                lo = ref_day.isoformat()
                hi = (ref_day + timedelta(days=7)).isoformat()
                filtered = [e for e in events if lo <= e["date"] <= hi]
            return {"ok": True, "action": "list", "range": rng, "events": filtered[:20], "total": len(filtered)}

    return {"ok": False, "error": "action must be add, list, or remove"}


def upcoming_calendar_context(state_dir: Path, today: date | None = None, limit: int = 6) -> list[dict[str, Any]]:
    """Compact list of today & tomorrow's events for prompt context (zero network)."""
    ref_day = today or date.today()
    lo = ref_day.isoformat()
    hi = (ref_day + timedelta(days=2)).isoformat()
    events = [e for e in _load_events(state_dir) if lo <= e["date"] <= hi]
    events.sort(key=_sort_key)
    return [
        {
            "date": e["date"],
            "time": e.get("start_time") or "all-day",
            "title": e["title"][:60],
            **({"location": e["location"][:40]} if e.get("location") else {}),
        }
        for e in events[:limit]
    ]
