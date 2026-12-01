"""Files handed from the shell to one assistant turn (a voice recording, a screen region) and how they are read.

They live in $XDG_RUNTIME_DIR/modex (0700, files 0600). A file is accepted only from there, only as a regular
file of this user within the size cap, and it is deleted as soon as it was read. Standard library only."""

from __future__ import annotations

import contextlib
import os
import re
import secrets
import stat
import time
from pathlib import Path

AUDIO_TYPES = {".wav": "audio/wav", ".ogg": "audio/ogg", ".opus": "audio/opus", ".mp3": "audio/mp3", ".m4a": "audio/m4a"}
IMAGE_TYPES = {".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".webp": "image/webp"}
MAX_AUDIO_BYTES = 10 * 1024 * 1024
MAX_IMAGE_BYTES = 30 * 1024 * 1024
STALE_SEC = 600                     # leftovers of a crashed helper are removed after this long
_OWN_NAME = re.compile(r"(voice|shot)-[0-9a-f]{16}\.[a-z0-9]{3,4}")


class InputError(Exception):
    """code: "runtime" | "path" | "type" | "size" | "read"."""

    def __init__(self, code: str):
        super().__init__(code)
        self.code = code


def runtime_dir(create: bool = True) -> Path:
    base = os.environ.get("XDG_RUNTIME_DIR", "")
    if not os.path.isabs(base) or not os.path.isdir(base):
        raise InputError("runtime")
    d = Path(base) / "modex"
    if create:
        with contextlib.suppress(FileExistsError):
            os.mkdir(d, 0o700)
    try:
        st = os.lstat(d)
    except OSError as exc:
        raise InputError("runtime") from exc
    if not stat.S_ISDIR(st.st_mode) or st.st_uid != os.getuid():
        raise InputError("runtime")
    if st.st_mode & 0o077:
        os.chmod(d, 0o700)
    return d


def new_path(kind: str, suffix: str) -> Path:
    return runtime_dir() / f"{kind}-{secrets.token_hex(8)}{suffix}"


def write_private(path: Path, data: bytes) -> None:
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(data)
    except BaseException:
        with contextlib.suppress(OSError):
            os.unlink(path)
        raise


def _inside(path: str) -> Path:
    """The path, only if it names an entry directly in our runtime folder (no links or ".." on the way)."""
    d = runtime_dir(create=False)
    p = Path(path)
    if not p.is_absolute() or p.name in ("", ".", "..") or str(p) != path:
        raise InputError("path")
    if os.path.realpath(p.parent) != os.path.realpath(d):
        raise InputError("path")
    return Path(os.path.realpath(d)) / p.name


def consume(path: str, types: dict[str, str], cap: int) -> tuple[bytes, str]:
    """(contents, mime type) of a handed-over file, which is gone afterwards, whatever happens.

    Anything that is not a plain file of this user in the runtime folder is refused and left alone."""
    p = _inside(path)
    try:
        fd = os.open(p, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except OSError as exc:
        raise InputError("path") from exc
    st = os.fstat(fd)
    if not stat.S_ISREG(st.st_mode) or st.st_uid != os.getuid():
        os.close(fd)
        raise InputError("path")
    with os.fdopen(fd, "rb") as f:
        try:
            mime = types.get(p.suffix.lower())
            if mime is None:
                raise InputError("type")
            if st.st_size == 0 or st.st_size > cap:
                raise InputError("size")
            data = f.read(cap + 1)
            if len(data) > cap:
                raise InputError("size")
            return data, mime
        except OSError as exc:
            raise InputError("read") from exc
        finally:
            with contextlib.suppress(OSError):
                os.unlink(p)


def discard(path: str) -> bool:
    """Delete a file one of our helpers made. Nothing else is ever removed."""
    try:
        p = _inside(path)
        if not _OWN_NAME.fullmatch(p.name) or not stat.S_ISREG(os.lstat(p).st_mode):
            return False
        os.unlink(p)
        return True
    except (InputError, OSError):
        return False


def sweep(now: float | None = None) -> None:
    """Remove recordings and shots nobody picked up."""
    now = time.time() if now is None else now
    with contextlib.suppress(InputError, OSError):
        for p in runtime_dir(create=False).iterdir():
            with contextlib.suppress(OSError):
                if _OWN_NAME.fullmatch(p.name) and now - os.lstat(p).st_mtime > STALE_SEC:
                    p.unlink()
