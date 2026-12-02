"""Spotify Full Control (Web API OAuth PKCE + MPRIS instant fallback) & hourly status provider."""

from __future__ import annotations

import json
import shutil
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

import netsafe
from feeds.base import FeedProvider, FeedSnapshot
from feeds.credentials import load_env_file, load_oauth_token, save_oauth_token

SPOTIFY_API = "https://api.spotify.com/v1"
SPOTIFY_TOKEN_URL = "https://accounts.spotify.com/api/token"
SPOTIFY_SCOPES = (
    "user-read-playback-state user-modify-playback-state user-read-currently-playing "
    "playlist-read-private user-library-read user-library-modify"
)


def _refresh_token(config_dir: Path, tok: dict[str, Any]) -> dict[str, Any] | None:
    refresh = tok.get("refresh_token")
    client_id = tok.get("client_id") or load_env_file(config_dir).get("SPOTIFY_CLIENT_ID")
    if not refresh or not client_id:
        return None
    body = urllib.parse.urlencode({
        "grant_type": "refresh_token",
        "refresh_token": refresh,
        "client_id": client_id,
    }).encode("utf-8")
    req = urllib.request.Request(
        SPOTIFY_TOKEN_URL,
        data=body,
        method="POST",
        headers={"Content-Type": "application/x-www-form-urlencoded"},
    )
    with urllib.request.urlopen(req, timeout=10.0) as resp:
        data = json.loads(resp.read(256 * 1024).decode("utf-8"))
    if not isinstance(data, dict) or not data.get("access_token"):
        return None
    updated = {
        **tok,
        "access_token": data["access_token"],
        "refresh_token": data.get("refresh_token", refresh),
        "expires_at": time.time() + int(data.get("expires_in", 3600)) - 60,
        "client_id": client_id,
    }
    save_oauth_token(config_dir, "spotify", updated)
    return updated


def _access_token(config_dir: Path) -> str | None:
    tok = load_oauth_token(config_dir, "spotify")
    if not tok or not tok.get("access_token"):
        return None
    if float(tok.get("expires_at", 0)) <= time.time() + 30:
        refreshed = _refresh_token(config_dir, tok)
        if not refreshed:
            return None
        return str(refreshed["access_token"])
    return str(tok["access_token"])


def spotify_request(
    config_dir: Path,
    method: str,
    path: str,
    *,
    params: dict[str, Any] | None = None,
    body: dict[str, Any] | None = None,
    timeout: float = 10.0,
) -> dict[str, Any]:
    token = _access_token(config_dir)
    if not token:
        return {"ok": False, "error": "Spotify not connected. Run: modex-ctl connect spotify"}
    url = SPOTIFY_API + path
    if params:
        url += "?" + urllib.parse.urlencode({k: v for k, v in params.items() if v is not None})
    netsafe.check_url(url)
    data = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {"Authorization": f"Bearer {token}"}
    if data is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, method=method.upper(), headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read(512 * 1024)
            if not raw:
                return {"ok": True}
            parsed = json.loads(raw.decode("utf-8"))
            return {"ok": True, "data": parsed}
    except urllib.error.HTTPError as exc:
        if exc.code == 204:
            return {"ok": True, "data": None}
        return {"ok": False, "error": f"Spotify HTTP {exc.code}"}
    except Exception as exc:
        return {"ok": False, "error": str(exc)[:160]}


def _mpris_fallback(action: str) -> dict[str, Any]:
    if not shutil.which("playerctl"):
        return {"ok": False, "error": "Spotify not connected and playerctl not installed"}
    mapping = {"play": "play", "pause": "pause", "play-pause": "play-pause", "next": "next", "previous": "previous"}
    cmd = mapping.get(action)
    if action == "status":
        r = subprocess.run(
            ["playerctl", "-p", "spotify", "metadata", "--format", "{{status}}|{{title}}|{{artist}}|{{album}}"],
            capture_output=True, text=True, timeout=3.0, check=False,
        )
        if r.returncode != 0 or not r.stdout.strip():
            return {"ok": True, "playing": False, "source": "mpris"}
        parts = r.stdout.strip().split("|")
        return {
            "ok": True,
            "source": "mpris",
            "playing": parts[0].lower() == "playing",
            "title": parts[1] if len(parts) > 1 else "",
            "artist": parts[2] if len(parts) > 2 else "",
            "album": parts[3] if len(parts) > 3 else "",
        }
    if not cmd:
        return {"ok": False, "error": f"Action '{action}' requires Spotify Web API (run: modex-ctl connect spotify)"}
    r = subprocess.run(["playerctl", "-p", "spotify", cmd], capture_output=True, text=True, timeout=3.0, check=False)
    if r.returncode != 0:
        r = subprocess.run(["playerctl", cmd], capture_output=True, text=True, timeout=3.0, check=False)
    return {"ok": r.returncode == 0, "action": action, "source": "mpris"}


def spotify_control(
    config_dir: Path,
    action: str,
    *,
    query: str = "",
    uri: str = "",
    device_id: str = "",
    state: str = "",
) -> dict[str, Any]:
    """Unified Spotify control: uses Web API when connected, falls back to MPRIS for basic playback."""
    if not _access_token(config_dir):
        return _mpris_fallback(action)

    if action == "status":
        r = spotify_request(config_dir, "GET", "/me/player")
        if not r.get("ok"):
            return r
        d = r.get("data") or {}
        item = d.get("item") or {}
        artists = ", ".join(a.get("name", "") for a in (item.get("artists") or []) if isinstance(a, dict))
        return {
            "ok": True,
            "source": "web_api",
            "playing": bool(d.get("is_playing")),
            "title": str(item.get("name", ""))[:120],
            "artist": artists[:120],
            "album": str((item.get("album") or {}).get("name", ""))[:120],
            "device": str((d.get("device") or {}).get("name", ""))[:60],
            "shuffle": bool(d.get("shuffle_state")),
            "repeat": str(d.get("repeat_state", "off")),
            "uri": str(item.get("uri", "")),
        }
    if action == "play":
        body = None
        if uri:
            body = {"uris": [uri]} if uri.startswith("spotify:track:") else {"context_uri": uri}
        return spotify_request(config_dir, "PUT", "/me/player/play", params={"device_id": device_id or None}, body=body)
    if action == "pause":
        return spotify_request(config_dir, "PUT", "/me/player/pause", params={"device_id": device_id or None})
    if action == "next":
        return spotify_request(config_dir, "POST", "/me/player/next", params={"device_id": device_id or None})
    if action == "previous":
        return spotify_request(config_dir, "POST", "/me/player/previous", params={"device_id": device_id or None})
    if action == "queue":
        if not uri:
            return {"ok": False, "error": "queue requires a spotify track uri"}
        return spotify_request(config_dir, "POST", "/me/player/queue", params={"uri": uri, "device_id": device_id or None})
    if action == "shuffle":
        val = "true" if str(state).lower() in ("on", "true", "1") else "false"
        return spotify_request(config_dir, "PUT", "/me/player/shuffle", params={"state": val})
    if action == "repeat":
        mode = state if state in ("track", "context", "off") else "off"
        return spotify_request(config_dir, "PUT", "/me/player/repeat", params={"state": mode})
    if action == "devices":
        r = spotify_request(config_dir, "GET", "/me/player/devices")
        if not r.get("ok"):
            return r
        devs = [
            {"id": d.get("id"), "name": d.get("name"), "type": d.get("type"), "active": bool(d.get("is_active"))}
            for d in ((r.get("data") or {}).get("devices") or [])
            if isinstance(d, dict)
        ]
        return {"ok": True, "devices": devs}
    if action == "transfer":
        if not device_id:
            return {"ok": False, "error": "transfer requires device_id"}
        return spotify_request(config_dir, "PUT", "/me/player", body={"device_ids": [device_id], "play": True})
    if action == "playlists":
        r = spotify_request(config_dir, "GET", "/me/playlists", params={"limit": 12})
        if not r.get("ok"):
            return r
        pls = [
            {"name": p.get("name"), "uri": p.get("uri"), "tracks": (p.get("tracks") or {}).get("total", 0)}
            for p in ((r.get("data") or {}).get("items") or [])
            if isinstance(p, dict)
        ]
        return {"ok": True, "playlists": pls}
    if action == "search":
        if not query:
            return {"ok": False, "error": "search requires a query"}
        r = spotify_request(config_dir, "GET", "/search", params={"q": query, "type": "track,playlist", "limit": 5})
        if not r.get("ok"):
            return r
        data = r.get("data") or {}
        tracks = [
            {
                "name": t.get("name"),
                "artist": ", ".join(a.get("name", "") for a in (t.get("artists") or [])),
                "uri": t.get("uri"),
            }
            for t in ((data.get("tracks") or {}).get("items") or [])
            if isinstance(t, dict)
        ]
        return {"ok": True, "tracks": tracks}
    if action == "like":
        st = spotify_control(config_dir, "status")
        tid = str(st.get("uri", "")).split(":")[-1]
        if not tid:
            return {"ok": False, "error": "No track currently playing"}
        return spotify_request(config_dir, "PUT", "/me/tracks", params={"ids": tid})
    return {"ok": False, "error": f"Unknown Spotify action: {action}"}


class SpotifyFeedProvider(FeedProvider):
    id = "spotify"
    name = "Spotify"
    interval_sec = 3600
    tainted = False
    requires_auth = True

    def is_configured(self, cfg: dict[str, Any] | None, config_dir: Path) -> bool:
        return load_oauth_token(config_dir, "spotify") is not None

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        st = spotify_control(config_dir, "status")
        pls = spotify_control(config_dir, "playlists")
        if not st.get("ok") and not pls.get("ok"):
            return FeedSnapshot(provider=self.id, status="error", updated_at=time.time(), error=str(st.get("error", "")))
        title = st.get("title", "")
        artist = st.get("artist", "")
        pl_list = pls.get("playlists", []) if pls.get("ok") else []
        summary = f"Playing: {title} — {artist}" if title else f"Spotify idle · {len(pl_list)} playlists"
        return FeedSnapshot(
            provider=self.id,
            status="ok",
            updated_at=time.time(),
            summary=summary,
            data={"playback": st, "playlists": pl_list[:10]},
        )
