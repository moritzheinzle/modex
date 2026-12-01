"""Persistent structured long-term memory in $MODEX_STATE_DIR/ai-memory.json (atomic 0600)."""

from __future__ import annotations

import os
import re
import secrets
import time
from pathlib import Path
from typing import Any

import state_io
import tools_extra

CATEGORIES: tuple[str, ...] = ("preference", "contact", "project", "fact")
MAX_ENTRIES = 80
MAX_CHARS = 240

_CTRL_RE = re.compile(r"[\r\n\t]+")


def _default_state_dir() -> Path:
    return Path(os.environ.get("MODEX_STATE_DIR") or (Path(os.environ.get("HOME") or os.path.expanduser("~")) / ".local/state/modex"))


def _memory_path(state_dir: Path) -> Path:
    return Path(state_dir) / "ai-memory.json"


def _clean_text(raw: Any) -> tuple[str | None, str | None]:
    if not isinstance(raw, str):
        return None, "string required"
    if "\x00" in raw:
        return None, "invalid character in text"
    s = _CTRL_RE.sub(" ", raw).strip()
    if not s:
        return None, "non-empty text required"
    if len(s) > MAX_CHARS:
        return None, f"Keep text under {MAX_CHARS} characters."
    return s, None


def _load_entries(state_dir: Path) -> list[dict[str, Any]]:
    data = state_io.read_json(_memory_path(state_dir), {})
    raw = data.get("entries") if isinstance(data, dict) else (data if isinstance(data, list) else None)
    out: list[dict[str, Any]] = []
    for item in (raw or []):
        if not isinstance(item, dict):
            continue
        eid, key, val = item.get("id"), item.get("key"), item.get("value")
        if not (isinstance(eid, str) and eid and isinstance(key, str) and key and isinstance(val, str) and val):
            continue
        cat = item.get("category") if item.get("category") in CATEGORIES else "fact"
        try:
            upd = int(item.get("updated") or 0)
        except (TypeError, ValueError):
            upd = 0
        out.append({"id": eid, "key": key, "value": val, "category": cat, "updated": upd})
    return out


def memory(
    action: str,
    *,
    key: str | None = None,
    value: str | None = None,
    category: str | None = None,
    query: str | None = None,
    state_dir: Path | str | None = None,
) -> dict[str, Any]:
    """Manage persistent structured memory: save, search, list, forget."""
    sd = Path(state_dir) if state_dir is not None else _default_state_dir()
    path = _memory_path(sd)

    with state_io.locked(path):
        entries = _load_entries(sd)

        if action == "save":
            k, err = _clean_text(key)
            if err or k is None:
                return {"ok": False, "error": f"key: {err or 'required'}"}
            v, err = _clean_text(value)
            if err or v is None:
                return {"ok": False, "error": f"value: {err or 'required'}"}
            cat = (category or "fact").strip().lower()
            if cat not in CATEGORIES:
                return {"ok": False, "error": f"category must be one of {', '.join(CATEGORIES)}"}
            if tools_extra._SECRETISH.search(k) or tools_extra._SECRETISH.search(v):
                return {"ok": False, "error": "I don't store passwords, keys or other secrets."}

            now = int(time.time())
            existing = next((e for e in entries if e["key"].lower() == k.lower()), None)
            if existing is not None:
                existing["key"] = k
                existing["value"] = v
                existing["category"] = cat
                existing["updated"] = now
                entry = dict(existing)
                created = False
            else:
                if len(entries) >= MAX_ENTRIES:
                    return {"ok": False, "error": f"Memory is full (max {MAX_ENTRIES} entries); forget something first."}
                eid = secrets.token_hex(3)
                while any(e["id"] == eid for e in entries):
                    eid = secrets.token_hex(3)
                entry = {"id": eid, "key": k, "value": v, "category": cat, "updated": now}
                entries.append(entry)
                created = True
            state_io.write_json(path, {"entries": entries})
            return {"ok": True, "action": "save", "created": created, "entry": dict(entry), "count": len(entries)}

        if action == "list":
            cat_filter: str | None = None
            if category is not None and str(category).strip():
                cat_filter = str(category).strip().lower()
                if cat_filter not in CATEGORIES:
                    return {"ok": False, "error": f"category must be one of {', '.join(CATEGORIES)}"}
                out = [dict(e) for e in entries if e["category"] == cat_filter]
            else:
                out = [dict(e) for e in entries]
            return {"ok": True, "action": "list", "entries": out, "count": len(out), "category": cat_filter}

        if action == "search":
            raw_q = query if query is not None else key
            q = _CTRL_RE.sub(" ", raw_q or "").strip() if isinstance(raw_q, str) else ""
            if not q:
                return {"ok": False, "error": "query required"}
            cat_filter = None
            if category is not None and str(category).strip():
                cat_filter = str(category).strip().lower()
                if cat_filter not in CATEGORIES:
                    return {"ok": False, "error": f"category must be one of {', '.join(CATEGORIES)}"}
            ql = q.lower()
            tokens = ql.split()
            hits: list[dict[str, Any]] = []
            for e in entries:
                if cat_filter and e["category"] != cat_filter:
                    continue
                hay = f"{e['key']} {e['value']} {e['category']}".lower()
                if ql in hay or (tokens and all(tok in hay for tok in tokens)):
                    hits.append(dict(e))
            hits.sort(key=lambda e: (e["key"].lower() != ql, ql not in e["key"].lower(), -e["updated"]))
            return {"ok": True, "action": "search", "query": q, "entries": hits, "count": len(hits)}

        if action == "forget":
            raw_q = query if (isinstance(query, str) and query.strip()) else key
            q = _CTRL_RE.sub(" ", raw_q or "").strip() if isinstance(raw_q, str) else ""
            if not q:
                return {"ok": False, "error": "query or key required"}
            ql = q.lower()
            removed = [e for e in entries if e["id"].lower() == ql]
            if not removed:
                removed = [e for e in entries if e["key"].lower() == ql]
            if not removed:
                removed = [e for e in entries if ql in e["key"].lower() or ql in e["value"].lower()]
            if not removed:
                return {"ok": False, "error": f"No memory matching '{q}'"}
            rem_ids = {e["id"] for e in removed}
            kept = [e for e in entries if e["id"] not in rem_ids]
            state_io.write_json(path, {"entries": kept})
            return {"ok": True, "action": "forget", "forgotten": len(removed), "removed": [e["key"] for e in removed]}

    return {"ok": False, "error": "action must be save, search, list, or forget"}


def memory_context(state_dir: Path | str | None = None, limit_chars: int = 800) -> list[str]:
    """Compact summary lines for build_system, combining ai-memory.json and legacy ai-notes.json."""
    sd = Path(state_dir) if state_dir is not None else _default_state_dir()
    out: list[str] = []
    used = 0
    seen_lower: set[str] = set()

    for e in _load_entries(sd):
        if tools_extra._SECRETISH.search(e["key"]) or tools_extra._SECRETISH.search(e["value"]):
            continue
        line = f"[{e['category']}] {e['key']}: {e['value']}"
        cost = len(line) + (3 if out else 0)
        if used + cost > limit_chars:
            break
        out.append(line)
        used += cost
        seen_lower.add(e["value"].lower())
        seen_lower.add(f"{e['key']}: {e['value']}".lower())
        seen_lower.add(line.lower())

    for f in tools_extra._load_facts(sd):
        text = f["text"].strip()
        if not text or tools_extra._SECRETISH.search(text):
            continue
        if text.lower() in seen_lower:
            continue
        cost = len(text) + (3 if out else 0)
        if used + cost > limit_chars:
            break
        out.append(text)
        used += cost
        seen_lower.add(text.lower())

    return out
