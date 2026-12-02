"""GitHub Activity hourly provider: unread notifications & assigned open issues/PRs (PAT in ai.env, tainted)."""

from __future__ import annotations

import json
import time
import urllib.request
from pathlib import Path
from typing import Any

import netsafe
from feeds.base import FeedProvider, FeedSnapshot
from feeds.credentials import load_env_file


class GitHubFeedProvider(FeedProvider):
    id = "github"
    name = "GitHub Activity"
    interval_sec = 3600
    tainted = True
    requires_auth = True

    def is_configured(self, cfg: dict[str, Any] | None, config_dir: Path) -> bool:
        return bool(load_env_file(config_dir).get("GITHUB_TOKEN"))

    def _get(self, token: str, path: str) -> Any:
        url = f"https://api.github.com{path}"
        netsafe.check_url(url)
        req = urllib.request.Request(
            url,
            headers={
                "Authorization": f"Bearer {token}",
                "Accept": "application/vnd.github+json",
                "User-Agent": "Modex/1.0",
            },
        )
        with urllib.request.urlopen(req, timeout=10.0) as resp:
            return json.loads(resp.read(512 * 1024).decode("utf-8"))

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        token = load_env_file(config_dir).get("GITHUB_TOKEN", "")
        raw_notifs = self._get(token, "/notifications?per_page=10")
        raw_issues = self._get(token, "/issues?filter=assigned&state=open&per_page=10")

        notifs = [
            {
                "repo": str((n.get("repository") or {}).get("full_name", ""))[:80],
                "title": str((n.get("subject") or {}).get("title", ""))[:140],
                "type": str((n.get("subject") or {}).get("type", ""))[:24],
                "reason": str(n.get("reason", ""))[:24],
            }
            for n in (raw_notifs if isinstance(raw_notifs, list) else [])[:10]
            if isinstance(n, dict)
        ]
        issues = [
            {
                "repo": str((i.get("repository") or {}).get("full_name", ""))[:80],
                "number": i.get("number"),
                "title": str(i.get("title", ""))[:140],
                "isPr": "pull_request" in i,
            }
            for i in (raw_issues if isinstance(raw_issues, list) else [])[:10]
            if isinstance(i, dict)
        ]
        summary = f"{len(notifs)} unread notifications · {len(issues)} assigned issues/PRs"
        return FeedSnapshot(
            provider=self.id,
            status="ok",
            updated_at=time.time(),
            summary=summary,
            data={"notifications": notifs, "issues": issues, "unreadCount": len(notifs)},
            tainted=True,
        )
