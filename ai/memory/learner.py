"""Background local learning & User Profile consolidation for Modex AI.

- `extract_from_turn(...)`: runs asynchronously after substantive turns using local Ollama
  (`gemma4:e4b`, $0 Gemini quota) to extract durable facts, preferences, people, and projects,
  deduplicating into `MemoryDB` + syncing to the Obsidian vault + embedding with `nomic-embed-text`.
- `consolidate_profile(...)`: distills active high-confidence memories into a compact
  `$MODEX_STATE_DIR/ai-profile.md` (0600, atomic write) injected into every Gemini prompt.
"""

from __future__ import annotations

import json
import re
from pathlib import Path
from typing import Any, Callable

import memory_store
import state_io
from memory.store import EmbedFn, MemoryDB
from models import ollama

EXTRACT_SYSTEM = (
    "You extract lasting personal facts, preferences, projects, or people from one user turn. "
    "Return ONLY a JSON object: {\"items\": [{\"kind\": \"preference|fact|project|person\", "
    "\"name\": \"Short Topic\", \"text\": \"Concise fact\", \"confidence\": 0.9}]}. "
    "Skip ephemeral queries (weather, math, timers, one-off commands) and NEVER extract secrets, "
    "passwords, tokens, or API keys. If nothing is worth remembering, return {\"items\": []}."
)

MAX_PROFILE_CHARS = 780
_JSON_OBJ_RE = re.compile(r"\{.*\}", re.S)


def _ollama_extract_json(st: ollama.OllamaSettings, prompt: str, answer: str) -> list[dict[str, Any]]:
    body = {
        "model": st.model,
        "stream": False,
        "format": "json",
        "keep_alive": ollama.KEEP_ALIVE,
        "options": {"num_ctx": ollama.NUM_CTX, "temperature": 0.1},
        "messages": [
            {"role": "system", "content": EXTRACT_SYSTEM},
            {"role": "user", "content": f"User: {prompt[:600]}\nAssistant: {answer[:600]}"},
        ],
    }
    resp = ollama.post_json(st, "/api/chat", body, timeout=15.0)
    content = str(((resp.get("message") or {}).get("content")) or "").strip()
    if not content:
        return []
    m = _JSON_OBJ_RE.search(content)
    if not m:
        return []
    try:
        parsed = json.loads(m.group(0))
    except json.JSONDecodeError:
        return []
    items = parsed.get("items") if isinstance(parsed, dict) else None
    if not isinstance(items, list):
        return []
    return [x for x in items if isinstance(x, dict)][:5]


def extract_from_turn(
    prompt: str,
    answer: str,
    *,
    cfg: dict[str, Any] | None,
    state_dir: Path,
    vault_dir: Path | None,
    extract_fn: Callable[[str, str], list[dict[str, Any]]] | None = None,
    embed_fn: EmbedFn | None = None,
) -> dict[str, Any]:
    """Extract durable memories from a completed turn using local Ollama ($0 cloud quota)."""
    p = " ".join(str(prompt).split()).strip()
    a = " ".join(str(answer).split()).strip()
    if len(p) < 8:
        return {"ok": True, "added": 0, "skipped": "too_short"}

    db = MemoryDB(state_dir, vault_dir)
    st = ollama.settings(cfg)

    eff_embed = embed_fn
    if eff_embed is None and st is not None:
        def _default_embed(texts: list[str]) -> list[list[float]]:
            return ollama.embed(st, texts)
        eff_embed = _default_embed

    db.add_episode(p, a, embed_fn=eff_embed)

    if extract_fn is not None:
        items = extract_fn(p, a)
    elif st is not None:
        try:
            items = _ollama_extract_json(st, p, a)
        except ollama.LocalError:
            return {"ok": True, "added": 0, "skipped": "ollama_unavailable"}
    else:
        return {"ok": True, "added": 0, "skipped": "local_disabled"}

    added = 0
    for item in items:
        text = str(item.get("text", "")).strip()
        if not text or memory_store.looks_secret(text):
            continue
        kind = str(item.get("kind", "fact")).lower()
        name = str(item.get("name", "General")).strip() or "General"
        try:
            conf = max(0.1, min(1.0, float(item.get("confidence", 0.8))))
        except (TypeError, ValueError):
            conf = 0.8
        res = db.add_memory(
            kind=kind,
            name=name,
            text=text,
            confidence=conf,
            source_turn=p[:120],
            embed_fn=eff_embed,
            sync_vault=vault_dir is not None,
        )
        if res.get("ok") and not res.get("duplicate"):
            added += 1

    if added > 0:
        consolidate_profile(db, state_dir)
    return {"ok": True, "added": added}


def consolidate_profile(
    db: MemoryDB,
    state_dir: Path,
    *,
    polish_fn: Callable[[str], str] | None = None,
) -> str:
    """Distill active high-confidence memories into `$MODEX_STATE_DIR/ai-profile.md` (atomic 0600)."""
    items = db.recent(limit=40)
    if not items:
        return ""
    by_kind: dict[str, list[str]] = {"preference": [], "project": [], "person": [], "fact": []}
    for m in sorted(items, key=lambda x: (x.confidence, x.updated_at), reverse=True):
        bucket = by_kind.setdefault(m.kind, [])
        entry = f"{m.name}: {m.text}" if m.name.lower() != "general" else m.text
        if entry not in bucket and len(bucket) < 6:
            bucket.append(entry)

    lines: list[str] = []
    labels = [("preference", "Preferences"), ("project", "Projects"), ("person", "People"), ("fact", "Facts")]
    for key, title in labels:
        if by_kind.get(key):
            lines.append(f"{title}: " + "; ".join(by_kind[key]))
    raw = "\n".join(lines)

    if polish_fn is not None and raw:
        try:
            polished = " ".join(str(polish_fn(raw)).split()).strip()
            if polished and not memory_store.looks_secret(polished):
                raw = polished
        except Exception:
            pass

    profile = raw[:MAX_PROFILE_CHARS].strip()
    if profile:
        state_io.atomic_write(state_dir / "ai-profile.md", profile + "\n", mode=0o600)
    return profile
