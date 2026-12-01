"""Desktop context, vision capture, app resolution, and pointer/keyboard control for Niri."""

from __future__ import annotations

import base64
import io
import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path
from typing import Any, Callable

import i18n

# Common friendly aliases -> .desktop / binary candidates
APP_ALIASES: dict[str, tuple[str, ...]] = {
    "browser": ("vivaldi", "firefox", "chromium", "google-chrome", "brave", "zen-browser", "librewolf"),
    "chrome": ("google-chrome", "google-chrome-stable", "chromium"),
    "code": ("code", "code-oss", "codium"),
    "vscode": ("code", "code-oss", "codium"),
    "terminal": ("alacritty", "foot", "kitty", "ghostty", "wezterm"),
    "term": ("alacritty", "foot", "kitty", "ghostty", "wezterm"),
    "files": ("nautilus", "thunar", "dolphin", "nemo", "pcmanfm"),
    "file manager": ("nautilus", "thunar", "dolphin", "nemo", "pcmanfm"),
    "calc": ("gnome-calculator", "qalculate-gtk", "kcalc"),
    "calculator": ("gnome-calculator", "qalculate-gtk", "kcalc"),
    "music": ("spotify", "rhythmbox", "elisa"),
    "chat": ("whatsapp-for-linux", "wasistlos", "zapzap", "discord", "vesktop", "telegram-desktop", "signal-desktop"),
    "whatsapp": ("whatsapp-for-linux", "wasistlos", "zapzap", "whatsapp-desktop", "whatsapp"),
    "telegram": ("telegram-desktop", "org.telegram.desktop"),
    "signal": ("signal-desktop", "org.signal.Signal"),
    "mail": ("thunderbird", "geary", "evolution", "betterbird"),
    "email": ("thunderbird", "geary", "evolution", "betterbird"),
    "calendar": ("thunderbird", "gnome-calendar", "korganizer", "evolution"),
    "notes": ("obsidian", "logseq", "joplin-desktop"),
    "slack": ("slack",),
}


def run_cmd(
    cmd: list[str],
    timeout: float = 5.0,
    stdin_text: str | None = None,
    env: dict[str, str] | None = None,
) -> tuple[bool, str]:
    # wl-copy leaves a child behind that serves the clipboard and keeps captured pipes open: never capture it
    sink = subprocess.DEVNULL if cmd[0] == "wl-copy" else subprocess.PIPE
    try:
        res = subprocess.run(
            cmd,
            input=stdin_text,
            stdout=sink,
            stderr=sink,
            text=True,
            timeout=timeout,
            stdin=None if stdin_text is not None else subprocess.DEVNULL,
            env=env,
        )
        if res.returncode == 0:
            return True, (res.stdout or res.stderr or "").strip()
        return False, i18n.cmd_error(cmd, (res.stderr or res.stdout or "").strip())
    except Exception as exc:
        return False, i18n.cmd_error(cmd, f"error: {exc}")


def niri_json(what: str) -> Any:
    ok, raw = run_cmd(["niri", "msg", "-j", what])
    if ok and raw:
        try:
            return json.loads(raw)
        except ValueError:
            pass
    return None


def get_focused_output_geometry() -> dict[str, Any]:
    """Return logical width/height/scale of the focused niri output."""
    out = niri_json("focused-output")
    if isinstance(out, dict):
        logical = out.get("logical") or {}
        if logical.get("width") and logical.get("height"):
            return {
                "name": out.get("name", ""),
                "width": int(logical["width"]),
                "height": int(logical["height"]),
                "scale": float(logical.get("scale", 1.0)),
            }
    return {"name": "", "width": 1920, "height": 1080, "scale": 1.0}


def get_extended_context(
    cfg: dict[str, Any] | None = None,
    state_dir: Path | None = None,
    config_dir: Path | None = None,
) -> dict[str, Any]:
    """Rich, compact harness context injected into the system prompt (<15ms, no network)."""
    now = time.localtime()
    ctx: dict[str, Any] = {
        "now": time.strftime("%Y-%m-%d %H:%M %a %Z", now),
        "output": get_focused_output_geometry(),
        "input_backend": detect_input_backend() or detect_keyboard_backend() or "none",
    }

    wins_raw = niri_json("windows")
    if isinstance(wins_raw, list):
        ctx["windows"] = [
            {
                "id": w.get("id"),
                "app_id": str(w.get("app_id") or "")[:60],
                "title": str(w.get("title") or "")[:80],
                "workspace_id": w.get("workspace_id"),
                "focused": bool(w.get("is_focused")),
            }
            for w in wins_raw[:25]
            if isinstance(w, dict)
        ]

    if isinstance(cfg, dict):
        shell = {}
        if cfg.get("theme"):
            shell["theme"] = cfg["theme"]
        if cfg.get("barStyle"):
            shell["barStyle"] = cfg["barStyle"]
        if shell:
            ctx["shell"] = shell

    # Battery (instant sysfs read)
    try:
        ps_dir = Path("/sys/class/power_supply")
        if ps_dir.exists():
            for bat in sorted(ps_dir.glob("BAT*")):
                cap = bat / "capacity"
                stat = bat / "status"
                if cap.exists():
                    ctx["battery"] = f"{cap.read_text().strip()}% ({stat.read_text().strip() if stat.exists() else 'Unknown'})"
                    break
    except OSError:
        pass

    # Currently playing media (only if playerctl is installed and active)
    if shutil.which("playerctl"):
        ok_s, st = run_cmd(["playerctl", "status"], timeout=0.6)
        if ok_s and st in ("Playing", "Paused"):
            _, meta = run_cmd(["playerctl", "metadata", "--format", "{{artist}} - {{title}}"], timeout=0.6)
            ctx["media"] = {"status": st, "track": meta[:100]}

    # Active timers + cached city from state_dir (zero network)
    if state_dir is not None:
        try:
            t_path = state_dir / "ai-timers.json"
            if t_path.exists():
                now_ts = int(time.time())
                items = json.loads(t_path.read_text(encoding="utf-8"))
                items = items if isinstance(items, list) else []
                active = [
                    {"label": t.get("label", "Timer"), "remainingSec": int(t["endsAt"]) - now_ts}
                    for t in items
                    if isinstance(t, dict) and int(t.get("endsAt", 0)) > now_ts
                ]
                if active:
                    ctx["timers"] = active[:5]
        except Exception:
            pass
        try:
            import comm_tools
            cal = comm_tools.upcoming_calendar_context(state_dir)
            if cal:
                ctx["calendar"] = cal
        except Exception:
            pass
    ai_cfg = cfg.get("ai") if isinstance(cfg, dict) and isinstance(cfg.get("ai"), dict) else {}
    if isinstance(ai_cfg.get("city"), str) and ai_cfg["city"].strip():
        ctx["city"] = ai_cfg["city"].strip()[:60]

    # Optional user memory/preferences file (~/.config/modex/ai-memory.md)
    if config_dir is not None:
        try:
            mem_path = config_dir / "ai-memory.md"
            if mem_path.exists():
                mem = mem_path.read_text(encoding="utf-8", errors="replace").strip()
                if mem:
                    ctx["user_memory"] = mem[:600]
        except OSError:
            pass

    return ctx


# ---------------------------------------------------------------- vision capture

def encode_jpeg(raw: bytes, max_width: int = 1280, quality: int = 78,
                max_height: int | None = None) -> tuple[bytes, tuple[int, int], tuple[int, int]]:
    """(JPEG bytes, original size, sent size): a picture scaled down to keep the token cost low."""
    from PIL import Image

    with Image.open(io.BytesIO(raw)) as im:
        orig_w, orig_h = im.size
        if orig_w * orig_h > 64_000_000:
            raise ValueError("picture too large")
        rgb = im.convert("RGB")
        scale = min(1.0, max_width / orig_w, (max_height / orig_h) if max_height else 1.0)
        if scale < 1.0:
            rgb = rgb.resize((max(1, round(orig_w * scale)), max(1, round(orig_h * scale))), Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        rgb.save(buf, format="JPEG", quality=quality, optimize=True)
        return buf.getvalue(), (orig_w, orig_h), rgb.size


def capture_screenshot(target: str = "screen", max_width: int = 1280, quality: int = 78) -> dict[str, Any]:
    """Capture focused screen or focused window using niri's native screenshot action.

    Returns dict with ok, image_b64, mime_type, orig_width, orig_height, scaled_width, scaled_height.
    """
    if target not in ("screen", "window"):
        return {"ok": False, "error": "target must be 'screen' or 'window'"}

    tmp_dir = tempfile.mkdtemp(prefix="modex-ai-shot-")
    out_path = Path(tmp_dir) / "capture.png"
    action = "screenshot-screen" if target == "screen" else "screenshot-window"
    cmd = ["niri", "msg", "action", action, "--write-to-disk", "true", "--path", str(out_path)]
    if target == "screen":
        cmd += ["--show-pointer", "true"]

    try:
        ok, msg = run_cmd(cmd, timeout=5.0)
        if not ok:
            return {"ok": False, "error": msg[:400]}

        # Niri writes asynchronously; poll briefly until file exists and is non-empty
        deadline = time.monotonic() + 2.5
        last_size = -1
        while time.monotonic() < deadline:
            if out_path.exists():
                sz = out_path.stat().st_size
                if sz > 0 and sz == last_size:
                    break
                last_size = sz
            time.sleep(0.05)

        if not out_path.exists() or out_path.stat().st_size == 0:
            return {"ok": False, "error": i18n.err("shot_missing")}

        try:
            data, (orig_w, orig_h), (scaled_w, scaled_h) = encode_jpeg(out_path.read_bytes(), max_width, quality)
        except ImportError:
            return {"ok": False, "error": i18n.err("pillow", Path(__file__).resolve().parent)}
        b64 = base64.b64encode(data).decode("ascii")

        geom = get_focused_output_geometry()
        return {
            "ok": True,
            "target": target,
            "image_b64": b64,
            "mime_type": "image/jpeg",
            "logical_width": geom["width"],
            "logical_height": geom["height"],
            "orig_width": orig_w,
            "orig_height": orig_h,
            "scaled_width": scaled_w,
            "scaled_height": scaled_h,
            "note": ("Screen coordinates = image pixels * logical_width / scaled_width." if target == "screen" else
                     "Pixels are relative to the window: capture the screen before clicking."),
        }
    except Exception as exc:
        return {"ok": False, "error": f"screenshot capture failed: {exc}"}
    finally:
        try:
            if out_path.exists():
                out_path.unlink()
            Path(tmp_dir).rmdir()
        except OSError:
            pass


# ---------------------------------------------------------------- synthetic mouse & keyboard

_ydotool_autostart_attempted = False


def _find_ydotool_socket() -> str | None:
    """Return the first readable & writable ydotoold socket path, or None."""
    uid = os.getuid()
    socks = (
        os.environ.get("YDOTOOL_SOCKET", ""),
        f"/run/user/{uid}/.ydotool_socket",
        "/tmp/.ydotool_socket",
    )
    for s in socks:
        if s and os.access(s, os.R_OK | os.W_OK) and not os.path.isdir(s):
            return s
    return None


def _ydotool_error_hint() -> str:
    """Return a clear permission or setup hint when no input backend is usable."""
    if shutil.which("ydotool"):
        return i18n.err("ydotool_socket" if os.access("/dev/uinput", os.W_OK) else "ydotool_perm")
    return i18n.err("no_input")


def _run_ydotool(cmd: list[str]) -> tuple[bool, str]:
    """Run a ydotool command; a daemon or permission failure comes back as the fix."""
    ok, out = _call_ydotool(cmd)
    if not ok and any(k in out.lower() for k in ("socket", "uinput", "ydotoold", "permission denied")):
        out = _ydotool_error_hint()
    return ok, out


def _call_ydotool(cmd: list[str]) -> tuple[bool, str]:
    """Forward YDOTOOL_SOCKET if a reachable socket was found."""
    sock = _find_ydotool_socket()
    if sock:
        env = os.environ.copy()
        env["YDOTOOL_SOCKET"] = sock
        try:
            return run_cmd(cmd, env=env)
        except TypeError as exc:
            if "unexpected keyword argument 'env'" not in str(exc):
                raise
    return run_cmd(cmd)


def detect_input_backend() -> str | None:
    """Return 'ydotool', 'dotool', or None depending on installed & usable backends."""
    global _ydotool_autostart_attempted
    if shutil.which("ydotool"):
        if _find_ydotool_socket():
            return "ydotool"
        if os.access("/dev/uinput", os.W_OK):
            if not _ydotool_autostart_attempted:
                _ydotool_autostart_attempted = True
                ok, _ = run_cmd(["systemctl", "--user", "start", "ydotool"], timeout=2.0)
                if ok:
                    time.sleep(0.25)
            if _find_ydotool_socket():
                return "ydotool"
    if shutil.which("dotool") and os.access("/dev/uinput", os.W_OK):
        return "dotool"
    return None


def detect_keyboard_backend() -> str | None:
    """Return 'wtype', 'ydotool', 'dotool', or None depending on usable keyboard backends."""
    if shutil.which("wtype"):
        return "wtype"
    return detect_input_backend()


def _clamp_coords(x: int, y: int) -> tuple[int, int, int, int]:
    geom = get_focused_output_geometry()
    w, h = max(1, geom["width"]), max(1, geom["height"])
    cx = max(0, min(w - 1, int(x)))
    cy = max(0, min(h - 1, int(y)))
    return cx, cy, w, h


def mouse_move(x: int, y: int) -> dict[str, Any]:
    backend = detect_input_backend()
    if not backend:
        return {"ok": False, "error": _ydotool_error_hint()}
    cx, cy, w, h = _clamp_coords(x, y)
    if backend == "ydotool":
        ok, out = _run_ydotool(["ydotool", "mousemove", "--absolute", "-x", str(cx), "-y", str(cy)])
    else:
        ok, out = run_cmd(["dotool"], stdin_text=f"mouseto {cx / w:.4f} {cy / h:.4f}\n")
    return {"ok": ok, "x": cx, "y": cy, "backend": backend, **({} if ok else {"error": out[:400]})}


def _blocked(pre_check: Callable[[], str | None] | None) -> dict[str, Any] | None:
    """Last-moment safety check, run right before any synthetic input is sent."""
    err = pre_check() if pre_check else None
    return {"ok": False, "error": err} if err else None


def mouse_click(x: int | None = None, y: int | None = None, button: str = "left", double: bool = False,
                pre_check: Callable[[], str | None] | None = None) -> dict[str, Any]:
    backend = detect_input_backend()
    if not backend:
        return {"ok": False, "error": _ydotool_error_hint()}
    if button not in ("left", "right", "middle"):
        return {"ok": False, "error": "button must be left, right, or middle"}

    if x is not None and y is not None:
        mv = mouse_move(x, y)
        if not mv.get("ok"):
            return mv

    blocked = _blocked(pre_check)  # after the move: the pointer may have changed the focused window
    if blocked:
        return blocked
    clicks = 2 if double else 1
    if backend == "ydotool":
        # ydotool click codes: 0xC0=left, 0xC1=right, 0xC2=middle
        code = {"left": "0xC0", "right": "0xC1", "middle": "0xC2"}[button]
        ok, out = _run_ydotool(["ydotool", "click", "--repeat", str(clicks), code])
    else:
        script = f"click {button}\n" * clicks
        ok, out = run_cmd(["dotool"], stdin_text=script)
    return {"ok": ok, "button": button, "double": double, "backend": backend, **({} if ok else {"error": out[:400]})}


def mouse_scroll(dy: int, x: int | None = None, y: int | None = None) -> dict[str, Any]:
    backend = detect_input_backend()
    if not backend:
        return {"ok": False, "error": _ydotool_error_hint()}
    if x is not None and y is not None:
        mv = mouse_move(x, y)
        if not mv.get("ok"):
            return mv
    if backend == "ydotool":
        ok, out = _run_ydotool(["ydotool", "mousemove", "-w", "--", "0", str(int(dy))])
    else:
        ok, out = run_cmd(["dotool"], stdin_text=f"wheel {int(dy)}\n")
    return {"ok": ok, "dy": int(dy), "backend": backend, **({} if ok else {"error": out[:400]})}


def mouse_drag(x1: int, y1: int, x2: int, y2: int, button: str = "left",
               pre_check: Callable[[], str | None] | None = None) -> dict[str, Any]:
    backend = detect_input_backend()
    if not backend:
        return {"ok": False, "error": _ydotool_error_hint()}
    if button not in ("left", "right", "middle"):  # it goes into a dotool script
        return {"ok": False, "error": "button must be left, right, or middle"}
    blocked = _blocked(pre_check)
    if blocked:
        return blocked
    cx1, cy1, w, h = _clamp_coords(x1, y1)
    cx2, cy2, _, _ = _clamp_coords(x2, y2)
    if backend == "ydotool":
        down = {"left": "0x40", "right": "0x41", "middle": "0x42"}[button]
        up = {"left": "0x80", "right": "0x81", "middle": "0x82"}[button]
        for cmd in (
            ["ydotool", "mousemove", "--absolute", "-x", str(cx1), "-y", str(cy1)],
            ["ydotool", "click", down],
            ["ydotool", "mousemove", "--absolute", "-x", str(cx2), "-y", str(cy2)],
            ["ydotool", "click", up],
        ):
            ok, out = _run_ydotool(cmd)
            if not ok:
                _run_ydotool(["ydotool", "click", up])  # never leave the button held down
                return {"ok": False, "error": out[:400]}
        return {"ok": True, "from": [cx1, cy1], "to": [cx2, cy2], "backend": backend}
    script = (
        f"mouseto {cx1 / w:.4f} {cy1 / h:.4f}\n"
        f"buttondown {button}\n"
        f"mouseto {cx2 / w:.4f} {cy2 / h:.4f}\n"
        f"buttonup {button}\n"
    )
    ok, out = run_cmd(["dotool"], stdin_text=script)
    return {"ok": ok, "from": [cx1, cy1], "to": [cx2, cy2], "backend": backend, **({} if ok else {"error": out[:400]})}


def type_text(
    text: str,
    pre_check: Callable[[], str | None] | None = None,
    *,
    paste: bool = False,
    press_enter: bool = False,
) -> dict[str, Any]:
    """Type or paste text into the focused non-terminal window, optionally pressing Enter."""
    has_kbd = bool(detect_keyboard_backend())
    if has_kbd:
        blocked = _blocked(pre_check)
        if blocked:
            return blocked

    # Paste mode (clipboard + Ctrl+V): best for Unicode, German umlauts, emojis and multi-line messages
    if paste and shutil.which("wl-copy") and has_kbd:
        ok_cp, out_cp = run_cmd(["wl-copy", "--"], stdin_text=text)
        if ok_cp:
            res = press_keys("ctrl+v", pre_check=pre_check)
            if res.get("ok") and press_enter:
                time.sleep(0.06)
                ent = press_keys("Return", pre_check=pre_check)
                if not ent.get("ok"):
                    return ent
            if res.get("ok"):
                return {"ok": True, "backend": f"wl-copy+{res.get('backend')}", "pasted": True, "enter": press_enter}
            return res
        # Fall through to direct typing if wl-copy failed
        _ = out_cp

    if shutil.which("wtype"):
        ok, out = run_cmd(["wtype", "--", text])
        if ok and press_enter:
            ok, out = run_cmd(["wtype", "-k", "Return"])
        return {"ok": ok, "backend": "wtype", "enter": press_enter, **({} if ok else {"error": out[:400]})}
    backend = detect_input_backend()
    if not backend:
        return {"ok": False, "error": _ydotool_error_hint()}
    if backend == "ydotool":
        ok, out = _run_ydotool(["ydotool", "type", "--", text])
    else:
        safe_line = " ".join(text.splitlines())  # a line break would start a new dotool command
        ok, out = run_cmd(["dotool"], stdin_text=f"type {safe_line}\n")
    if ok and press_enter:
        ent = press_keys("Return", pre_check=pre_check)
        if not ent.get("ok"):
            return ent
    return {"ok": ok, "backend": backend, "enter": press_enter, **({} if ok else {"error": out[:400]})}


def _wtype_press_keys(parts: list[str]) -> tuple[bool, str]:
    """Send a key combination via wtype (Wayland virtual-keyboard, no daemon required)."""
    mod_map = {"ctrl": "ctrl", "control": "ctrl", "shift": "shift", "alt": "alt", "super": "logo", "meta": "logo"}
    key_map = {
        "enter": "Return", "return": "Return", "esc": "Escape", "escape": "Escape",
        "tab": "Tab", "space": "space", "backspace": "BackSpace", "delete": "Delete",
        "up": "Up", "down": "Down", "left": "Left", "right": "Right",
        "home": "Home", "end": "End", "pageup": "Prior", "pagedown": "Next",
    }
    mods: list[str] = []
    keys: list[str] = []
    for p in parts:
        if p in mod_map:
            mods.append(mod_map[p])
        else:
            keys.append(key_map.get(p, p.upper() if re.fullmatch(r"f\d{1,2}", p) else p))
    if not keys and not mods:
        return False, "empty key combo"
    cmd = ["wtype"]
    for m in mods:
        cmd += ["-M", m]
    for k in keys:
        cmd += ["-k", k]
    for m in reversed(mods):
        cmd += ["-m", m]
    return run_cmd(cmd)


def press_keys(combo: str, pre_check: Callable[[], str | None] | None = None) -> dict[str, Any]:
    """Press a key combination like 'ctrl+c', 'alt+tab', 'Return', 'super+1'."""
    parts = [p.strip().lower() for p in re.split(r"[+\s]+", combo) if p.strip()]
    if not parts:
        return {"ok": False, "error": "empty key combo"}
    has_wtype = bool(shutil.which("wtype"))
    backend = detect_input_backend()
    if not has_wtype and not backend:
        return {"ok": False, "error": _ydotool_error_hint()}
    blocked = _blocked(pre_check)
    if blocked:
        return blocked
    if has_wtype and not backend:
        ok, out = _wtype_press_keys(parts)
        return {"ok": ok, "combo": combo, "backend": "wtype", **({} if ok else {"error": out[:400]})}
    if backend == "dotool":
        ok, out = run_cmd(["dotool"], stdin_text=f"key {'+'.join(parts)}\n")
        return {"ok": ok, "combo": combo, "backend": backend, **({} if ok else {"error": out[:400]})}
    # ydotool uses linux input keycodes for common keys
    keycodes = {
        "ctrl": "29", "control": "29", "shift": "42", "alt": "56", "super": "125", "meta": "125",
        "enter": "28", "return": "28", "esc": "1", "escape": "1", "tab": "15", "space": "57",
        "backspace": "14", "delete": "111", "up": "103", "down": "108", "left": "105", "right": "106",
        "home": "102", "end": "107", "pageup": "104", "pagedown": "109",
        "a": "30", "b": "48", "c": "46", "d": "32", "e": "18", "f": "33", "g": "34", "h": "35",
        "i": "23", "j": "36", "k": "37", "l": "38", "m": "50", "n": "49", "o": "24", "p": "25",
        "q": "16", "r": "19", "s": "31", "t": "20", "u": "22", "v": "47", "w": "17", "x": "45",
        "y": "21", "z": "44",
        "1": "2", "2": "3", "3": "4", "4": "5", "5": "6", "6": "7", "7": "8", "8": "9", "9": "10", "0": "11",
    }
    codes = []
    for p in parts:
        c = keycodes.get(p)
        if not c and has_wtype:  # keys without a keycode here (F keys, punctuation)
            ok, out = _wtype_press_keys(parts)
            return {"ok": ok, "combo": combo, "backend": "wtype", **({} if ok else {"error": out[:400]})}
        if not c:
            return {"ok": False, "error": f"unsupported key '{p}' for ydotool"}
        codes.append(c)
    args = [f"{c}:1" for c in codes] + [f"{c}:0" for c in reversed(codes)]
    ok, out = _run_ydotool(["ydotool", "key", *args])
    return {"ok": ok, "combo": combo, "backend": backend, **({} if ok else {"error": out[:400]})}
