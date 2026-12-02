"""Public Transit / Commute Departures provider for Verkehrsverbund Steiermark (Verbundlinie) OGD TRIAS API.

Spec: https://www.verbundlinie.at/de/kundenservice/weitere-infostellen/faqs-hilfe/faq-zur-ogd-service-schnittstelle-trias
Uses standard TRIAS 1.2 XML `StopEventRequest` / `StopEventResponse` over HTTPS with stdlib `xml.etree.ElementTree`.
"""

from __future__ import annotations

import datetime
import os
import time
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any
from xml.sax.saxutils import escape

import netsafe
from feeds.base import FeedProvider, FeedSnapshot

DEFAULT_TRIAS_URL = "https://ogd.verbundlinie.at/trias"
DEFAULT_REQUESTOR_REF = "ModexDesktopOGD"
TRIAS_NS = "http://www.vdv.de/trias"
SIRI_NS = "http://www.siri.org.uk/siri"


def build_stop_event_request(
    stop_ref: str,
    *,
    requestor_ref: str = DEFAULT_REQUESTOR_REF,
    num_results: int = 8,
    now_utc: datetime.datetime | None = None,
) -> bytes:
    """Build a TRIAS 1.2 StopEventRequest XML payload for a Verbundlinie stop point ref."""
    ts = (now_utc or datetime.datetime.now(datetime.timezone.utc)).strftime("%Y-%m-%dT%H:%M:%SZ")
    ref_esc = escape(stop_ref.strip())
    req_esc = escape(requestor_ref.strip() or DEFAULT_REQUESTOR_REF)
    n = max(1, min(20, int(num_results)))
    xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<Trias version="1.2" xmlns="{TRIAS_NS}" xmlns:siri="{SIRI_NS}">
  <ServiceRequest>
    <siri:RequestTimestamp>{ts}</siri:RequestTimestamp>
    <siri:RequestorRef>{req_esc}</siri:RequestorRef>
    <RequestPayload>
      <StopEventRequest>
        <Location>
          <LocationRef>
            <StopPointRef>{ref_esc}</StopPointRef>
          </LocationRef>
          <DepArrTime>{ts}</DepArrTime>
        </Location>
        <Params>
          <NumberOfResults>{n}</NumberOfResults>
          <StopEventType>departure</StopEventType>
          <IncludeRealtimeData>true</IncludeRealtimeData>
        </Params>
      </StopEventRequest>
    </RequestPayload>
  </ServiceRequest>
</Trias>"""
    return xml.encode("utf-8")


def _parse_iso(ts: str) -> datetime.datetime | None:
    s = ts.strip()
    if not s:
        return None
    if s.endswith("Z"):
        s = s[:-1] + "+00:00"
    try:
        return datetime.datetime.fromisoformat(s)
    except ValueError:
        return None


def _text_any_ns(parent: ET.Element, local_name: str) -> str:
    for el in parent.iter():
        tag = el.tag.rsplit("}", 1)[-1]
        if tag == local_name:
            txt = " ".join("".join(el.itertext()).split()).strip()
            if txt:
                return txt
    return ""


def parse_trias_stop_events(xml_bytes: bytes) -> list[dict[str, Any]]:
    """Parse TRIAS StopEventResponse XML into a clean list of departure dicts."""
    root = ET.fromstring(xml_bytes)
    departures: list[dict[str, Any]] = []
    for res in root.iter():
        if res.tag.rsplit("}", 1)[-1] != "StopEventResult":
            continue
        line = _text_any_ns(res, "PublishedLineName") or _text_any_ns(res, "LineRef")
        dest = _text_any_ns(res, "DestinationText")
        bay = _text_any_ns(res, "PlannedBay")
        scheduled = _text_any_ns(res, "TimetabledTime")
        estimated = _text_any_ns(res, "EstimatedTime")
        cancelled = _text_any_ns(res, "Cancelled").lower() == "true"

        dt_sched = _parse_iso(scheduled)
        dt_est = _parse_iso(estimated)
        delay_min: int | None = None
        if dt_sched and dt_est:
            delay_min = int(round((dt_est - dt_sched).total_seconds() / 60.0))

        effective = estimated or scheduled
        dt_eff = dt_est or dt_sched
        hhmm = dt_eff.astimezone().strftime("%H:%M") if dt_eff else effective[11:16]

        if line or dest or effective:
            departures.append({
                "line": line[:24],
                "destination": dest[:80],
                "scheduled": scheduled,
                "estimated": estimated or scheduled,
                "time": hhmm,
                "delayMin": delay_min,
                "platform": bay[:16],
                "cancelled": cancelled,
                "realtime": bool(estimated),
            })
    return departures


class TransitFeedProvider(FeedProvider):
    id = "transit"
    name = "Verbundlinie Transit (TRIAS)"
    interval_sec = 3600
    tainted = False
    requires_auth = False

    def is_configured(self, cfg: dict[str, Any] | None, config_dir: Path) -> bool:
        sub = self.config_for(cfg)
        return bool(str(sub.get("stopRef", "")).strip())

    def _post_trias(self, url: str, payload: bytes, timeout: float = 10.0) -> bytes:
        netsafe.check_url(url)
        req = urllib.request.Request(
            url,
            data=payload,
            method="POST",
            headers={"Content-Type": "application/xml; charset=utf-8", "User-Agent": "Modex/1.0"},
        )
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return resp.read(2 * 1024 * 1024)

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        sub = self.config_for(cfg)
        stop_ref = str(sub.get("stopRef", "")).strip()
        stop_name = str(sub.get("stopName") or stop_ref)[:80]
        url = str(sub.get("url") or DEFAULT_TRIAS_URL).strip()
        req_ref = os.environ.get("VERBAND_TRIAS_KEY") or str(sub.get("requestorRef") or DEFAULT_REQUESTOR_REF)
        num = int(sub.get("numResults", 8))

        payload = build_stop_event_request(stop_ref, requestor_ref=req_ref, num_results=num)
        xml_bytes = self._post_trias(url, payload)
        deps = parse_trias_stop_events(xml_bytes)

        if not deps:
            return FeedSnapshot(
                provider=self.id,
                status="ok",
                updated_at=time.time(),
                summary=f"{stop_name}: no upcoming departures",
                data={"stopRef": stop_ref, "stopName": stop_name, "departures": []},
            )

        next_strs = []
        for d in deps[:3]:
            delay_s = f" (+{d['delayMin']}m)" if isinstance(d.get("delayMin"), int) and d["delayMin"] > 0 else ""
            next_strs.append(f"{d['line']} {d['destination']} {d['time']}{delay_s}")
        return FeedSnapshot(
            provider=self.id,
            status="ok",
            updated_at=time.time(),
            summary=f"{stop_name}: " + " · ".join(next_strs),
            data={"stopRef": stop_ref, "stopName": stop_name, "departures": deps},
        )
