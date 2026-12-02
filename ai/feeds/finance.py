"""Finance & Markets hourly provider: ECB/Frankfurter FX, CoinGecko crypto, Yahoo Finance watchlist (zero API key)."""

from __future__ import annotations

import time
import urllib.parse
from pathlib import Path
from typing import Any

import netsafe
from feeds.base import FeedProvider, FeedSnapshot


DEFAULT_BASE = "EUR"
DEFAULT_FX = ["USD", "GBP", "CHF"]
DEFAULT_CRYPTO = ["bitcoin", "ethereum"]
DEFAULT_STOCKS: list[str] = []


class FinanceFeedProvider(FeedProvider):
    id = "finance"
    name = "Finance & Markets"
    interval_sec = 3600
    tainted = False
    requires_auth = False

    def _fetch_fx(self, base: str, targets: list[str]) -> dict[str, float]:
        if not targets:
            return {}
        qs = urllib.parse.urlencode({"from": base, "to": ",".join(targets[:10])})
        data = netsafe.fetch_json(f"https://api.frankfurter.app/latest?{qs}", timeout=8.0)
        rates = data.get("rates") if isinstance(data, dict) else None
        if not isinstance(rates, dict):
            return {}
        return {str(k): round(float(v), 4) for k, v in rates.items() if isinstance(v, (int, float))}

    def _fetch_crypto(self, coins: list[str], vs: str) -> list[dict[str, Any]]:
        if not coins:
            return []
        qs = urllib.parse.urlencode({
            "ids": ",".join(coins[:10]),
            "vs_currencies": vs.lower(),
            "include_24hr_change": "true",
        })
        data = netsafe.fetch_json(f"https://api.coingecko.com/api/v3/simple/price?{qs}", timeout=8.0)
        if not isinstance(data, dict):
            return []
        vs_l = vs.lower()
        out: list[dict[str, Any]] = []
        for coin in coins[:10]:
            row = data.get(coin)
            if isinstance(row, dict) and isinstance(row.get(vs_l), (int, float)):
                chg = row.get(f"{vs_l}_24h_change")
                out.append({
                    "id": coin,
                    "price": round(float(row[vs_l]), 2),
                    "currency": vs.upper(),
                    "change24hPct": round(float(chg), 2) if isinstance(chg, (int, float)) else None,
                })
        return out

    def _fetch_stock(self, symbol: str) -> dict[str, Any] | None:
        sym = urllib.parse.quote(symbol.upper(), safe=".-^")
        data = netsafe.fetch_json(f"https://query1.finance.yahoo.com/v8/finance/chart/{sym}?range=1d&interval=1d", timeout=8.0)
        chart = (data or {}).get("chart", {}) if isinstance(data, dict) else {}
        res = (chart.get("result") or [None])[0]
        if not isinstance(res, dict):
            return None
        meta = res.get("meta") or {}
        price = meta.get("regularMarketPrice")
        prev = meta.get("chartPreviousClose")
        if not isinstance(price, (int, float)):
            return None
        chg_pct = round(((price - prev) / prev) * 100.0, 2) if isinstance(prev, (int, float)) and prev else None
        return {
            "symbol": symbol.upper(),
            "price": round(float(price), 2),
            "currency": str(meta.get("currency", "USD")),
            "changePct": chg_pct,
        }

    def poll(self, cfg: dict[str, Any] | None, state_dir: Path, config_dir: Path) -> FeedSnapshot:
        sub = self.config_for(cfg)
        base = str(sub.get("base", DEFAULT_BASE)).upper()[:6]
        fx_targets = [str(x).upper() for x in (sub.get("currencies") or DEFAULT_FX) if isinstance(x, str)]
        crypto_ids = [str(x).lower() for x in (sub.get("crypto") or DEFAULT_CRYPTO) if isinstance(x, str)]
        stock_syms = [str(x).upper() for x in (sub.get("stocks") or DEFAULT_STOCKS) if isinstance(x, str)]

        fx: dict[str, float] = {}
        crypto: list[dict[str, Any]] = []
        stocks: list[dict[str, Any]] = []
        errors: list[str] = []

        try:
            fx = self._fetch_fx(base, fx_targets)
        except Exception as exc:
            errors.append(f"fx: {exc}")
        try:
            crypto = self._fetch_crypto(crypto_ids, base)
        except Exception as exc:
            errors.append(f"crypto: {exc}")
        for sym in stock_syms[:8]:
            try:
                item = self._fetch_stock(sym)
                if item:
                    stocks.append(item)
            except Exception as exc:
                errors.append(f"{sym}: {exc}")

        if not fx and not crypto and not stocks and errors:
            return FeedSnapshot(provider=self.id, status="error", updated_at=time.time(), error="; ".join(errors)[:200])

        parts: list[str] = []
        for k, v in list(fx.items())[:2]:
            parts.append(f"1 {base}={v:g} {k}")
        for c in crypto[:2]:
            parts.append(f"{c['id'].upper()} {c['price']:g} {c['currency']}")
        for s in stocks[:2]:
            parts.append(f"{s['symbol']} {s['price']:g}")
        return FeedSnapshot(
            provider=self.id,
            status="ok",
            updated_at=time.time(),
            summary=" · ".join(parts) if parts else "Markets updated",
            data={"base": base, "fx": fx, "crypto": crypto, "stocks": stocks},
            tainted=False,
        )
