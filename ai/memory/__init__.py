"""Hybrid local memory & learning engine for Modex AI.

Combines:
- 0600 SQLite database (`ai-memory.db`) with structured facts/preferences/people/projects,
  episodic turns, FTS5 full-text search, and `nomic-embed-text` float32 embeddings
- Bidirectional provenance-preserving sync with the Obsidian Markdown vault (`~/Documents/Modex`)
- Async post-turn learning via local Ollama ($0 Gemini quota) and periodic profile consolidation
"""

from memory.learner import consolidate_profile, extract_from_turn
from memory.store import MemoryDB, MemoryItem, cosine_similarity, pack_vector, unpack_vector

__all__ = [
    "MemoryDB",
    "MemoryItem",
    "consolidate_profile",
    "cosine_similarity",
    "extract_from_turn",
    "pack_vector",
    "unpack_vector",
]
