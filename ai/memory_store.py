"""Long-term memory as a vault of plain Markdown notes (opens as a graph in Obsidian).

One note per person, project, preference or fact, joined with [[wikilinks]], plus the index note Modex.md.
Daily/ holds past questions and answers, Routines/ the reports of unattended runs.

The vault belongs to the user. Modex only adds lines, each ending in a block id that carries a hash of the line
(`^m-1a2b3c4d`), and only ever removes a line of its own that is still unchanged."""

from __future__ import annotations

import hashlib
import os
import re
import time
from datetime import datetime
from pathlib import Path
from typing import Any

import state_io
import tools_extra

KINDS: dict[str, str] = {"person": "People", "project": "Projects", "preference": "Preferences", "fact": "Facts"}
INDEX = "Modex"
MAX_TEXT = 400
MAX_NAME = 60
MAX_NOTES = 2000
MAX_NOTE_BYTES = 256 * 1024
MAX_DAILY_BYTES = 512 * 1024
MAX_LINKS = 8
_INDEX_START, _INDEX_END = "<!-- modex:index -->", "<!-- /modex:index -->"
_CTRL_RE = re.compile(r"[\x00-\x1f\x7f  ]+")
_NAME_BAD = re.compile(r"[\x00-\x1f\x7f/\\:*?\"<>|#^\[\]  ]+")
_MARKED = re.compile(r"^(?P<body>.*?) \^m-(?P<hash>[0-9a-f]{8})$")
# words that mean a secret is being spelled out; long random-looking tokens are checked separately
_SECRET_WORDS = re.compile(r"(?i)password|passwort|passwd|\bpin\b|api[ _-]?key|\btoken\b|\bsecret\b|private key|credit card|"
                           r"kreditkarte|\biban\b|\bssn\b|bearer|AIza|\bsk-|ghp_|BEGIN [A-Z ]*KEY|\b\d{13,19}\b")
_LONG_TOKEN = re.compile(r"[A-Za-z0-9+/_=-]{28,}")


def looks_secret(text: str) -> bool:
    """True when text appears to contain a password, API key, token, or private credential."""
    s = str(text or "")
    return bool(_SECRET_WORDS.search(s) or _LONG_TOKEN.search(s))


def vault_dir(cfg: dict[str, Any] | None = None) -> Path:
    """MODEX_VAULT, else shell.json ai.vault (a normal folder inside the home directory), else ~/Documents/Modex."""
    home = tools_extra.home()
    env = os.environ.get("MODEX_VAULT")
    if env:
        return Path(env)
    ai = cfg.get("ai") if isinstance(cfg, dict) else None
    raw = ai.get("vault") if isinstance(ai, dict) else None
    if isinstance(raw, str) and raw.strip() and "\x00" not in raw:
        p = Path(os.path.expanduser(raw.strip()))
        p = p if p.is_absolute() else home / p
        real, h = Path(os.path.realpath(p)), Path(os.path.realpath(home))
        if h in real.parents and not tools_extra.is_private_path(real, h):
            return p
    return home / "Documents" / "Modex"


def safe_name(raw: Any) -> str | None:
    """A file name that cannot leave its folder, hide itself or break a wikilink."""
    if not isinstance(raw, str):
        return None
    s = " ".join(_NAME_BAD.sub(" ", raw).split()).strip(" .")[:MAX_NAME].strip(" .")
    return s or None


def _line(body: str) -> str:
    return f"{body} ^m-{hashlib.sha1(body.encode()).hexdigest()[:8]}"


def _own(line: str) -> str | None:
    """The text of a line Modex wrote and nobody has edited since, else None."""
    m = _MARKED.match(line.rstrip())
    if not m or hashlib.sha1(m["body"].encode()).hexdigest()[:8] != m["hash"]:
        return None
    return m["body"]


def _usable(vault: Path, path: Path) -> bool:
    """A regular (or missing) file really inside the vault, reached without a symlinked note or folder."""
    root = os.path.realpath(vault)
    return (not path.is_symlink() and (path.parent == vault or not path.parent.is_symlink())
            and os.path.realpath(path).startswith(root + os.sep) and (path.is_file() or not path.exists()))


def _read(path: Path) -> str | None:
    """The file's text, "" when it does not exist, None when it cannot be used."""
    try:
        if path.stat().st_size > MAX_NOTE_BYTES * 4:
            return None
        return path.read_text(encoding="utf-8")
    except FileNotFoundError:
        return ""
    except (OSError, UnicodeError):
        return None


def _update(vault: Path, path: Path, change: Any) -> bool:
    """Read, change, write atomically; start over if the user saved the note in between. change(old) -> new or None."""
    for _ in range(3):
        if not _usable(vault, path):
            return False
        old = _read(path)
        if old is None:
            return False
        new = change(old)
        if new is None or new == old:
            return True
        if _read(path) != old:
            continue
        mode = path.stat().st_mode & 0o777 if path.exists() else 0o600
        state_io.atomic_write(path, new, mode=mode)
        return True
    return False


def notes(vault: Path) -> list[tuple[str, str, Path]]:
    """(kind, name, path) of every memory note (not the index, daily notes or reports)."""
    out: list[tuple[str, str, Path]] = []
    for kind, folder in KINDS.items():
        d = vault / folder
        if d.is_symlink() or not d.is_dir():
            continue
        for p in sorted(d.glob("*.md"))[:MAX_NOTES]:
            if not p.is_symlink() and p.is_file() and not p.name.startswith("."):
                out.append((kind, p.stem, p))
    return out[:MAX_NOTES]


def _body(text: str) -> list[str]:
    """The content lines of a note, without frontmatter, headings and block ids."""
    if text.startswith("---\n"):
        end = text.find("\n---", 4)
        text = text[end + 4:] if end >= 0 else text
    out = []
    for line in text.splitlines():
        m = _MARKED.match(line.rstrip())
        line = (m["body"] if m else line).strip()
        if line and not line.startswith("#"):
            out.append(line)
    return out


def _write_index(vault: Path) -> None:
    block = [_INDEX_START]
    all_notes = notes(vault)
    for kind, folder in KINDS.items():
        names = [n for k, n, _ in all_notes if k == kind]
        if names:
            block += [f"## {folder}", *(f"- [[{n}]]" for n in names)]
    block.append(_INDEX_END)
    managed = "\n".join(block)

    def change(old: str) -> str:
        if not old:
            return f"# {INDEX}\n\nWhat the assistant remembers. Text outside the marked block is yours.\n\n{managed}\n"
        a, b = old.find(_INDEX_START), old.find(_INDEX_END)
        if 0 <= a < b:
            return old[:a] + managed + old[b + len(_INDEX_END):]
        return old.rstrip("\n") + "\n\n" + managed + "\n"

    _update(vault, vault / f"{INDEX}.md", change)


def _lock(state_dir: Path):
    return state_io.locked(Path(state_dir) / "ai-vault")


def remember(vault: Path, state_dir: Path, text: Any, *, name: Any = None, kind: str = "fact", links: Any = None) -> dict[str, Any]:
    if not isinstance(text, str):
        return {"ok": False, "error": "text required"}
    text = " ".join(_CTRL_RE.sub(" ", text).split())
    if not text or len(text) > MAX_TEXT:
        return {"ok": False, "error": f"text: 1-{MAX_TEXT} characters"}
    if kind not in KINDS:
        return {"ok": False, "error": f"kind must be one of {', '.join(KINDS)}"}
    title = safe_name(name) or safe_name(" ".join(text.split()[:7]))
    if not title or title.casefold() == INDEX.casefold():
        return {"ok": False, "error": "name: a short note title is required"}
    linked: list[str] = []
    for raw in (links if isinstance(links, list) else [])[:MAX_LINKS]:
        target = safe_name(raw)
        if target and target.casefold() != title.casefold() and target not in linked:
            linked.append(target)
    if any(_SECRET_WORDS.search(s) or _LONG_TOKEN.search(s) for s in (text, title, *linked)):
        return {"ok": False, "error": "I don't store passwords, keys or other secrets."}
    state: dict[str, bool] = {}
    try:
        with _lock(state_dir):
            existing = notes(vault)
            hit = next(((k, n, p) for k, n, p in existing if n.casefold() == title.casefold()), None)
            if hit:
                kind, title, path = hit
            else:
                if len(existing) >= MAX_NOTES:
                    return {"ok": False, "error": "The memory is full; forget something first."}
                path = vault / KINDS[kind] / f"{title}.md"
            if path.parent.is_symlink():
                return {"ok": False, "error": "That memory folder is a link; nothing was written."}
            path.parent.mkdir(parents=True, exist_ok=True)

            def change(old: str) -> str | None:
                have = [line.casefold() for line in _body(old)]
                add = []
                state["duplicate"] = f"- {text}".casefold() in have
                if not state["duplicate"]:
                    add.append(_line(f"- {text}"))
                fresh = [t for t in linked if not any(f"[[{t}]]".casefold() in line for line in have)]
                if fresh:
                    add.append(_line("Related: " + " ".join(f"[[{t}]]" for t in fresh)))
                state["full"] = bool(add) and len(old) > MAX_NOTE_BYTES
                if not add or state["full"]:
                    return None
                base = old or f"---\ntype: {kind}\nsource: modex\n---\n# {title}\n\n"
                return base + ("" if base.endswith("\n") else "\n") + "\n".join(add) + "\n"

            if not _update(vault, path, change):
                return {"ok": False, "error": "The note could not be written safely."}
            if state.get("full"):
                return {"ok": False, "error": "That note is full."}
            _write_index(vault)
    except OSError:
        return {"ok": False, "error": "The memory folder cannot be written."}
    return {"ok": True, "stored": text, "note": title, "kind": kind, "path": str(path),
            "mark": _line(f"- {text}")[-8:],
            **({"duplicate": True} if state.get("duplicate") else {})}


def _tokens(text: str) -> set[str]:
    return {w for w in re.findall(r"\w{3,}", text.casefold()) if w not in STOPWORDS}


STOPWORDS = frozenset("""the and for with that this what who when where how are was you your about from have has not can will
der die das und ist ein eine einen mit von den dem was wer wie wann ich mein meine mir dir über ueber auf für fuer
nicht sind war bei als auch bitte please tell know remember weißt does did""".split())


def _ranked(vault: Path, query: str) -> list[tuple[int, str, str, Path, list[str]]]:
    want = _tokens(query)
    out = []
    for kind, name, path in notes(vault):
        lines = [x for x in _body(_read(path) or "") if not _SECRET_WORDS.search(x)]
        words = _tokens(" ".join(lines))
        title = _tokens(name)

        def hits(pool: set[str]) -> int:  # "vegetarian" also finds "vegetarisch"
            return sum(1 for w in want if w in pool or (len(w) >= 6 and any(p.startswith(w[:6]) for p in pool)))

        out.append((3 * hits(title) + hits(words), kind, name, path, lines))
    out.sort(key=lambda r: (-r[0], r[1] != "preference", r[2].casefold()))
    return out


def recall(vault: Path, query: str | None = None, limit: int = 8) -> dict[str, Any]:
    q = (query or "").strip()
    rows = _ranked(vault, q)
    if q:
        low = q.casefold()
        rows = [r for r in rows if r[0] > 0 or low in r[2].casefold() or any(low in x.casefold() for x in r[4])]
    found = [{"note": n, "kind": k, "path": str(p), "text": "\n".join(lines)[:600]} for _, k, n, p, lines in rows[:limit]]
    return {"ok": True, "notes": found, "count": len(rows)}


def context(vault: Path, prompt: str, limit_chars: int = 700) -> list[str]:
    """What the model gets with a question: the notes that match it, the notes they link to, then preferences."""
    rows = _ranked(vault, prompt)
    hits = [r for r in rows if r[0] > 0]
    linked = {t.casefold() for r in hits[:4] for line in r[4] for t in re.findall(r"\[\[([^\]|#]+)", line)}
    near = [r for r in rows if r[0] == 0 and r[2].casefold() in linked]
    prefs = [r for r in rows if r[0] == 0 and r[1] == "preference" and r not in near]
    out: list[str] = []
    used = 0
    for _, kind, name, _, lines in hits + near + prefs:
        facts = "; ".join(x.removeprefix("- ") for x in lines if not x.startswith("Related:"))
        if not facts:
            continue
        entry = f"[{kind}] {name}: {facts}"[:240]
        if used + len(entry) > limit_chars:
            break
        out.append(entry)
        used += len(entry) + 3
    return out


def forget(vault: Path, state_dir: Path, query: Any) -> dict[str, Any]:
    """Remove Modex's own unchanged lines: all of a note when the query is its name, else the lines containing it."""
    q = " ".join(str(query or "").split()).casefold()
    if len(q) < 3:
        return {"ok": False, "error": "query: at least 3 characters"}
    with _lock(state_dir):
        plan: list[tuple[str, Path, set[str]]] = []
        edited: list[str] = []
        exact = [r for r in notes(vault) if r[1].casefold() == q]
        for _, name, path in exact or notes(vault):
            drop: set[str] = set()
            text = _read(path) or ""
            for line in text.splitlines():
                own = _own(line)
                if own is not None:
                    if exact or (not own.startswith("Related:") and q in own.casefold()):
                        drop.add(line)
                elif (exact or q in line.casefold()) and line.strip() and not line.startswith(("#", "---", "type:", "source:")):
                    edited.append(str(path))
            if drop:
                plan.append((name, path, drop))
        total = sum(len(d) for *_, d in plan)
        if not exact and total > 5:
            return {"ok": False, "error": f"'{query}' matches {total} entries ({', '.join(n for n, *_ in plan[:6])}); be more specific."}
        if not plan:
            if edited:
                return {"ok": False, "error": f"Only text written or edited by you matches; it stays. Edit it yourself: {edited[0]}"}
            return {"ok": False, "error": f"Nothing remembered matches '{query}'"}
        removed: list[str] = []
        for _, path, drop in plan:
            def change(old: str, drop: set[str] = drop) -> str:
                return "".join(x for x in old.splitlines(keepends=True) if x.rstrip("\r\n") not in drop)

            if not _update(vault, path, change):
                continue
            removed += [_own(x) or x for x in drop]
            skeleton = (rf"---\ntype: \w+\nsource: modex\n---\n# {re.escape(path.stem)}\n\s*"
                        r"(?:Related: [^\n]* \^m-[0-9a-f]{8}\n\s*)*")
            if re.fullmatch(skeleton, _read(path) or ""):
                path.unlink(missing_ok=True)  # only Modex's empty frame is left
        _write_index(vault)
    return {"ok": True, "forgotten": len(removed), "removed": [r.removeprefix("- ")[:80] for r in removed],
            **({"kept": "some matching text was written or edited by the user and was kept"} if edited else {})}


def history_enabled(cfg: dict[str, Any] | None) -> bool:
    ai = cfg.get("ai") if isinstance(cfg, dict) else None
    return not (isinstance(ai, dict) and ai.get("history", True) is False)


def _clip_report(text: str, limit: int) -> str:
    text = "".join(c for c in text if c in "\n\t" or c >= " ")[:limit]
    return _LONG_TOKEN.sub("[…]", text)


def _append(vault: Path, state_dir: Path, folder: str, stem: str, entry: str) -> str | None:
    try:
        with _lock(state_dir):
            d = vault / folder
            if d.is_symlink():
                return None
            d.mkdir(parents=True, exist_ok=True)
            path = d / f"{stem}.md"

            def change(old: str) -> str | None:
                if len(old) > MAX_DAILY_BYTES:
                    return None
                base = old or f"# {stem}\n\n[[{INDEX}]]\n"
                return base.rstrip("\n") + "\n\n" + entry + "\n"

            return str(path) if _update(vault, path, change) else None
    except OSError:
        return None


def add_daily(vault: Path, state_dir: Path, question: str, answer: str, now: float | None = None) -> bool:
    """Append one question and answer to today's note. Anything that looks like a secret is not written at all."""
    if not question.strip() or not answer.strip() or _SECRET_WORDS.search(question + "\n" + answer):
        return False
    when = datetime.fromtimestamp(time.time() if now is None else now)
    q = " ".join(_clip_report(question, 400).split())
    a = "\n".join("> " + x for x in _clip_report(answer, 1500).strip().splitlines())
    return _append(vault, state_dir, "Daily", f"{when:%Y-%m-%d}", f"## {when:%H:%M}\n{q}\n\n{a}") is not None


def save_report(vault: Path, state_dir: Path, title: str, text: str, now: float | None = None) -> str | None:
    """A routine's result as a note in Routines/ (appended when the routine ran earlier the same day)."""
    when = datetime.fromtimestamp(time.time() if now is None else now)
    body = _clip_report(text, 6000).strip()
    if _SECRET_WORDS.search(body):
        body = "(The result looked like it contained a secret and was not saved.)"
    return _append(vault, state_dir, "Routines", f"{safe_name(title) or 'Routine'} {when:%Y-%m-%d}", f"## {when:%H:%M}\n{body}")


def import_notes(vault: Path, state_dir: Path) -> int:
    """Take over the old ai-notes.json once. The old file stays where it is."""
    marker = Path(state_dir) / "ai-notes-imported"
    if marker.exists() or not (Path(state_dir) / "ai-notes.json").is_file():
        return 0
    done = 0
    for f in tools_extra.load_facts(state_dir)[:100]:
        done += bool(remember(vault, state_dir, f["text"], kind="fact").get("ok"))
    try:
        if done or not tools_extra.load_facts(state_dir):
            state_io.atomic_write(marker, f"{done}\n")
    except OSError:
        pass  # try again next time
    return done


def forget_note(vault: Path, state_dir: Path, note: str, mark: str | None = None) -> dict[str, Any]:
    """The settings page and Undo: remove Modex's unchanged lines of exactly this note, or only the one with `mark`."""
    with _lock(state_dir):
        hit = next((p for _, n, p in notes(vault) if n == note), None)
        if hit is None:
            return {"ok": False, "error": "That note is not in the memory."}
        drop = {line for line in (_read(hit) or "").splitlines()
                if _own(line) is not None and (mark is None or line.endswith(f" ^m-{mark}"))}
        if not drop:
            return {"ok": False, "error": "Only text written or edited by you is left; it stays."}

        def change(old: str) -> str:
            return "".join(x for x in old.splitlines(keepends=True) if x.rstrip("\r\n") not in drop)

        if not _update(vault, hit, change):
            return {"ok": False, "error": "The note could not be written safely."}
        skeleton = (rf"---\ntype: \w+\nsource: modex\n---\n# {re.escape(hit.stem)}\n\s*"
                    r"(?:Related: [^\n]* \^m-[0-9a-f]{8}\n\s*)*")
        if re.fullmatch(skeleton, _read(hit) or ""):
            hit.unlink(missing_ok=True)
        _write_index(vault)
    return {"ok": True, "forgotten": len(drop)}


def listing(vault: Path) -> dict[str, Any]:
    rows = [{"note": n, "kind": k, "path": str(p), "lines": [x[:200] for x in _body(_read(p) or "")][:20]} for k, n, p in notes(vault)]
    return {"vault": str(vault), "count": len(rows), "notes": rows[:300]}
