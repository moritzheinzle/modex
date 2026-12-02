"""Arch Linux & System Pulse hourly provider: pending pacman/AUR updates, Arch News RSS, disk & systemd health."""

from __future__ import annotations

import shutil
import subprocess
import time
from pathlib import Path
from typing import Any

import netsafe
from feeds.base import FeedProvider, FeedSnapshot
from feeds.news import parse_rss_atom

ARCH_NEWS_URL = "https://archlinux.org/feeds/news/"


def _run_lines(argv: list[str], timeout: float = 12.0) -> list[str]:
    if not shutil.which(argv[0]):
        return []
    try:
        r = subprocess.run(argv, capture_output=True, text=True, timeout=timeout, check=False)
    except (OSError, subprocess.SubprocessError):
        return []
    if r.returncode not in (0, 2):  # checkupdates exits 2 when 0 updates
        return []
    return [line.strip() for line in r.stdout.splitlines() if line.strip()]


class ArchPulseFeedProvider(FeedProvider):
    id = "arch_pulse"
    name = "Arch Linux & System Pulse"
    interval_sec = 3600
    tainted = True  # Arch News RSS comes from external web
    requires_auth = False

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        pacman_updates = _run_lines(["checkupdates"]) or _run_lines(["pacman", "-Qu"])
        aur_updates = _run_lines(["yay", "-Qua"]) or _run_lines(["paru", "-Qua"])

        failed_units = [
            line.split()[0]
            for line in _run_lines(["systemctl", "--user", "--failed", "--no-legend", "--plain"])
            if line.split()
        ]
        du = shutil.disk_usage("/")
        disk_pct = round((du.used / max(1, du.total)) * 100.0, 1)

        news: list[dict[str, str]] = []
        try:
            _final, _ctype, body = netsafe.fetch_page(ARCH_NEWS_URL, timeout=8.0)
            news = parse_rss_atom(body, "Arch News", limit=4)
        except Exception:
            pass

        total_updates = len(pacman_updates) + len(aur_updates)
        parts = [f"{total_updates} updates ({len(pacman_updates)} repo, {len(aur_updates)} AUR)"]
        parts.append(f"disk {disk_pct}%")
        if failed_units:
            parts.append(f"{len(failed_units)} failed user units")
        if news:
            parts.append(f"Arch News: {news[0]['title'][:60]}")

        return FeedSnapshot(
            provider=self.id,
            status="ok",
            updated_at=time.time(),
            summary=" · ".join(parts),
            data={
                "pacmanCount": len(pacman_updates),
                "aurCount": len(aur_updates),
                "totalUpdates": total_updates,
                "sampleUpdates": (pacman_updates[:10] + aur_updates[:5]),
                "diskUsedPct": disk_pct,
                "failedUnits": failed_units[:10],
                "archNews": news,
            },
            tainted=bool(news),
        )
