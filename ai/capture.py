"""What the shell runs to gather input for the assistant: record the microphone, wait for a screen region, read
the primary selection, delete an unused file. One JSON object per line on stdout. Standard library only; programs
are run with argv lists.

    capture.py record      "stop\\n" on stdin finishes; closing stdin or SIGTERM cancels and keeps nothing
    capture.py region      opens niri's screenshot UI and waits for the picture (same cancel rules)
    capture.py selection   the primary selection, clipped
    capture.py discard P   delete an unused recording or shot
"""

from __future__ import annotations

import array
import contextlib
import hashlib
import io
import json
import math
import os
import selectors
import signal
import subprocess
import sys
import time
import wave
from pathlib import Path
from typing import Any, Callable

sys.path.insert(0, str(Path(__file__).resolve().parent))

import i18n
import inputs

RATE = 16000
CHUNK = RATE // 20 * 2          # 50 ms of mono s16
MAX_SEC = 60.0
SILENCE_SEC = 1.8               # this much quiet after speech ends the recording
SPEECH_CHUNKS = 3               # 150 ms above the threshold count as speech
MIN_SPEECH_RMS = 0.012
MIN_SIGNAL_RMS = 0.002          # below this all the way through: the microphone delivered nothing
RECORD_ARGV = ["pw-record", "--raw", "--rate", str(RATE), "--channels", "1", "--format", "s16", "-"]
PICK_TIMEOUT = 60.0
MAX_SELECTION_BYTES = 64 * 1024
MAX_SELECTION_CHARS = 8000


class Cancelled(BaseException):
    pass


def emit(obj: dict[str, Any]) -> None:
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def _lang() -> str:
    v = os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or ""
    return "de" if v.lower().startswith("de") else "en"


def fail(key: str, *args: Any) -> None:
    emit({"type": "error", "text": i18n.t(key, _lang(), *args)})


# ---------------------------------------------------------------- recording

def rms(chunk: bytes) -> float:
    a = array.array("h", chunk[: len(chunk) // 2 * 2])
    if sys.byteorder == "big":
        a.byteswap()
    return math.sqrt(sum(x * x for x in a) / len(a)) / 32768 if a else 0.0


def level_of(r: float) -> float:
    """0..1 on a decibel scale, for the wave on screen."""
    return round(min(1.0, max(0.0, (20 * math.log10(r) + 55) / 45)), 3) if r > 0 else 0.0


class Voice:
    """Decides from the loudness of each chunk when the speaker is done."""

    def __init__(self) -> None:
        self.floor = 0.02
        self.loud = 0
        self.quiet = 0.0
        self.heard = False
        self.peak = 0.0

    def feed(self, r: float, seconds: float) -> bool:
        """True once speech was followed by enough silence."""
        self.peak = max(self.peak, r)
        self.floor = min(self.floor, max(r, 0.001))
        if r > max(MIN_SPEECH_RMS, self.floor * 3):
            self.loud += 1
            self.quiet = 0.0
            self.heard = self.heard or self.loud >= SPEECH_CHUNKS
        else:
            self.loud = 0
            self.quiet += seconds
        return self.heard and self.quiet >= SILENCE_SEC


def wav_bytes(pcm: bytes) -> bytes:
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm)
    return buf.getvalue()


def record(argv: list[str] = RECORD_ARGV, control: int = 0, max_sec: float = MAX_SEC) -> int:
    """Audio stays in memory until the recording is finished, so a cancelled one never touches the disk."""
    inputs.runtime_dir()
    inputs.sweep()
    try:
        child = subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    except OSError:
        fail("rec_missing")
        return 1
    voice, pcm, pending = Voice(), bytearray(), bytearray()
    limit = int(max_sec * RATE) * 2
    deadline = time.monotonic() + max_sec + 3
    reason = ""
    sel = selectors.DefaultSelector()
    try:
        assert child.stdout is not None
        sel.register(child.stdout.fileno(), selectors.EVENT_READ, "audio")
        sel.register(control, selectors.EVENT_READ, "control")
        emit({"type": "recording", "maxSec": int(max_sec)})
        command = b""
        while not reason:
            if time.monotonic() > deadline:
                reason = "limit"
            for key, _ in sel.select(0.2):
                data = os.read(key.fd, CHUNK)
                if key.data == "control":
                    if not data:
                        raise Cancelled
                    command += data[:64]
                    if b"stop" in command:
                        reason = reason or "stop"
                    continue
                if not data:
                    reason = reason or "ended"
                    sel.unregister(key.fd)
                    break
                pending += data
                while len(pending) >= CHUNK and reason in ("", "stop"):
                    piece = bytes(pending[:CHUNK])
                    del pending[:CHUNK]
                    pcm += piece
                    r = rms(piece)
                    done = voice.feed(r, 0.05)
                    emit({"type": "level", "v": level_of(r), "sec": round(len(pcm) / 2 / RATE, 2)})
                    if len(pcm) >= limit:
                        reason = "limit"
                    elif done:
                        reason = reason or "silence"
    finally:
        sel.close()
        child.kill()
        child.wait()
        if child.stdout:
            child.stdout.close()
    pcm += pending[: len(pending) // 2 * 2]
    del pcm[limit:]
    if reason == "ended" and len(pcm) < RATE:  # the recorder gave up at once: no sound server or no microphone
        fail("rec_failed")
        return 1
    voice.peak = max(voice.peak, rms(bytes(pending)))
    if voice.peak < MIN_SIGNAL_RMS or (reason == "limit" and not voice.heard):
        fail("rec_silent")
        return 0
    path = inputs.new_path("voice", ".wav")
    inputs.write_private(path, wav_bytes(bytes(pcm)))
    try:
        emit({"type": "recorded", "path": str(path), "seconds": round(len(pcm) / 2 / RATE, 1), "reason": reason})
    except BaseException:
        inputs.discard(str(path))
        raise
    return 0


# ---------------------------------------------------------------- screen region

def _clipboard_png() -> bytes | None:
    try:
        r = subprocess.run(["wl-paste", "--no-newline", "--type", "image/png"], capture_output=True, timeout=5,
                           stdin=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired):
        return None
    ok = r.returncode == 0 and r.stdout.startswith(b"\x89PNG") and len(r.stdout) <= inputs.MAX_IMAGE_BYTES
    return r.stdout if ok else None


def _complete_png(path: Path) -> bool:
    try:
        with open(path, "rb") as f:
            if f.read(4) != b"\x89PNG":
                return False
            f.seek(-8, os.SEEK_END)
            return f.read(4) == b"IEND"
    except OSError:
        return False


def region(
    control: int = 0,
    timeout: float = PICK_TIMEOUT,
    clipboard: Callable[[], bytes | None] = _clipboard_png,
    open_ui: Callable[[Path], bool] | None = None,
    poll: float = 0.25,
) -> int:
    """niri's own screenshot UI. Enter saves to our path (and copies); Ctrl+C only copies. Esc leaves no trace,
    so a cancelled pick ends with the timeout, a second request or closing stdin."""
    inputs.runtime_dir()
    inputs.sweep()
    path = inputs.new_path("shot", ".png")

    def default_open(p: Path) -> bool:
        try:
            return subprocess.run(["niri", "msg", "action", "screenshot", "--show-pointer", "false", "--path", str(p)],
                                  stdin=subprocess.DEVNULL, capture_output=True, timeout=5).returncode == 0
        except (OSError, subprocess.TimeoutExpired):
            return False

    done = False
    sel = selectors.DefaultSelector()
    try:
        sel.register(control, selectors.EVENT_READ)
        before = clipboard()
        old = hashlib.sha256(before).digest() if before else b""
        if not (open_ui or default_open)(path):
            fail("pick_failed")
            return 1
        emit({"type": "picking"})
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if sel.select(poll):
                if not os.read(control, 64):
                    raise Cancelled
                raise Cancelled  # anything on stdin means stop
            if not _complete_png(path):
                now = clipboard()
                if not now or hashlib.sha256(now).digest() == old:
                    continue
                time.sleep(poll)  # the file may still be on its way
                if not _complete_png(path):
                    with contextlib.suppress(OSError):
                        path.unlink()
                    inputs.write_private(path, now)
            os.chmod(path, 0o600)
            if path.stat().st_size > inputs.MAX_IMAGE_BYTES:
                fail("pick_large")
                return 1
            emit({"type": "image", "path": str(path)})
            done = True
            return 0
        emit({"type": "cancelled"})
        return 0
    finally:
        sel.close()
        if not done:
            inputs.discard(str(path))


# ---------------------------------------------------------------- primary selection

def selection(argv: list[str] = ["wl-paste", "--primary", "--no-newline", "--type", "text"], timeout: float = 3.0) -> int:
    raw = b""
    try:
        child = subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    except OSError:
        fail("sel_missing")
        return 1
    sel = selectors.DefaultSelector()
    try:
        assert child.stdout is not None
        sel.register(child.stdout.fileno(), selectors.EVENT_READ)
        deadline = time.monotonic() + timeout
        while len(raw) <= MAX_SELECTION_BYTES and time.monotonic() < deadline:
            if not sel.select(0.2):
                continue
            data = os.read(child.stdout.fileno(), 8192)
            if not data:
                break
            raw += data
    finally:
        sel.close()
        child.kill()
        child.wait()
        if child.stdout:
            child.stdout.close()
    text = clean_text(raw[:MAX_SELECTION_BYTES].decode("utf-8", "replace"))
    if not text.strip():
        fail("sel_empty")
        return 0
    emit({"type": "selection", "text": text[:MAX_SELECTION_CHARS],
          "clipped": len(text) > MAX_SELECTION_CHARS or len(raw) > MAX_SELECTION_BYTES})
    return 0


def clean_text(text: str) -> str:
    return "".join(c for c in text.replace("\r\n", "\n") if c in "\n\t" or (c >= " " and c != "\x7f"))


# ---------------------------------------------------------------- entry point

def main(argv: list[str]) -> int:
    def stop(signum: int, _frame: Any) -> None:
        raise Cancelled

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGHUP, stop)
    try:
        if argv == ["record"]:
            return record()
        if argv == ["region"]:
            return region()
        if argv == ["selection"]:
            return selection()
        if len(argv) == 2 and argv[0] == "discard":
            return 0 if inputs.discard(argv[1]) else 1
    except (Cancelled, KeyboardInterrupt, BrokenPipeError):
        return 130
    except inputs.InputError:
        fail("no_runtime")
        return 1
    sys.stderr.write("usage: capture.py record | region | selection | discard <path>\n")
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
