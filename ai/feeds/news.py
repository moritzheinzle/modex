"""News & RSS/Atom + Hacker News hourly feed provider (zero API key, untrusted external text)."""

from __future__ import annotations

import time
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

import netsafe
from feeds.base import FeedProvider, FeedSnapshot


DEFAULT_RSS_SOURCES = [
    {"name": "Tagesschau", "url": "https://www.tagesschau.de/infoservices/alle-meldungen-100~rss2.xml"},
    {"name": "Hacker News", "url": "https://hnrss.org/frontpage?count=8"},
]


def parse_rss_atom(xml_bytes: bytes, source_name: str, limit: int = 6) -> list[dict[str, str]]:
    """Parse RSS 2.0 or Atom XML into sanitized headline dicts."""
    root = ET.fromstring(xml_bytes)
    items: list[dict[str, str]] = []

    # RSS 2.0: channel/item
    for el in root.findall(".//item"):
        title = " ".join((el.findtext("title") or "").split())[:180]
        link = (el.findtext("link") or "").strip()[:300]
        pub = (el.findtext("pubDate") or "").strip()[:64]
        if title and (not link or link.startswith("https://") or link.startswith("http://")):
            items.append({"source": source_name, "title": title, "url": link, "published": pub})
        if len(items) >= limit:
            return items

    # Atom: {http://www.w3.org/2005/Atom}entry
    ns = {"a": "http://www.w3.org/2005/Atom"}
    for el in root.findall(".//a:entry", ns):
        title = " ".join((el.findtext("a:title", default="", namespaces=ns) or "").split())[:180]
        link_el = el.find("a:link", ns)
        link = (link_el.attrib.get("href", "") if link_el is not None else "").strip()[:300]
        pub = (el.findtext("a:updated", default="", namespaces=ns) or "").strip()[:64]
        if title and (not link or link.startswith("https://") or link.startswith("http://")):
            items.append({"source": source_name, "title": title, "url": link, "published": pub})
        if len(items) >= limit:
            break
    return items


class NewsFeedProvider(FeedProvider):
    id = "news"
    name = "News & RSS Feeds"
    interval_sec = 3600
    tainted = True
    requires_auth = False

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        sub = self.config_for(cfg)
        raw_sources = sub.get("sources")
        sources = raw_sources if isinstance(raw_sources, list) and raw_sources else DEFAULT_RSS_SOURCES
        per_source = max(1, min(10, int(sub.get("perSource", 5))))

        headlines: list[dict[str, str]] = []
        errors: list[str] = []
        for src in sources[:8]:
            if not isinstance(src, dict):
                continue
            url = str(src.get("url", "")).strip()
            sname = str(src.get("name", "Feed"))[:40]
            if not url.startswith("https://"):
                continue
            try:
                _final, _ctype, body = netsafe.fetch_page(url, timeout=10.0)
                headlines.extend(parse_rss_atom(body, sname, limit=per_source))
            except Exception as exc:
                errors.append(f"{sname}: {exc}")

        if not headlines and errors:
            return FeedSnapshot(
                provider=self.id, status="error", updated_at=time.time(), tainted=True, error="; ".join(errors)[:200]
            )
        top = [h["title"] for h in headlines[:3]]
        summary = f"{len(headlines)} headlines: " + " | ".join(top) if top else "No headlines"
        return FeedSnapshot(
            provider=self.id,
            status="ok",
            updated_at=time.time(),
            summary=summary,
            data={"items": headlines[:24], "count": len(headlines)},
            tainted=True,
        )
