"""Email Inbox Digest hourly provider (IMAP SSL via stdlib imaplib, strictly tainted untrusted content)."""

from __future__ import annotations

import email
import email.header
import imaplib
import time
from pathlib import Path
from typing import Any

from feeds.base import FeedProvider, FeedSnapshot
from feeds.credentials import load_env_file


def _decode_hdr(raw: str | None) -> str:
    if not raw:
        return ""
    parts = email.header.decode_header(raw)
    out: list[str] = []
    for chunk, enc in parts:
        if isinstance(chunk, bytes):
            out.append(chunk.decode(enc or "utf-8", errors="replace"))
        else:
            out.append(str(chunk))
    return " ".join("".join(out).split())[:140]


class EmailFeedProvider(FeedProvider):
    id = "email"
    name = "Email Inbox Digest"
    interval_sec = 3600
    tainted = True
    requires_auth = True

    def is_configured(self, cfg: dict[str, Any] | None, config_dir: Path) -> bool:
        env = load_env_file(config_dir)
        return bool(env.get("EMAIL_IMAP_HOST") and env.get("EMAIL_USER") and env.get("EMAIL_PASS"))

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        env = load_env_file(config_dir)
        host = env["EMAIL_IMAP_HOST"]
        port = int(env.get("EMAIL_IMAP_PORT", "993"))
        user = env["EMAIL_USER"]
        password = env["EMAIL_PASS"]

        messages: list[dict[str, str]] = []
        unread_count = 0
        with imaplib.IMAP4_SSL(host, port, timeout=10.0) as imap:
            imap.login(user, password)
            imap.select("INBOX", readonly=True)
            typ, data = imap.search(None, "UNSEEN")
            if typ == "OK" and data and data[0]:
                ids = data[0].split()
                unread_count = len(ids)
                for mid in reversed(ids[-8:]):
                    ftyp, fdata = imap.fetch(mid, "(BODY.PEEK[HEADER.FIELDS (FROM SUBJECT DATE)])")
                    if ftyp != "OK" or not fdata or not isinstance(fdata[0], tuple):
                        continue
                    msg = email.message_from_bytes(fdata[0][1])
                    messages.append({
                        "from": _decode_hdr(msg.get("From")),
                        "subject": _decode_hdr(msg.get("Subject")),
                        "date": _decode_hdr(msg.get("Date"))[:40],
                    })

        summary = (
            f"{unread_count} unread: " + " · ".join(f"{m['from'][:28]}: {m['subject'][:48]}" for m in messages[:2])
            if messages
            else f"{unread_count} unread emails"
        )
        return FeedSnapshot(
            provider=self.id,
            status="ok",
            updated_at=time.time(),
            summary=summary,
            data={"unreadCount": unread_count, "recent": messages},
            tainted=True,
        )
