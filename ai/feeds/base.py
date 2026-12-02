"""Uniform FeedProvider framework, atomic 0600 JSON snapshot cache, and FeedManager.

Every hourly-polled API (weather, Spotify, news, finance, Arch pulse, calendar, GitHub,
email, Verbundlinie transit) implements `FeedProvider` and caches its latest snapshot in
`$MODEX_STATE_DIR/feeds/<provider>.json`, plus a combined `$MODEX_STATE_DIR/feeds/index.json`
for instant, zero-cost reading by both the AI harness and `shared/Feeds.qml`.
"""

from __future__ import annotations

import json
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import state_io


@dataclass
class FeedSnapshot:
    provider: str
    status: str = "ok"          # "ok" | "unconfigured" | "error"
    updated_at: float = 0.0
    summary: str = ""
    data: dict[str, Any] = field(default_factory=dict)
    tainted: bool = False
    error: str = ""

    def to_dict(self) -> dict[str, Any]:
        return {
            "provider": self.provider,
            "status": self.status,
            "updatedAt": self.updated_at or time.time(),
            "summary": self.summary[:400],
            "data": self.data,
            "tainted": self.tainted,
            "error": self.error[:240],
        }


class FeedProvider:
    """Base contract for all hourly-polled Modex API providers."""

    id: str = ""
    name: str = ""
    interval_sec: int = 3600
    tainted: bool = False
    requires_auth: bool = False

    def config_for(self, cfg: dict[str, Any] | None) -> dict[str, Any]:
        ai = cfg.get("ai") if isinstance(cfg, dict) else None
        feeds = ai.get("feeds") if isinstance(ai, dict) else None
        sub = feeds.get(self.id) if isinstance(feeds, dict) else None
        return sub if isinstance(sub, dict) else {}

    def is_enabled(self, cfg: dict[str, Any] | None) -> bool:
        sub = self.config_for(cfg)
        return sub.get("enabled", True) is not False

    def is_configured(self, cfg: dict[str, Any] | None, config_dir: Path) -> bool:
        return True

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        raise NotImplementedError

    def summary_for_context(self, snap: FeedSnapshot) -> str:
        return snap.summary

    def status(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> dict[str, Any]:
        snap = read_snapshot(state_dir, self.id)
        return {
            "id": self.id,
            "name": self.name,
            "enabled": self.is_enabled(cfg),
            "configured": self.is_configured(cfg, config_dir),
            "requiresAuth": self.requires_auth,
            "intervalSec": self.interval_sec,
            "status": snap.get("status", "idle") if snap else ("unconfigured" if not self.is_configured(cfg, config_dir) else "idle"),
            "updatedAt": snap.get("updatedAt", 0) if snap else 0,
            "summary": snap.get("summary", "") if snap else "",
            "error": snap.get("error", "") if snap else "",
        }


def feeds_dir(state_dir: Path) -> Path:
    d = state_dir / "feeds"
    d.mkdir(parents=True, exist_ok=True)
    return d


def write_snapshot(state_dir: Path, snap: FeedSnapshot) -> Path:
    path = feeds_dir(state_dir) / f"{snap.provider}.json"
    state_io.atomic_write(path, json.dumps(snap.to_dict(), ensure_ascii=False, indent=2) + "\n", mode=0o600)
    return path


def read_snapshot(state_dir: Path, provider_id: str) -> dict[str, Any] | None:
    path = state_dir / "feeds" / f"{provider_id}.json"
    try:
        if path.is_symlink() or not path.is_file():
            return None
        obj = json.loads(path.read_text(encoding="utf-8"))
        return obj if isinstance(obj, dict) else None
    except (OSError, json.JSONDecodeError, UnicodeDecodeError):
        return None


class FeedManager:
    """Registry and poller for all FeedProviders."""

    def __init__(self, providers: list[FeedProvider] | None = None) -> None:
        self._providers: dict[str, FeedProvider] = {}
        for p in providers or []:
            self.register(p)

    def register(self, provider: FeedProvider) -> None:
        self._providers[provider.id] = provider

    def get(self, provider_id: str) -> FeedProvider | None:
        return self._providers.get(provider_id)

    def all_providers(self) -> list[FeedProvider]:
        return list(self._providers.values())

    def poll_one(
        self,
        provider_id: str,
        cfg: dict[str, Any] | None,
        state_dir: Path,
        config_dir: Path,
    ) -> FeedSnapshot:
        prov = self._providers.get(provider_id)
        if prov is None:
            return FeedSnapshot(provider=provider_id, status="error", updated_at=time.time(), error="unknown provider")
        if not prov.is_enabled(cfg):
            snap = FeedSnapshot(provider=prov.id, status="unconfigured", updated_at=time.time(), summary="disabled")
            write_snapshot(state_dir, snap)
            return snap
        if not prov.is_configured(cfg, config_dir):
            snap = FeedSnapshot(provider=prov.id, status="unconfigured", updated_at=time.time(), summary="not configured")
            write_snapshot(state_dir, snap)
            return snap
        try:
            snap = prov.poll(cfg, state_dir, config_dir)
            snap.provider = prov.id
            snap.tainted = snap.tainted or prov.tainted
            if not snap.updated_at:
                snap.updated_at = time.time()
        except Exception as exc:
            snap = FeedSnapshot(
                provider=prov.id,
                status="error",
                updated_at=time.time(),
                tainted=prov.tainted,
                error=str(exc)[:200],
            )
        write_snapshot(state_dir, snap)
        self.write_index(cfg, state_dir, config_dir)
        return snap

    def poll_all(
        self,
        cfg: dict[str, Any] | None,
        state_dir: Path,
        config_dir: Path,
        *,
        only_due: bool = False,
    ) -> dict[str, FeedSnapshot]:
        now = time.time()
        results: dict[str, FeedSnapshot] = {}
        for pid, prov in self._providers.items():
            if only_due:
                prev = read_snapshot(state_dir, pid)
                last = float(prev.get("updatedAt", 0)) if prev else 0.0
                if prev and prev.get("status") == "ok" and (now - last) < prov.interval_sec:
                    continue
            results[pid] = self.poll_one(pid, cfg, state_dir, config_dir)
        self.write_index(cfg, state_dir, config_dir)
        return results

    def status_all(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> list[dict[str, Any]]:
        return [p.status(cfg, state_dir, config_dir) for p in self._providers.values()]

    def write_index(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> Path:
        payload = {
            "updatedAt": time.time(),
            "providers": self.status_all(cfg, state_dir, config_dir),
            "snapshots": {
                pid: snap
                for pid in self._providers
                if (snap := read_snapshot(state_dir, pid)) is not None
            },
        }
        path = feeds_dir(state_dir) / "index.json"
        state_io.atomic_write(path, json.dumps(payload, ensure_ascii=False, indent=2) + "\n", mode=0o600)
        return path
