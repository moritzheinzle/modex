"""Weather, Air Quality (AQI/PM2.5), UV index & 4-day Forecast provider (Open-Meteo, zero API key)."""

from __future__ import annotations

import json
import time
import urllib.parse
from pathlib import Path
from typing import Any

import netsafe
import widgets_tools
from feeds.base import FeedProvider, FeedSnapshot


class WeatherFeedProvider(FeedProvider):
    id = "weather"
    name = "Weather & Air Quality"
    interval_sec = 3600
    tainted = False
    requires_auth = False

    def _fetch_air_quality(self, lat: float, lon: float) -> dict[str, Any]:
        qs = urllib.parse.urlencode({
            "latitude": f"{lat:.4f}",
            "longitude": f"{lon:.4f}",
            "current": "european_aqi,pm2_5,uv_index",
            "timezone": "auto",
        })
        url = f"https://air-quality-api.open-meteo.com/v1/air-quality?{qs}"
        raw = netsafe.fetch_json(url, timeout=8.0)
        cur = raw.get("current") if isinstance(raw, dict) else None
        if not isinstance(cur, dict):
            return {}
        out: dict[str, Any] = {}
        if cur.get("european_aqi") is not None:
            out["aqi"] = int(round(float(cur["european_aqi"])))
        if cur.get("pm2_5") is not None:
            out["pm25"] = round(float(cur["pm2_5"]), 1)
        if cur.get("uv_index") is not None:
            out["uvIndex"] = round(float(cur["uv_index"]), 1)
        return out

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        ai_cfg = (cfg or {}).get("ai") if isinstance(cfg, dict) else {}
        sub = self.config_for(cfg)
        city = str(sub.get("city") or (ai_cfg.get("city") if isinstance(ai_cfg, dict) else "") or "").strip()
        w = widgets_tools.get_weather(city, state_dir, lang="en")
        if not isinstance(w, dict) or not w.get("ok"):
            return FeedSnapshot(
                provider=self.id,
                status="error",
                updated_at=time.time(),
                error=str((w or {}).get("error", "weather fetch failed")),
            )
        data = dict(w)
        lat = data.get("lat")
        lon = data.get("lon")
        if isinstance(lat, (int, float)) and isinstance(lon, (int, float)):
            try:
                aq = self._fetch_air_quality(float(lat), float(lon))
                data.update(aq)
            except Exception:
                pass
        loc = data.get("location", city or "Local")
        temp = data.get("tempC")
        cond = data.get("condition", "")
        parts = [f"{loc}: {temp}°C {cond}".strip()]
        if "aqi" in data:
            parts.append(f"AQI {data['aqi']}")
        if "uvIndex" in data:
            parts.append(f"UV {data['uvIndex']}")
        return FeedSnapshot(
            provider=self.id,
            status="ok",
            updated_at=time.time(),
            summary=" · ".join(parts),
            data=data,
            tainted=False,
        )
