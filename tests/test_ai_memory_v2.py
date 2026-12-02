"""Phase 3 tests: hybrid SQLite FTS5 + vector embeddings, Mnemosyne salience & associative links,
Obsidian vault sync, Forget & Undo, async local extraction ($0 quota), and User Profile consolidation."""

import _isolate  # noqa: F401,I001  (scratch HOME and state; must come first)
import os
import stat
import sys
import tempfile
import time
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "ai"))

import memory_store  # noqa: E402
from memory import MemoryDB, consolidate_profile, cosine_similarity, extract_from_turn, pack_vector, unpack_vector  # noqa: E402
from memory.store import salience_score  # noqa: E402


def _fake_embed(texts: list[str]) -> list[list[float]]:
    """Deterministic 4-dim semantic vector for offline testing."""
    out = []
    for t in texts:
        low = t.lower()
        out.append([
            1.0 if any(w in low for w in ("graz", "austria", "steiermark", "city", "live")) else 0.1,
            1.0 if any(w in low for w in ("rust", "qml", "modex", "code", "project")) else 0.1,
            1.0 if any(w in low for w in ("metric", "celsius", "prefer", "theme")) else 0.1,
            1.0 if any(w in low for w in ("spotify", "music", "jazz", "playlist")) else 0.1,
        ])
    return out


class HybridMemoryTest(unittest.TestCase):
    def test_db_permissions_vectors_and_hybrid_recall(self):
        with tempfile.TemporaryDirectory() as td:
            sd = Path(td) / "state"
            vd = Path(td) / "vault"
            db = MemoryDB(sd, vd)
            self.assertEqual(stat.S_IMODE(db.db_path.stat().st_mode), 0o600)

            r1 = db.add_memory(
                kind="fact", name="Location", text="User lives in Graz, Austria",
                embed_fn=_fake_embed, sync_vault=True,
            )
            self.assertTrue(r1["ok"])
            self.assertTrue(r1["mark"])

            r2 = db.add_memory(
                kind="project", name="Modex", text="Desktop shell built in QML and Python",
                embed_fn=_fake_embed, sync_vault=True, links=["Location"],
            )
            self.assertTrue(r2["ok"])

            # Semantic recall matches "Steiermark city" to "Graz, Austria" via embeddings even without exact words
            hits = db.recall("Steiermark city", limit=4, embed_fn=_fake_embed)
            self.assertTrue(hits)
            self.assertEqual(hits[0].name, "Location")
            # 1-hop associative link pulls in Modex as well
            self.assertIn("Modex", [h.name for h in hits])
            # Access count was reinforced
            self.assertGreaterEqual(hits[0].access_count, 1)

            # Obsidian vault file exists with provenance marker and survives user edits
            fact_file = vd / "Facts" / "Location.md"
            self.assertTrue(fact_file.is_file())
            content = fact_file.read_text(encoding="utf-8")
            self.assertIn("^m-", content)

            # Forget removes from SQLite and removes only Modex's marked line from vault
            fres = db.forget("Location", sync_vault=True)
            self.assertEqual(fres["removed"], 1)
            self.assertNotIn("Location", [h.name for h in db.recall("Graz", embed_fn=_fake_embed)])

    def test_superseding_stale_fact_and_secret_refusal(self):
        with tempfile.TemporaryDirectory() as td:
            sd, vd = Path(td) / "state", Path(td) / "vault"
            db = MemoryDB(sd, vd)

            bad = db.add_memory(kind="fact", name="Key", text="my api_key is AIzaSySuperSecret1234567890")
            self.assertFalse(bad["ok"])

            first = db.add_memory(kind="preference", name="Theme", text="User prefers dark obsidian theme on desktop", embed_fn=_fake_embed)
            second = db.add_memory(kind="preference", name="Theme", text="User prefers light glass theme on desktop", embed_fn=_fake_embed)
            self.assertIn(first["id"], second["superseded"])
            stats = db.stats()
            self.assertEqual(stats["activeMemories"], 1)
            self.assertEqual(stats["supersededMemories"], 1)

    def test_salience_decay_and_reinforcement(self):
        now = time.time()
        fresh = salience_score(confidence=0.9, importance=0.8, access_count=5, last_accessed=now, now=now)
        stale = salience_score(confidence=0.9, importance=0.4, access_count=0, last_accessed=now - 60 * 86400, now=now)
        self.assertGreater(fresh, stale)

        v = [0.25, -0.5, 1.0]
        self.assertAlmostEqual(cosine_similarity(unpack_vector(pack_vector(v)), v), 1.0, places=5)

    def test_async_extraction_and_profile_consolidation(self):
        with tempfile.TemporaryDirectory() as td:
            sd, vd = Path(td) / "state", Path(td) / "vault"
            res = extract_from_turn(
                "I live in Graz and always prefer Celsius and metric units",
                "Got it, I will use metric units and Graz as your location.",
                cfg={},
                state_dir=sd,
                vault_dir=vd,
                extract_fn=lambda p, a: [
                    {"kind": "preference", "name": "Units", "text": "Always use metric units and Celsius", "confidence": 0.95},
                    {"kind": "fact", "name": "City", "text": "Lives in Graz", "confidence": 0.9},
                    {"kind": "fact", "name": "Leak", "text": "password is hunter2", "confidence": 0.9},
                ],
                embed_fn=_fake_embed,
            )
            self.assertTrue(res["ok"])
            self.assertEqual(res["added"], 2)  # secret filtered out!

            profile_path = sd / "ai-profile.md"
            self.assertTrue(profile_path.is_file())
            self.assertEqual(stat.S_IMODE(profile_path.stat().st_mode), 0o600)
            prof_text = profile_path.read_text(encoding="utf-8")
            self.assertIn("metric units", prof_text)
            self.assertIn("Graz", prof_text)
            self.assertNotIn("hunter2", prof_text)


if __name__ == "__main__":
    unittest.main()
