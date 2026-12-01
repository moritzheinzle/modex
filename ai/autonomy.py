"""Everyday changes that run without asking ("almost never ask"): a fixed allowlist, checked argument by argument.

plan() turns a command line into the exact argv lists to execute, rebuilt from validated parts, or None: then the
user is asked as before. Nothing here uses a shell. Deleting, root, packages, secrets, shell syntax, interpreters
and anything unknown are simply not on the list."""

from __future__ import annotations

import os
import re
from dataclasses import dataclass
from pathlib import Path

import proc
import tools_extra
import widgets_tools
from widgets_tools import _SENSITIVE_RE

SCRIPT_DIR = Path(__file__).resolve().parent
MAX_PATHS = 20
MAX_TREE = 5000
TIMEOUT = 20.0


@dataclass(frozen=True)
class Step:
    argv: list[str]
    spawn: bool = False   # keeps running on its own (xdg-open)


def _home() -> Path:
    return Path(os.path.realpath(tools_extra.home()))


# ---------------------------------------------------------------- paths

def _path(arg: str, *, write: bool = False) -> Path | None:
    """A normal path strictly inside $HOME: no "..", no symlink on the way, nothing hidden or secret-looking.
    write=True also keeps out of the desktop's own code and of folders programs are run from."""
    home = _home()
    if not arg or arg.startswith("-") or len(arg) > 1000 or ".." in arg.split("/"):
        return None
    if arg == "~" or arg.startswith("~/"):
        arg = str(home) + arg[1:]
    elif arg.startswith("~"):
        return None
    raw = Path(os.path.normpath(arg if os.path.isabs(arg) else os.path.join(home, arg)))
    env_home = Path(os.path.normpath(tools_extra.home()))
    if raw == env_home or env_home in raw.parents:
        raw = home / raw.relative_to(env_home)
    if os.path.realpath(raw) != str(raw) or home not in raw.parents:
        return None
    if any(p.startswith(".") for p in raw.relative_to(home).parts) or _SENSITIVE_RE.search(str(raw)):
        return None
    if write:
        for guard in (SCRIPT_DIR.parent, home / "modex"):  # the shell reloads these live
            if raw == guard or guard in raw.parents or raw in guard.parents:
                return None
        for d in os.environ.get("PATH", "").split(os.pathsep):
            real = Path(os.path.realpath(d)) if d else None
            if real and home in real.parents and (raw == real or real in raw.parents):
                return None
    return raw


def _plain_tree(root: Path) -> bool:
    """A folder that may be copied whole: no links, hidden or secret entries inside."""
    n = 0
    for dirpath, dirs, files in os.walk(root, followlinks=False):
        for name in dirs + files:
            n += 1
            full = os.path.join(dirpath, name)
            if n > MAX_TREE or name.startswith(".") or os.path.islink(full) or _SENSITIVE_RE.search(full):
                return False
    return True


def _split(args: list[str], allowed: set[str]) -> tuple[set[str], list[str]] | None:
    """(flags, plain arguments); None on any flag outside `allowed`. "--" ends the flags."""
    flags: set[str] = set()
    plain: list[str] = []
    done = False
    for a in args:
        if not done and a == "--":
            done = True
        elif not done and a.startswith("-"):
            if a not in allowed:
                return None
            flags.add(a)
        else:
            plain.append(a)
    return flags, plain


def _create(exe: str, args: list[str]) -> list[Step] | None:
    got = _split(args, {"-p", "-v", "--parents"} if exe == "mkdir" else set())
    if got is None or not 1 <= len(got[1]) <= MAX_PATHS:
        return None
    parents = bool(got[0] & {"-p", "--parents"})
    paths = []
    for a in got[1]:
        p = _path(a, write=True)
        if p is None or (os.path.lexists(p) and not (parents and p.is_dir())) or (not parents and not p.parent.is_dir()):
            return None
        paths.append(str(p))
    return [Step([exe, *(["-p"] if parents else []), "--", *paths])]


def _copy_move(exe: str, args: list[str]) -> list[Step] | None:
    flags = {"-n", "-v", "--no-clobber"} | ({"-r", "-R", "--recursive"} if exe == "cp" else set())
    got = _split(args, flags)
    if got is None or not 2 <= len(got[1]) <= MAX_PATHS:
        return None
    recursive = bool(got[0] & {"-r", "-R", "--recursive"})
    *sources, last = got[1]
    dest = _path(last, write=True)
    if dest is None:
        return None
    into = dest.is_dir()
    if not into and (len(sources) > 1 or last.endswith("/")):
        return None
    steps, targets = [], set()
    for a in sources:
        src = _path(a, write=exe == "mv")
        if src is None or not os.path.exists(src):
            return None
        if src.is_dir():
            if exe == "cp" and not (recursive and _plain_tree(src)):
                return None
            if exe == "mv" and src.parent == _home():  # Documents, Downloads, ...: other programs expect them
                return None
        elif not src.is_file():
            return None
        target = _path(str(dest / src.name), write=True) if into else dest
        if (target is None or os.path.lexists(target) or not target.parent.is_dir() or target in targets
                or target == src or src in target.parents):
            return None  # never overwrite
        targets.add(target)
        argv = [exe, "--no-clobber", "--no-target-directory"] + (["--recursive"] if exe == "cp" and src.is_dir() else [])
        steps.append(Step([*argv, "--", str(src), str(target)]))
    return steps


# ---------------------------------------------------------------- opening, windows, media, devices, services

def _open(args: list[str]) -> list[Step] | None:
    if len(args) != 1 or args[0].startswith("-"):
        return None
    if re.match(r"https?://", args[0], re.I):
        url, err = tools_extra.check_url(args[0])
        return [Step(["xdg-open", url], spawn=True)] if url and not err else None
    p = _path(args[0])
    if p is None:
        return None
    if p.is_dir():
        return [Step(["xdg-open", str(p)], spawn=True)]
    real, err = tools_extra.check_openable(str(p), _home())
    return [Step(["xdg-open", real], spawn=True)] if real and not err else None


# action: (needs a workspace number, optional or required window-id flag)
_NIRI: dict[str, tuple[bool, str | None]] = {
    **{a: (False, None) for a in (
        "focus-column-left", "focus-column-right", "focus-column-first", "focus-column-last", "focus-window-up", "focus-window-down",
        "focus-workspace-up", "focus-workspace-down", "focus-monitor-left", "focus-monitor-right", "move-column-left",
        "move-column-right", "move-window-up", "move-window-down", "maximize-column", "center-column", "switch-preset-column-width",
        "toggle-overview", "open-overview", "close-overview", "screenshot")},
    "focus-workspace": (True, None), "move-column-to-workspace": (True, None), "focus-window": (False, "--id!"),
    "fullscreen-window": (False, "--id"), "maximize-window-to-edges": (False, "--id"), "toggle-window-floating": (False, "--id"),
    "move-window-to-workspace": (True, "--window-id"),
}


def _niri(args: list[str]) -> list[Step] | None:
    if args[:2] != ["msg", "action"] or len(args) < 3 or args[2] not in _NIRI:
        return None
    number, flag = _NIRI[args[2]]
    rest = args[3:]
    out = ["niri", "msg", "action", args[2]]
    if flag:
        name, required = flag.rstrip("!"), flag.endswith("!")
        if name in rest:
            i = rest.index(name)
            if i + 1 >= len(rest) or not re.fullmatch(r"\d{1,12}", rest[i + 1]):
                return None
            out += [name, rest[i + 1]]
            rest = rest[:i] + rest[i + 2:]
        elif required:
            return None
    if number:
        if len(rest) != 1 or not re.fullmatch(r"[1-9]|[12]\d|3[0-2]", rest[0]):
            return None
        out += rest
    elif rest:
        return None
    return [Step(out)]


def _wpctl(args: list[str]) -> list[Step] | None:
    if args[:1] == ["set-volume"]:
        rest = args[1:]
        if rest[:1] == ["-l"]:
            rest = rest[2:]
        if len(rest) != 2:
            return None
        target, value = rest
        m = re.fullmatch(r"(?:(\d{1,3})%|([01](?:\.\d{1,3})?))([+-])?", value)
        if not m or (m[1] and int(m[1]) > 100) or (m[2] and float(m[2]) > 1.0):
            return None
        args = ["set-volume", "-l", "1.0", target, value]  # never above 100 %
    elif len(args) == 3 and args[0] == "set-mute" and args[2] in ("0", "1", "toggle"):
        target = args[1]
    else:
        return None
    return [Step(["wpctl", *args])] if target in ("@DEFAULT_AUDIO_SINK@", "@DEFAULT_AUDIO_SOURCE@") else None


def _simple(exe: str, args: list[str]) -> list[Step] | None:
    line = " ".join(args)
    rules = {
        "playerctl": r"play|pause|play-pause|next|previous|stop",
        "brightnessctl": r"set (?:(?:[1-9]\d?|100)%|(?:[1-9]\d?|100)%[+-])",
        "nmcli": r"radio (?:wifi|wwan|all) (?:on|off)|(?:device|dev) (?:connect|disconnect) [A-Za-z0-9_.]{1,20}",
        "bluetoothctl": r"power (?:on|off)|(?:connect|disconnect) (?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}",
    }
    if exe == "nmcli" and len(args) == 3 and args[0] in ("connection", "con") and args[1] in ("up", "down"):
        ok = not args[2].startswith("-") and len(args[2]) <= 100
    else:
        ok = bool(re.fullmatch(rules[exe], line)) and all(" " not in a for a in args)
    return [Step([exe, *args])] if ok else None


_UNIT_BLOCKED = ("systemd-", "dbus", "niri", "graphical-session", "wayland", "-")


def _systemctl(args: list[str]) -> list[Step] | None:
    got = [a for a in args if a not in ("--user", "--no-pager")]
    if "--user" not in args or len(got) < 2 or got[0] not in ("start", "stop", "restart") or len(got) > 6:
        return None
    for unit in got[1:]:
        if (not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9@_.:-]{0,120}", unit) or unit.lower().startswith(_UNIT_BLOCKED)
                or re.search(r"\.(?:target|mount|automount|swap|path|slice|scope|device)$", unit, re.I)):
            return None
    return [Step(["systemctl", "--user", got[0], "--", *got[1:]])]


# ---------------------------------------------------------------- git add and commit

# no hooks, no monitor program, no signing program, no automatic maintenance, no look into submodules
GIT_SAFE = ["git", "-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false", "-c", "commit.gpgSign=false",
            "-c", "gc.auto=0", "-c", "maintenance.auto=false", "-c", "diff.ignoreSubmodules=all", "--no-pager"]
_GIT_CONFIG = {
    "core": {"repositoryformatversion", "filemode", "bare", "logallrefupdates", "ignorecase", "precomposeunicode", "autocrlf", "symlinks"},
    "remote": {"url", "fetch", "pushurl"}, "branch": {"remote", "merge", "rebase"}, "user": {"name", "email"},
}


def _repo_config_plain(repo: Path) -> bool:
    """The repository's own config defines nothing that could make git run a program (filters, includes, ...)."""
    git = repo / ".git"
    if git.is_symlink() or not git.is_dir() or (repo / ".gitmodules").exists():
        return False
    if any(os.path.lexists(git / n) for n in ("commondir", "config.worktree", "modules")) or (git / "config").is_symlink():
        return False
    try:
        lines = (git / "config").read_text(encoding="utf-8").split("\n")
    except (OSError, UnicodeError):
        return False
    section = ""
    for line in lines:
        line = line.strip()
        if not line or line[0] in "#;":
            continue
        if line.endswith("\\"):
            return False
        head = re.fullmatch(r'\[([A-Za-z]+)(?: "[^"\\\]]*")?\]', line)
        if head:
            section = head[1].lower()
            if section not in _GIT_CONFIG:
                return False
            continue
        key = re.match(r"([A-Za-z][A-Za-z0-9-]*)\s*(?:=|$)", line)
        if not key or key[1].lower() not in _GIT_CONFIG.get(section, set()):
            return False
    return True


def _env() -> dict[str, str]:
    env = {k: v for k, v in os.environ.items()
           if not widgets_tools._SECRET_ENV_RE.search(k) and not k.startswith(("GIT_", "LD_"))}
    env.update(PATH="/usr/bin:/bin", GIT_TERMINAL_PROMPT="0", PAGER="cat", SYSTEMD_PAGER="cat", GIT_EDITOR="false")
    return env


def _git_names(repo: Path, *args: str) -> list[str] | None:
    try:
        code, out, _ = proc.run([*GIT_SAFE, "-C", str(repo), *args], timeout=8.0, env=_env())
    except Exception:
        return None
    return [n for n in out.decode("utf-8", "replace").split("\0") if n] if code == 0 and len(out) < 500_000 else None


def _git(args: list[str]) -> list[Step] | None:
    if len(args) < 3 or args[0] != "-C" or args[2] not in ("add", "commit"):
        return None
    repo = _path(args[1]) if args[1] != str(_home()) else None
    if repo is None or not repo.is_dir() or not _repo_config_plain(repo):
        return None
    sub, rest = args[2], args[3:]
    names: list[str] = []
    if sub == "add":
        got = _split(rest, {"-A", "--all", "-u", "--update", "-v"})
        if got is None or not (got[0] - {"-v"} or got[1]):
            return None
        for a in got[1]:
            if a.startswith(":") or re.search(r"[*?\[]", a) or ".." in a.split("/"):
                return None
            p = Path(os.path.normpath(a if os.path.isabs(a) else repo / a))
            if os.path.realpath(p) != str(p) or (p != repo and repo not in p.parents) or ".git" in p.parts:
                return None
        found = _git_names(repo, "ls-files", "-z", "--modified", "--others", "--exclude-standard", "--", *got[1])
        if found is None:
            return None
        names, tail = found, [*sorted(got[0]), "--", *got[1]]
    else:
        messages: list[str] = []
        everything = False
        it = iter(rest)
        for a in it:
            if a in ("-m", "--message", "-am"):
                value = next(it, None)
                if value is None:
                    return None
                messages.append(value)
                everything = everything or a == "-am"
            elif a.startswith("--message="):
                messages.append(a.split("=", 1)[1])
            elif a in ("-a", "--all"):
                everything = True
            elif a not in ("-q", "--quiet"):
                return None
        if not messages or not all(m.strip() and len(m) <= 2000 for m in messages):
            return None
        staged = _git_names(repo, "diff", "--cached", "--name-only", "-z", "--no-ext-diff", "--no-textconv")
        changed = _git_names(repo, "ls-files", "-z", "--modified") if everything else []
        if staged is None or changed is None:
            return None
        names = staged + changed
        tail = ["--no-verify", "--no-gpg-sign", *(["--all"] if everything else []), *(x for m in messages for x in ("-m", m))]
    if len(names) > MAX_TREE or any(_SENSITIVE_RE.search("/" + n) for n in names):
        return None  # committing something that looks secret is the user's call
    return [Step([*GIT_SAFE, "-C", str(repo), sub, *tail])]


# ---------------------------------------------------------------- the plan

def plan(cmd: str) -> list[Step] | None:
    """The steps of an everyday change that may run at once, or None (ask the user)."""
    parts = widgets_tools._split_list(cmd.strip())
    if parts is None or len(parts) != 1:
        return None
    segments = widgets_tools._parse_pipeline(parts[0][1])
    bare = re.sub(r"'[^']*'|\"[^\"]*\"", "q", parts[0][1])
    bare = re.sub(r"(?<!\S)https?://\S+", "q", bare)  # "?" and "#" inside an unquoted address are just the address
    if segments is None or len(segments) != 1 or re.search(r"[*?\[#]", bare):
        return None
    exe, *args = segments[0]
    if exe in ("mkdir", "touch"):
        return _create(exe, args)
    if exe in ("cp", "mv"):
        return _copy_move(exe, args)
    if exe == "xdg-open":
        return _open(args)
    if exe == "niri":
        return _niri(args)
    if exe == "wpctl":
        return _wpctl(args)
    if exe in ("playerctl", "brightnessctl", "nmcli", "bluetoothctl"):
        return _simple(exe, args)
    if exe == "systemctl":
        return _systemctl(args)
    if exe == "git":
        return _git(args)
    return None


def run(steps: list[Step], spawn) -> dict:
    """Execute planned steps in order, stopping at the first failure."""
    out, err, code = "", "", 0
    for step in steps:
        if step.spawn:
            ok, message = spawn(step.argv)
            code, err = (0, err) if ok else (1, message)
        else:
            try:
                code, o, e = proc.run(step.argv, timeout=TIMEOUT, env=_env())
                out += o.decode("utf-8", "replace")[:4000]
                err += e.decode("utf-8", "replace")[:2000]
            except Exception as exc:
                code, err = 1, f"{type(exc).__name__}"
        if code != 0:
            break
    return {"ok": code == 0, "exit_code": code, "stdout": out.strip()[:3000], "stderr": err.strip()[:1000]}
