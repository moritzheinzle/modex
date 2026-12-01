"""Every test module imports this first: a scratch HOME and state, so no test can touch the user's files or session."""
import atexit
import os
import pwd
import shutil
import tempfile
from pathlib import Path

REAL_HOME = Path(pwd.getpwuid(os.getuid()).pw_dir).resolve()
ROOT = Path(tempfile.mkdtemp(prefix="modex-test-")).resolve()
atexit.register(shutil.rmtree, ROOT, ignore_errors=True)

for name in ("home", "state", "config"):
    (ROOT / name).mkdir()
os.environ.update(HOME=str(ROOT / "home"), MODEX_STATE_DIR=str(ROOT / "state"), MODEX_CONFIG_DIR=str(ROOT / "config"),
                  MODEX_NO_GSETTINGS="1", GEMINI_API_KEY="",
                  MODEX_AI_LOCAL="0", MODEX_NO_SYSTEMD="1")
for name in ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_STATE_HOME", "XDG_CACHE_HOME", "NIRI_SOCKET", "WAYLAND_DISPLAY",
             "YDOTOOL_SOCKET", "DBUS_SESSION_BUS_ADDRESS", "MODEX_VAULT"):
    os.environ.pop(name, None)
