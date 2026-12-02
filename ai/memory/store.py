"""SQLite + FTS5 + pure-Python vector embedding memory store with Mnemosyne-style salience,
associative graph links, and Obsidian vault sync.

Permissions: database file is created/maintained with mode 0600.
Dependencies: Python standard library only (`sqlite3`, `struct`, `math`, `json`).
"""

from __future__ import annotations

import contextlib
import math
import os
import re
import sqlite3
import struct
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Callable, Iterator

import memory_store


EmbedFn = Callable[[list[str]], list[list[float]]]

_TOKEN_RE = re.compile(r"[a-zA-Z0-9äöüÄÖÜß_]+")


def pack_vector(vec: list[float]) -> bytes:
    """Pack a float vector into compact little-endian float32 bytes."""
    return struct.pack(f"<{len(vec)}f", *(float(x) for x in vec))


def unpack_vector(blob: bytes | None) -> list[float]:
    if not blob or len(blob) % 4 != 0:
        return []
    n = len(blob) // 4
    return list(struct.unpack(f"<{n}f", blob))


def cosine_similarity(a: list[float], b: list[float]) -> float:
    if not a or not b or len(a) != len(b):
        return 0.0
    dot = 0.0
    na = 0.0
    nb = 0.0
    for x, y in zip(a, b):
        dot += x * y
        na += x * x
        nb += y * y
    denom = math.sqrt(na) * math.sqrt(nb)
    return (dot / denom) if denom > 1e-12 else 0.0


def salience_score(
    *,
    confidence: float,
    importance: float,
    access_count: int,
    last_accessed: float,
    now: float | None = None,
) -> float:
    """Mnemosyne-style Ebbinghaus retention & reinforcement multiplier in (0.25, 1.35]."""
    ts = time.time() if now is None else now
    age_days = max(0.0, (ts - last_accessed) / 86400.0)
    strength_days = 14.0 * max(0.2, importance) * (1.0 + math.log1p(max(0, access_count)))
    decay = math.exp(-age_days / max(1.0, strength_days))
    reinforce_bonus = min(0.35, 0.08 * math.log1p(max(0, access_count)))
    return max(0.25, (0.55 + 0.45 * decay) * (0.65 + 0.35 * confidence) + reinforce_bonus)


def _token_overlap(a: str, b: str) -> float:
    ta = {t.lower() for t in _TOKEN_RE.findall(a) if len(t) > 2}
    tb = {t.lower() for t in _TOKEN_RE.findall(b) if len(t) > 2}
    if not ta or not tb:
        return 0.0
    return len(ta & tb) / max(len(ta), len(tb))


@dataclass(frozen=True)
class MemoryItem:
    id: int
    kind: str
    name: str
    text: str
    confidence: float
    created_at: float
    updated_at: float
    importance: float = 0.7
    access_count: int = 0
    vault_mark: str = ""
    score: float = 0.0


class MemoryDB:
    """0600 SQLite hybrid cognitive memory store (FTS5 + embeddings + salience + graph links + Obsidian vault sync)."""

    def __init__(self, state_dir: Path, vault_dir: Path | None = None) -> None:
        self.state_dir = state_dir
        self.vault_dir = vault_dir
        self.db_path = state_dir / "ai-memory.db"
        self.state_dir.mkdir(parents=True, exist_ok=True)
        self._init_db()

    @contextlib.contextmanager
    def _connect(self) -> Iterator[sqlite3.Connection]:
        conn = sqlite3.connect(str(self.db_path), timeout=5.0)
        conn.row_factory = sqlite3.Row
        try:
            yield conn
            conn.commit()
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()

    def _init_db(self) -> None:
        existed = self.db_path.exists()
        with self._connect() as conn:
            conn.executescript(
                """
                PRAGMA journal_mode=WAL;
                CREATE TABLE IF NOT EXISTS memories (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    kind TEXT NOT NULL,
                    name TEXT NOT NULL,
                    text TEXT NOT NULL,
                    confidence REAL NOT NULL DEFAULT 0.85,
                    importance REAL NOT NULL DEFAULT 0.70,
                    access_count INTEGER NOT NULL DEFAULT 0,
                    last_accessed REAL NOT NULL DEFAULT 0,
                    created_at REAL NOT NULL,
                    updated_at REAL NOT NULL,
                    source_turn TEXT NOT NULL DEFAULT '',
                    superseded_by INTEGER DEFAULT NULL,
                    vault_mark TEXT NOT NULL DEFAULT '',
                    embedding BLOB DEFAULT NULL
                );
                CREATE TABLE IF NOT EXISTS memory_links (
                    src_id INTEGER NOT NULL,
                    dst_id INTEGER NOT NULL,
                    relation TEXT NOT NULL DEFAULT 'related',
                    weight REAL NOT NULL DEFAULT 0.8,
                    PRIMARY KEY (src_id, dst_id)
                );
                CREATE TABLE IF NOT EXISTS episodes (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    prompt TEXT NOT NULL,
                    answer TEXT NOT NULL,
                    summary TEXT NOT NULL DEFAULT '',
                    created_at REAL NOT NULL,
                    embedding BLOB DEFAULT NULL
                );
                CREATE VIRTUAL TABLE IF NOT EXISTS memories_fts USING fts5(
                    name, text, kind,
                    content='memories',
                    content_rowid='id'
                );
                CREATE TRIGGER IF NOT EXISTS memories_ai AFTER INSERT ON memories BEGIN
                    INSERT INTO memories_fts(rowid, name, text, kind) VALUES (new.id, new.name, new.text, new.kind);
                END;
                CREATE TRIGGER IF NOT EXISTS memories_ad AFTER DELETE ON memories BEGIN
                    INSERT INTO memories_fts(memories_fts, rowid, name, text, kind) VALUES ('delete', old.id, old.name, old.text, old.kind);
                END;
                CREATE TRIGGER IF NOT EXISTS memories_au AFTER UPDATE ON memories BEGIN
                    INSERT INTO memories_fts(memories_fts, rowid, name, text, kind) VALUES ('delete', old.id, old.name, old.text, old.kind);
                    INSERT INTO memories_fts(rowid, name, text, kind) VALUES (new.id, new.name, new.text, new.kind);
                END;
                """
            )
            # Safe forward migration if upgrading an earlier table
            cols = {r["name"] for r in conn.execute("PRAGMA table_info(memories)").fetchall()}
            if "importance" not in cols:
                conn.execute("ALTER TABLE memories ADD COLUMN importance REAL NOT NULL DEFAULT 0.70")
            if "access_count" not in cols:
                conn.execute("ALTER TABLE memories ADD COLUMN access_count INTEGER NOT NULL DEFAULT 0")
            if "last_accessed" not in cols:
                conn.execute("ALTER TABLE memories ADD COLUMN last_accessed REAL NOT NULL DEFAULT 0")
        if not existed or (os.stat(self.db_path).st_mode & 0o777) != 0o600:
            try:
                os.chmod(self.db_path, 0o600)
            except OSError:
                pass

    def add_memory(
        self,
        *,
        kind: str,
        name: str,
        text: str,
        confidence: float = 0.85,
        importance: float = 0.75,
        source_turn: str = "",
        embed_fn: EmbedFn | None = None,
        sync_vault: bool = True,
        links: list[str] | None = None,
    ) -> dict[str, Any]:
        """Store a durable fact/preference/person/project, deduplicating/superseding stale entries."""
        if kind not in memory_store.KINDS:
            kind = "fact"
        clean_name = memory_store.safe_name(name) or "General"
        clean_text = " ".join(str(text).split())[: memory_store.MAX_TEXT].strip()
        if not clean_text:
            return {"ok": False, "error": "empty memory text"}
        if memory_store.looks_secret(clean_text):
            return {"ok": False, "error": "refused secret-like memory"}

        now = time.time()
        imp = max(0.1, min(1.0, float(importance)))
        vec_blob: bytes | None = None
        new_vec: list[float] = []
        if embed_fn is not None:
            try:
                vecs = embed_fn([f"{clean_name}: {clean_text}"])
                if vecs and vecs[0]:
                    new_vec = vecs[0]
                    vec_blob = pack_vector(new_vec)
            except Exception:
                pass

        with self._connect() as conn:
            existing = conn.execute(
                "SELECT id, text, embedding, vault_mark FROM memories "
                "WHERE superseded_by IS NULL AND kind = ? AND lower(name) = lower(?)",
                (kind, clean_name),
            ).fetchall()

            for row in existing:
                if row["text"].strip().lower() == clean_text.lower():
                    conn.execute(
                        "UPDATE memories SET updated_at = ?, last_accessed = ?, access_count = access_count + 1, "
                        "confidence = max(confidence, ?), importance = max(importance, ?) WHERE id = ?",
                        (now, now, float(confidence), imp, row["id"]),
                    )
                    return {"ok": True, "id": row["id"], "duplicate": True, "mark": row["vault_mark"]}

            vault_mark = ""
            if sync_vault and self.vault_dir is not None:
                vres = memory_store.remember(
                    self.vault_dir, self.state_dir, clean_text, name=clean_name, kind=kind, links=links
                )
                if vres.get("ok"):
                    vault_mark = str(vres.get("mark", ""))

            cur = conn.execute(
                "INSERT INTO memories (kind, name, text, confidence, importance, access_count, last_accessed, "
                "created_at, updated_at, source_turn, vault_mark, embedding) "
                "VALUES (?, ?, ?, ?, ?, 0, ?, ?, ?, ?, ?, ?)",
                (kind, clean_name, clean_text, float(confidence), imp, now, now, now, source_turn[:200], vault_mark, vec_blob),
            )
            new_id = int(cur.lastrowid)

            # Link named related topics if already present in DB
            if links:
                for raw_link in links[:8]:
                    lname = memory_store.safe_name(raw_link)
                    if not lname:
                        continue
                    targets = conn.execute(
                        "SELECT id FROM memories WHERE superseded_by IS NULL AND lower(name) = lower(?) AND id != ? LIMIT 3",
                        (lname, new_id),
                    ).fetchall()
                    for t in targets:
                        conn.execute(
                            "INSERT OR IGNORE INTO memory_links (src_id, dst_id, relation, weight) VALUES (?, ?, 'related', 0.8)",
                            (new_id, int(t["id"])),
                        )
                        conn.execute(
                            "INSERT OR IGNORE INTO memory_links (src_id, dst_id, relation, weight) VALUES (?, ?, 'related', 0.8)",
                            (int(t["id"]), new_id),
                        )

            # Supersede stale entries with high lexical or semantic similarity on the same subject
            superseded: list[int] = []
            for row in existing:
                sim = 0.0
                if new_vec and row["embedding"]:
                    sim = cosine_similarity(new_vec, unpack_vector(row["embedding"]))
                overlap = _token_overlap(clean_text, row["text"])
                if sim >= 0.82 or overlap >= 0.65:
                    conn.execute("UPDATE memories SET superseded_by = ? WHERE id = ?", (new_id, row["id"]))
                    superseded.append(int(row["id"]))

        return {"ok": True, "id": new_id, "duplicate": False, "mark": vault_mark, "superseded": superseded}

    def link_memories(self, src_id: int, dst_id: int, relation: str = "related", weight: float = 0.8) -> None:
        if src_id == dst_id:
            return
        with self._connect() as conn:
            conn.execute(
                "INSERT OR REPLACE INTO memory_links (src_id, dst_id, relation, weight) VALUES (?, ?, ?, ?)",
                (int(src_id), int(dst_id), str(relation)[:32], max(0.1, min(1.0, float(weight)))),
            )
            conn.execute(
                "INSERT OR REPLACE INTO memory_links (src_id, dst_id, relation, weight) VALUES (?, ?, ?, ?)",
                (int(dst_id), int(src_id), str(relation)[:32], max(0.1, min(1.0, float(weight)))),
            )

    def add_episode(
        self,
        prompt: str,
        answer: str,
        summary: str = "",
        embed_fn: EmbedFn | None = None,
    ) -> int:
        p = " ".join(str(prompt).split())[:500]
        a = " ".join(str(answer).split())[:800]
        s = " ".join(str(summary).split())[:400]
        vec_blob: bytes | None = None
        if embed_fn is not None and (s or p):
            try:
                vecs = embed_fn([s or f"{p} -> {a[:200]}"])
                if vecs and vecs[0]:
                    vec_blob = pack_vector(vecs[0])
            except Exception:
                pass
        with self._connect() as conn:
            cur = conn.execute(
                "INSERT INTO episodes (prompt, answer, summary, created_at, embedding) VALUES (?, ?, ?, ?, ?)",
                (p, a, s, time.time(), vec_blob),
            )
            return int(cur.lastrowid)

    def recall(
        self,
        query: str,
        *,
        limit: int = 6,
        embed_fn: EmbedFn | None = None,
        reinforce: bool = True,
        expand_links: bool = True,
    ) -> list[MemoryItem]:
        """Hybrid recall combining FTS5 lexical score, cosine similarity, Mnemosyne salience, and 1-hop links."""
        q = " ".join(str(query).split()).strip()
        if not q:
            return self.recent(limit=limit)

        now = time.time()
        tokens = [t for t in _TOKEN_RE.findall(q) if len(t) > 1][:8]
        fts_scores: dict[int, float] = {}
        with self._connect() as conn:
            if tokens:
                fts_q = " OR ".join(f'"{t}"' for t in tokens)
                try:
                    rows = conn.execute(
                        "SELECT m.id, bm25(memories_fts) AS rank "
                        "FROM memories_fts JOIN memories m ON m.id = memories_fts.rowid "
                        "WHERE memories_fts MATCH ? AND m.superseded_by IS NULL "
                        "ORDER BY rank LIMIT ?",
                        (fts_q, max(20, limit * 4)),
                    ).fetchall()
                    for idx, r in enumerate(rows):
                        fts_scores[int(r["id"])] = 1.0 / (1.0 + idx * 0.25)
                except sqlite3.OperationalError:
                    pass

            all_active = conn.execute(
                "SELECT id, kind, name, text, confidence, importance, access_count, last_accessed, "
                "created_at, updated_at, vault_mark, embedding "
                "FROM memories WHERE superseded_by IS NULL ORDER BY updated_at DESC LIMIT 500"
            ).fetchall()

        q_vec: list[float] = []
        if embed_fn is not None:
            try:
                vecs = embed_fn([q])
                if vecs and vecs[0]:
                    q_vec = vecs[0]
            except Exception:
                pass

        by_id: dict[int, sqlite3.Row] = {int(r["id"]): r for r in all_active}
        scores: dict[int, float] = {}
        for r in all_active:
            rid = int(r["id"])
            lex = fts_scores.get(rid, 0.0)
            sem = 0.0
            if q_vec and r["embedding"]:
                sem = max(0.0, cosine_similarity(q_vec, unpack_vector(r["embedding"])))
            combined = (0.55 * sem + 0.45 * lex) if q_vec else lex
            if combined <= 0.0 and q.lower() in f"{r['name']} {r['text']}".lower():
                combined = 0.25
            if combined <= 0.05:
                continue
            sal = salience_score(
                confidence=float(r["confidence"]),
                importance=float(r["importance"]),
                access_count=int(r["access_count"]),
                last_accessed=float(r["last_accessed"] or r["updated_at"]),
                now=now,
            )
            scores[rid] = combined * sal

        # 1-hop associative link expansion from top hits
        if expand_links and scores:
            top_seeds = sorted(scores, key=scores.__getitem__, reverse=True)[:3]
            with self._connect() as conn:
                for sid in top_seeds:
                    linked = conn.execute(
                        "SELECT dst_id, weight FROM memory_links WHERE src_id = ? LIMIT 4", (sid,)
                    ).fetchall()
                    for lr in linked:
                        did = int(lr["dst_id"])
                        if did in by_id:
                            boost = scores[sid] * 0.55 * float(lr["weight"])
                            if boost > scores.get(did, 0.0):
                                scores[did] = boost

        ranked_ids = sorted(scores, key=scores.__getitem__, reverse=True)[:limit]
        if reinforce and ranked_ids:
            with self._connect() as conn:
                for rid in ranked_ids:
                    conn.execute(
                        "UPDATE memories SET access_count = access_count + 1, last_accessed = ? WHERE id = ?",
                        (now, rid),
                    )

        return [
            MemoryItem(
                id=rid,
                kind=by_id[rid]["kind"],
                name=by_id[rid]["name"],
                text=by_id[rid]["text"],
                confidence=float(by_id[rid]["confidence"]),
                importance=float(by_id[rid]["importance"]),
                access_count=int(by_id[rid]["access_count"]) + (1 if reinforce else 0),
                created_at=float(by_id[rid]["created_at"]),
                updated_at=float(by_id[rid]["updated_at"]),
                vault_mark=by_id[rid]["vault_mark"] or "",
                score=scores[rid],
            )
            for rid in ranked_ids
        ]

    def recent(self, limit: int = 10) -> list[MemoryItem]:
        with self._connect() as conn:
            rows = conn.execute(
                "SELECT id, kind, name, text, confidence, importance, access_count, created_at, updated_at, vault_mark "
                "FROM memories WHERE superseded_by IS NULL ORDER BY updated_at DESC LIMIT ?",
                (limit,),
            ).fetchall()
        return [
            MemoryItem(
                id=int(r["id"]),
                kind=r["kind"],
                name=r["name"],
                text=r["text"],
                confidence=float(r["confidence"]),
                importance=float(r["importance"]),
                access_count=int(r["access_count"]),
                created_at=float(r["created_at"]),
                updated_at=float(r["updated_at"]),
                vault_mark=r["vault_mark"] or "",
            )
            for r in rows
        ]

    def forget(self, query: str, *, sync_vault: bool = True) -> dict[str, Any]:
        """Remove active memories matching `query` from SQLite and (when marked) from the Obsidian vault."""
        q = " ".join(str(query).split()).strip().lower()
        if not q:
            return {"ok": False, "removed": 0}
        removed = 0
        with self._connect() as conn:
            rows = conn.execute(
                "SELECT id, name, text, vault_mark FROM memories WHERE superseded_by IS NULL"
            ).fetchall()
            for r in rows:
                if q in r["name"].lower() or q in r["text"].lower() or (r["vault_mark"] and q == r["vault_mark"].lower()):
                    conn.execute("DELETE FROM memory_links WHERE src_id = ? OR dst_id = ?", (r["id"], r["id"]))
                    conn.execute("DELETE FROM memories WHERE id = ?", (r["id"],))
                    removed += 1
                    if sync_vault and self.vault_dir is not None and r["vault_mark"]:
                        memory_store.forget_note(self.vault_dir, self.state_dir, r["name"], r["vault_mark"])
        return {"ok": True, "removed": removed}

    def stats(self) -> dict[str, Any]:
        with self._connect() as conn:
            active = conn.execute("SELECT COUNT(*) FROM memories WHERE superseded_by IS NULL").fetchone()[0]
            superseded = conn.execute("SELECT COUNT(*) FROM memories WHERE superseded_by IS NOT NULL").fetchone()[0]
            episodes = conn.execute("SELECT COUNT(*) FROM episodes").fetchone()[0]
            links = conn.execute("SELECT COUNT(*) FROM memory_links").fetchone()[0]
            embedded = conn.execute("SELECT COUNT(*) FROM memories WHERE superseded_by IS NULL AND embedding IS NOT NULL").fetchone()[0]
        return {
            "activeMemories": int(active),
            "supersededMemories": int(superseded),
            "episodes": int(episodes),
            "links": int(links),
            "embeddedMemories": int(embedded),
            "dbPath": str(self.db_path),
        }
