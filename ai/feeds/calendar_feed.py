"""Calendar & Reminders hourly sync provider (Google Calendar OAuth / remote .ics / local ai-calendar.json)."""

from __future__ import annotations

import datetime
import json
import re
import time
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

import netsafe
from feeds.base import FeedProvider, FeedSnapshot
from feeds.credentials import load_oauth_token

_ICS_EVENT_RE = re.compile(r"BEGIN:VEVENT(.*?)END:VEVENT", re.S)


def parse_ics_events(ics_text: str, limit: int = 12) -> list[dict[str, str]]:
    events: list[dict[str, str]] = []
    for block in _ICS_EVENT_RE.findall(ics_text):
        summary = ""
        dtstart = ""
        location = ""
        for line in block.splitlines():
            if line.startswith("SUMMARY:"):
                summary = line.split(":", 1)[1].strip()[:120]
            elif line.startswith("DTSTART"):
                dtstart = line.split(":", 1)[1].strip()[:32]
            elif line.startswith("LOCATION:"):
                location = line.split(":", 1)[1].strip()[:80]
        if summary:
            events.append({"title": summary, "start": dtstart, "location": location})
        if len(events) >= limit:
            break
    return events


class CalendarFeedProvider(FeedProvider):
    id = "calendar"
    name = "Calendar & Reminders"
    interval_sec = 3600
    tainted = True
    requires_auth = False

    def is_configured(self, cfg: dict[str, Any] | None, config_dir: Path) -> bool:
        sub = self.config_for(cfg)
        return bool(load_oauth_token(config_dir, "google") or sub.get("icsUrl") or sub.get("local", True))

    def _fetch_google(self, token: dict[str, Any]) -> list[dict[str, str]]:
        now = datetime.datetime.now(datetime.timezone.utc)
        end = now + datetime.timedelta(days=3)
        qs = urllib.parse.urlencode({
            "timeMin": now.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "timeMax": end.strftime("%Y-%m-%dT%H:%M:%SZ"),
            "singleEvents": "true",
            "orderBy": "startTime",
            "maxResults": "10",
        })
        url = f"https://www.googleapis.com/calendar/v3/calendars/primary/events?{qs}"
        netsafe.check_url(url)
        req = urllib.request.Request(url, headers={"Authorization": f"Bearer {token['access_token']}"})
        with urllib.request.urlopen(req, timeout=10.0) as resp:
            data = json.loads(resp.read(512 * 1024).decode("utf-8"))
        out: list[dict[str, str]] = []
        for item in (data.get("items") or [])[:10]:
            st = (item.get("start") or {}).get("dateTime") or (item.get("start") or {}).get("date") or ""
            out.append({
                "title": str(item.get("summary", "(No title)"))[:120],
                "start": str(st)[:32],
                "location": str(item.get("location", ""))[:80],
            })
        return out

    def _load_local(self, state_dir: Path) -> list[dict[str, str]]:
        p = state_dir / "ai-calendar.json"
        if not p.is_file() or p.is_symlink():
            return []
        try:
            items = json.loads(p.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            return []
        if not isinstance(items, list):
            return []
        return [
            {
                "title": str(e.get("title", ""))[:120],
                "start": str(e.get("start", ""))[:32],
                "location": str(e.get("location", ""))[:80],
            }
            for e in items[:10]
            if isinstance(e, dict) and e.get("title")
        ]

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        sub = self.config_for(cfg)
        events: list[dict[str, str]] = []
        tok = load_oauth_token(config_dir, "google")
        if tok and tok.get("access_token"):
            events.extend(self._fetch_google(tok))
        ics_url = str(sub.get("icsUrl", "")).strip()
        if ics_url.startswith("https://"):
            _f, _ct, body = netsafe.fetch_page(ics_url, timeout=10.0)
            events.extend(parse_ics_events(body.decode("utf-8", "replace")))
        events.extend(self._load_local(state_dir))

        summary = (
            f"{len(events)} upcoming: " + " · ".join(f"{e['title']} ({e['start'][:16]})" for e in events[:2])
            if events
            else "No upcoming events"
        )
        return FeedSnapshot(
            provider=self.id,
            status="ok",
            updated_at=time.time(),
            summary=summary,
            data={"events": events[:15], "count": len(events)},
            tainted=bool(tok or ics_url),
        )
