"""Search over the user's own files: an SQLite FTS5 index in the state directory (no embeddings, standard library).

Indexed: Documents, Downloads, the memory vault, the folders in shell.json ai.index (source and README files),
to-dos and the calendar. Indexing runs in a detached background process (`modex_ai.py --index`) within time and
size budgets and is incremental by modification time, so a question never waits for it.

Never indexed: hidden and secret-looking paths, symlinks, build and vendor folders, binaries, files holding keys."""

from __future__ import annotations

import contextlib
import fcntl
import os
import re
import sqlite3
import stat
import subprocess
import time
from html.parser import HTMLParser
from pathlib import Path
from typing import Any, Iterator

import memory_store
import proc
import state_io
import tools_extra
from widgets_tools import _SENSITIVE_RE

TEXT_EXT = {".txt", ".md", ".markdown", ".org", ".rst", ".tex", ".csv", ".tsv", ".json", ".yaml", ".yml", ".toml", ".ini", ".conf",
            ".html", ".htm", ".xml", ".ics", ".vcf", ".eml", ".srt", ".bib", ".log"}
CODE_EXT = {".py", ".qml", ".js", ".mjs", ".ts", ".tsx", ".jsx", ".c", ".h", ".cpp", ".hpp", ".rs", ".go", ".java", ".kt", ".rb",
            ".php", ".sh", ".bash", ".fish", ".lua", ".sql", ".css", ".frag", ".vert", ".kdl", ".nix", ".swift", ".cs"}
PROJECT_NAMES = ("readme", "license", "changelog", "makefile", "dockerfile", "agents", "claude")
SKIP_DIRS = tools_extra._SKIP_DIRS | {"vendor", "third_party", "thirdparty", "out", "obj", "coverage", "bower_components", "env"}
DEFAULT_PROJECTS = ["~/modex"]
MAX_FILE_BYTES = 2 * 1024 * 1024
MAX_PDF_BYTES = 30 * 1024 * 1024
MAX_TEXT_CHARS = 200_000
MAX_TOTAL_CHARS = 150_000_000
MAX_FILES = 20_000
MAX_SCAN = 200_000
RUN_SECONDS = 180.0
PDF_TIMEOUT = 15.0
STALE_SEC = 600
VERSION = 1
_KEY_BLOCK = re.compile(r"-----BEGIN [A-Z ]*PRIVATE KEY-----|AIza[0-9A-Za-z_\-]{30,}|\bghp_[A-Za-z0-9]{30,}|\bsk-[A-Za-z0-9_\-]{32,}")


def db_path(state_dir: Path) -> Path:
    return Path(state_dir) / "ai-knowledge.db"


# ---------------------------------------------------------------- sources and eligibility

def roots(cfg: dict[str, Any] | None) -> list[tuple[Path, str]]:
    """(resolved folder, mode): "docs" takes documents and code, "project" only source and README files."""
    home = Path(os.path.realpath(tools_extra.home()))
    ai = cfg.get("ai") if isinstance(cfg, dict) and isinstance(cfg.get("ai"), dict) else {}
    extra = ai.get("index", DEFAULT_PROJECTS)
    extra = [x for x in extra if isinstance(x, str) and x.strip() and "\x00" not in x][:20] if isinstance(extra, list) else []
    wanted = [(memory_store.vault_dir(cfg), "docs"), (home / "Documents", "docs"), (home / "Downloads", "docs")]
    wanted += [(Path(os.path.expanduser(x.strip())), "project") for x in extra]
    out: list[tuple[Path, str]] = []
    for i, (path, mode) in enumerate(wanted):
        path = path if path.is_absolute() else home / path
        real = Path(os.path.realpath(path))
        if not real.is_dir() or real == home or real in home.parents or any(real == r for r, _ in out):
            continue
        if mode == "project" and home not in real.parents:
            continue  # extra folders stay inside the home directory
        if tools_extra.is_private_path(real, home) or (i > 2 and tools_extra.is_private_path(path, home)):
            continue
        out.append((real, mode))
    return out


def _wanted_name(name: str, mode: str) -> bool:
    ext = os.path.splitext(name)[1].lower()
    if ext in CODE_EXT:
        return True
    if mode == "project":
        return name.lower().split(".")[0] in PROJECT_NAMES and ext in ("", ".md", ".txt", ".rst")
    return ext in TEXT_EXT or ext == ".pdf"


def _private(path: str, root: Path) -> bool:
    """Hidden or secret-looking anywhere below the root, or in the root's own path."""
    rel = os.path.relpath(path, root)
    return any(p.startswith(".") for p in Path(rel).parts) or bool(_SENSITIVE_RE.search(path))


def walk(root: Path, mode: str) -> Iterator[tuple[str, os.stat_result]]:
    scanned = 0
    for dirpath, dirnames, filenames in os.walk(root, followlinks=False):
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS and not os.path.islink(os.path.join(dirpath, d))
                             and not _private(os.path.join(dirpath, d), root)
                             and not os.path.exists(os.path.join(dirpath, d, "pyvenv.cfg")))
        for name in sorted(filenames):
            scanned += 1
            if scanned > MAX_SCAN:
                return
            full = os.path.join(dirpath, name)
            if not _wanted_name(name, mode) or _private(full, root):
                continue
            try:
                st = os.lstat(full)
            except OSError:
                continue
            if not stat.S_ISREG(st.st_mode):  # symlinks are never followed
                continue
            if st.st_size > (MAX_PDF_BYTES if name.lower().endswith(".pdf") else MAX_FILE_BYTES):
                continue
            yield full, st


class _Text(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.parts: list[str] = []
        self.skip = 0

    def handle_starttag(self, tag: str, attrs: Any) -> None:
        if tag in ("script", "style", "noscript", "template", "svg"):
            self.skip += 1
        elif tag in ("p", "br", "div", "li", "tr", "h1", "h2", "h3", "h4", "title"):
            self.parts.append("\n")

    def handle_endtag(self, tag: str) -> None:
        if tag in ("script", "style", "noscript", "template", "svg") and self.skip:
            self.skip -= 1

    def handle_data(self, data: str) -> None:
        if not self.skip:
            self.parts.append(data)


def html_text(markup: str) -> str:
    p = _Text()
    with contextlib.suppress(Exception):
        p.feed(markup)
        p.close()
    return re.sub(r"[ \t\r\f\v]+", " ", re.sub(r"\n\s*\n+", "\n", "".join(p.parts))).strip()


def extract(path: str, timeout: float = PDF_TIMEOUT) -> str:
    """The text of one file, "" for binaries, key material and anything unreadable."""
    try:
        if path.lower().endswith(".pdf"):
            code, out, _ = proc.run(["pdftotext", "-q", "-enc", "UTF-8", "-l", "300", path, "-"], timeout=max(1.0, timeout))
            text = out[: MAX_TEXT_CHARS * 4].decode("utf-8", "replace") if code == 0 else ""
        else:
            fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
            with os.fdopen(fd, "rb") as f:
                data = f.read(MAX_FILE_BYTES)
            if b"\x00" in data[:4096]:
                return ""
            text = data.decode("utf-8", "replace")
            if path.lower().endswith((".html", ".htm")):
                text = html_text(text)
    except (OSError, subprocess.SubprocessError):
        return ""
    return "" if _KEY_BLOCK.search(text) else text[:MAX_TEXT_CHARS]


def _virtual(state_dir: Path) -> list[tuple[str, str, str]]:
    """(id, title, text) for the to-do list and the calendar."""
    out = []
    d = state_io.read_json(Path(state_dir) / "ai-todos.json", {})
    items = d.get("items") if isinstance(d, dict) else None
    lines = [f"{'done' if i.get('done') else 'open'}: {i['text']}" for i in items or []
             if isinstance(i, dict) and isinstance(i.get("text"), str)]
    if lines:
        out.append(("modex:todos", "To-do list (Aufgaben)", "\n".join(lines)))
    d = state_io.read_json(Path(state_dir) / "ai-calendar.json", {})
    events = d.get("events") if isinstance(d, dict) else d
    lines = [" ".join(str(e.get(k) or "") for k in ("date", "start_time", "title", "location", "notes"))
             for e in (events if isinstance(events, list) else []) if isinstance(e, dict)]
    if lines:
        out.append(("modex:calendar", "Calendar (Kalender, Termine)", "\n".join(lines)))
    return out


# ---------------------------------------------------------------- the index

def _connect(state_dir: Path) -> sqlite3.Connection:
    path = db_path(state_dir)
    path.parent.mkdir(parents=True, exist_ok=True)
    os.close(os.open(path, os.O_RDWR | os.O_CREAT, 0o600))  # private from the start; journals inherit the mode
    os.chmod(path, 0o600)
    db = sqlite3.connect(path, timeout=2.0)
    try:
        db.execute("PRAGMA journal_mode=WAL")
        if db.execute("PRAGMA user_version").fetchone()[0] != VERSION:
            db.executescript(f"""
                DROP TABLE IF EXISTS files; DROP TABLE IF EXISTS docs; DROP TABLE IF EXISTS links; DROP TABLE IF EXISTS meta;
                CREATE TABLE files(path TEXT PRIMARY KEY, mtime INTEGER, size INTEGER, chars INTEGER, doc INTEGER);
                CREATE VIRTUAL TABLE docs USING fts5(path UNINDEXED, title, body, tokenize='unicode61 remove_diacritics 2');
                CREATE TABLE links(src TEXT, target TEXT);
                CREATE INDEX links_target ON links(target);
                CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT);
                PRAGMA user_version={VERSION};""")
    except BaseException:
        db.close()
        raise
    return db


def _open(state_dir: Path) -> sqlite3.Connection:
    """The index, rebuilt from nothing when the file is damaged."""
    try:
        return _connect(state_dir)
    except sqlite3.OperationalError:
        raise  # busy or unwritable: not damage
    except sqlite3.DatabaseError:
        for suffix in ("", "-wal", "-shm"):
            Path(str(db_path(state_dir)) + suffix).unlink(missing_ok=True)
        return _connect(state_dir)


def _remove(db: sqlite3.Connection, path: str) -> None:
    row = db.execute("SELECT doc FROM files WHERE path=?", (path,)).fetchone()
    if row and row[0] is not None:
        db.execute("DELETE FROM docs WHERE rowid=?", (row[0],))
    db.execute("DELETE FROM links WHERE src=?", (path,))
    db.execute("DELETE FROM files WHERE path=?", (path,))


def _store(db: sqlite3.Connection, path: str, title: str, text: str, mtime: int, size: int) -> None:
    _remove(db, path)
    doc = db.execute("INSERT INTO docs(path,title,body) VALUES(?,?,?)", (path, title, text)).lastrowid if text else None
    db.execute("INSERT INTO files VALUES(?,?,?,?,?)", (path, mtime, size, len(text), doc))
    if path.endswith(".md"):
        targets = {t.strip().casefold() for t in re.findall(r"\[\[([^\]|#\n]{1,80})", text)}
        db.executemany("INSERT INTO links VALUES(?,?)", [(path, t) for t in list(targets)[:50]])


def update(cfg: dict[str, Any] | None, state_dir: Path, max_seconds: float = RUN_SECONDS) -> dict[str, Any]:
    """Bring the index up to date. Only one run at a time; a run that hits its budget continues next time."""
    Path(state_dir).mkdir(parents=True, exist_ok=True)
    with open(Path(state_dir) / "ai-index.lock", "a+") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            return {"ok": True, "running": True}
        db = _open(state_dir)
        try:
            deadline = time.monotonic() + max_seconds
            known = {r[0]: (r[1], r[2]) for r in db.execute("SELECT path,mtime,size FROM files")}
            total = db.execute("SELECT COALESCE(SUM(chars),0) FROM files").fetchone()[0]
            seen: set[str] = set()
            changed, complete = 0, True
            for path, title, text in _virtual(state_dir):
                seen.add(path)
                _store(db, path, title, text, 0, len(text))
            for root, mode in roots(cfg):
                for path, st in walk(root, mode):
                    if path in seen:
                        continue
                    if len(seen) >= MAX_FILES or time.monotonic() > deadline:
                        complete = False
                        break
                    seen.add(path)
                    if known.get(path) == (st.st_mtime_ns, st.st_size):
                        continue
                    if total > MAX_TOTAL_CHARS:
                        complete = False
                        continue
                    text = extract(path, min(PDF_TIMEOUT, deadline - time.monotonic()))
                    total += len(text)
                    _store(db, path, os.path.basename(path), text, st.st_mtime_ns, st.st_size)
                    changed += 1
                    if changed % 25 == 0:
                        db.commit()
                if not complete and time.monotonic() > deadline:
                    break
            gone = [p for p in known if p not in seen] if complete else [p for p in known if p not in seen and not os.path.exists(p)]
            for p in gone:
                _remove(db, p)
            db.executemany("INSERT OR REPLACE INTO meta VALUES(?,?)",
                           [("updated", str(int(time.time()))), ("complete", "1" if complete else "0")])
            db.commit()
            n = db.execute("SELECT COUNT(*) FROM files WHERE doc IS NOT NULL").fetchone()[0]
            return {"ok": True, "running": False, "files": n, "changed": changed, "removed": len(gone), "complete": complete}
        finally:
            db.close()


def status(cfg: dict[str, Any] | None, state_dir: Path) -> dict[str, Any]:
    out: dict[str, Any] = {"roots": [{"path": str(r), "mode": m} for r, m in roots(cfg)], "files": 0, "updated": 0,
                           "complete": False, "running": False, "bytes": 0}
    lock_path = Path(state_dir) / "ai-index.lock"
    if lock_path.exists():
        with open(lock_path, "a+") as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except OSError:
                out["running"] = True
    if db_path(state_dir).exists():
        with contextlib.suppress(sqlite3.Error, ValueError), contextlib.closing(_connect(state_dir)) as db:
            meta = dict(db.execute("SELECT k,v FROM meta"))
            out.update(files=db.execute("SELECT COUNT(*) FROM files WHERE doc IS NOT NULL").fetchone()[0],
                       updated=int(meta.get("updated", 0)), complete=meta.get("complete") == "1",
                       bytes=db_path(state_dir).stat().st_size)
    return out


def _still_allowed(path: str, allowed: list[tuple[Path, str]]) -> bool:
    """Checked again at question time: the file or the settings may have changed since it was indexed."""
    if path.startswith("modex:"):
        return True
    if os.path.islink(path) or os.path.realpath(path) != path or not os.path.isfile(path):
        return False
    return any(root in Path(path).parents and not _private(path, root) and _wanted_name(os.path.basename(path), mode)
               for root, mode in allowed)


def search(query: str, cfg: dict[str, Any] | None, state_dir: Path, limit: int = 6) -> dict[str, Any]:
    """The best matching files with a snippet each, then notes joined to them by wikilinks."""
    words = [w for w in re.findall(r"\w+", query.casefold()) if len(w) > 1][:12]
    words = [w for w in words if w not in memory_store.STOPWORDS] or words
    if not words:
        return {"ok": False, "error": "query: words to search for are required"}
    if not db_path(state_dir).exists():
        return {"ok": True, "results": [], "stale": True, "note": "The index is being built right now; ask again in a minute."}
    allowed = roots(cfg)
    hits: list[dict[str, Any]] = []
    seen: set[str] = set()

    def add(path: str, title: str, snippet: str, via: str = "") -> None:
        if path in seen or not _still_allowed(path, allowed):
            return
        seen.add(path)
        item: dict[str, Any] = {"title": title, "snippet": " ".join(snippet.split())[:400]}
        if not path.startswith("modex:"):
            item["path"] = path
        if via:
            item["linkedFrom"] = via
        item["_key"] = path
        hits.append(item)

    try:
        with contextlib.closing(_connect(state_dir)) as db:
            deadline = time.monotonic() + 3.0
            db.set_progress_handler(lambda: int(time.monotonic() > deadline), 10000)
            quoted = [f'"{w}"*' for w in words]
            for expr in (" AND ".join(quoted), " OR ".join(quoted)):
                for path, title, snip in db.execute(
                        "SELECT path, title, snippet(docs, 2, '', '', ' … ', 48) FROM docs WHERE docs MATCH ? "
                        "ORDER BY bm25(docs, 0.0, 5.0, 1.0) LIMIT ?", (expr, limit * 3)):
                    if len(hits) < limit:
                        add(path, title, snip)
                if len(hits) >= 3:
                    break
            for hit in list(hits[:3]):  # follow [[links]] out of and into the best notes
                key = hit["_key"]
                if not key.endswith(".md"):
                    continue
                name = os.path.basename(key)[:-3]
                if name.casefold() == memory_store.INDEX.casefold():
                    continue
                rows = db.execute("SELECT target FROM links WHERE src=? LIMIT 10", (key,)).fetchall()
                near = [r for (t,) in rows if t != memory_store.INDEX.casefold()
                        for r in db.execute("SELECT path,title,substr(body,1,400) FROM docs WHERE lower(title)=? LIMIT 2", (t + ".md",))]
                near += db.execute("SELECT d.path,d.title,substr(d.body,1,400) FROM links l JOIN docs d ON d.path=l.src "
                                   "WHERE l.target=? LIMIT 5", (name.casefold(),)).fetchall()
                for path, title, body in near:
                    if len(hits) < limit + 3 and os.path.basename(path)[:-3].casefold() != memory_store.INDEX.casefold():
                        add(path, title, body, via=name)
            updated = db.execute("SELECT v FROM meta WHERE k='updated'").fetchone()
    except (sqlite3.Error, OSError):
        return {"ok": False, "error": "The search index is busy or damaged; it is being rebuilt."}
    for h in hits:
        h.pop("_key")
    stale = not updated or time.time() - int(updated[0]) > STALE_SEC
    return {"ok": True, "results": hits, "stale": stale}
