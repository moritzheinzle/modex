#!/usr/bin/env python3
"""Credential & OAuth setup wizard (`modex-ctl connect <spotify|google|github|email>`).

Stores secrets only in 0600 files under `$MODEX_CONFIG_DIR` (`ai.env` and `oauth-<service>.json`).
Never prints secret tokens or passwords to stdout.
"""

from __future__ import annotations

import getpass
import json
import os
import subprocess
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any, Callable

AI_DIR = Path(__file__).resolve().parent
if str(AI_DIR) not in sys.path:
    sys.path.insert(0, str(AI_DIR))

from feeds.credentials import (  # noqa: E402
    generate_pkce,
    load_env_file,
    save_oauth_token,
    set_env_values,
    wait_for_oauth_callback,
)
from feeds.spotify import SPOTIFY_SCOPES, SPOTIFY_TOKEN_URL  # noqa: E402

GOOGLE_AUTH_URL = "https://accounts.google.com/o/oauth2/v2/auth"
GOOGLE_TOKEN_URL = "https://oauth2.googleapis.com/token"
GOOGLE_CALENDAR_SCOPE = "https://www.googleapis.com/auth/calendar.readonly"


def _config_dir() -> Path:
    env = os.environ.get("MODEX_CONFIG_DIR", "").strip()
    return Path(env) if env else Path.home() / ".config" / "modex"


def _open_browser(url: str) -> None:
    try:
        subprocess.Popen(["xdg-open", url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass


def connect_github(
    config_dir: Path,
    *,
    prompt_fn: Callable[[str], str] = getpass.getpass,
) -> int:
    token = prompt_fn("GitHub Personal Access Token (notifications + repo read): ").strip()
    if not token:
        print("Cancelled: empty token.", file=sys.stderr)
        return 1
    set_env_values(config_dir, {"GITHUB_TOKEN": token})
    print(f"GitHub connected (saved 0600 to {config_dir / 'ai.env'}).")
    return 0


def connect_email(
    config_dir: Path,
    *,
    input_fn: Callable[[str], str] = input,
    secret_fn: Callable[[str], str] = getpass.getpass,
) -> int:
    host = input_fn("IMAP host (e.g. imap.gmail.com): ").strip()
    port = input_fn("IMAP port [993]: ").strip() or "993"
    user = input_fn("Email address / username: ").strip()
    password = secret_fn("IMAP app password: ").strip()
    if not host or not user or not password:
        print("Cancelled: host, user, and password are required.", file=sys.stderr)
        return 1
    set_env_values(config_dir, {
        "EMAIL_IMAP_HOST": host,
        "EMAIL_IMAP_PORT": port,
        "EMAIL_USER": user,
        "EMAIL_PASS": password,
    })
    print(f"Email IMAP connected (saved 0600 to {config_dir / 'ai.env'}).")
    return 0


def connect_spotify(
    config_dir: Path,
    *,
    input_fn: Callable[[str], str] = input,
    open_url: Callable[[str], None] = _open_browser,
    token_exchange: Callable[[dict[str, str]], dict[str, Any]] | None = None,
    port: int = 8898,
    timeout: float = 180.0,
) -> int:
    env = load_env_file(config_dir)
    client_id = env.get("SPOTIFY_CLIENT_ID") or input_fn("Spotify App Client ID: ").strip()
    if not client_id:
        print("Cancelled: Spotify Client ID is required.", file=sys.stderr)
        return 1
    set_env_values(config_dir, {"SPOTIFY_CLIENT_ID": client_id})
    verifier, challenge = generate_pkce()
    state = os.urandom(12).hex()
    redirect_uri, _p, done, cb = wait_for_oauth_callback(port=port, expected_state=state, timeout=timeout)
    auth_url = "https://accounts.spotify.com/authorize?" + urllib.parse.urlencode({
        "client_id": client_id,
        "response_type": "code",
        "redirect_uri": redirect_uri,
        "code_challenge_method": "S256",
        "code_challenge": challenge,
        "scope": SPOTIFY_SCOPES,
        "state": state,
    })
    print(f"Open this URL to authorize Spotify (callback {redirect_uri}):\n{auth_url}")
    open_url(auth_url)
    if not done.wait(timeout) or "code" not in cb:
        print(f"Spotify authorization failed: {cb.get('error', 'timeout')}", file=sys.stderr)
        return 1
    form = {
        "grant_type": "authorization_code",
        "code": cb["code"],
        "redirect_uri": redirect_uri,
        "client_id": client_id,
        "code_verifier": verifier,
    }
    if token_exchange is not None:
        tok_data = token_exchange(form)
    else:
        req = urllib.request.Request(
            SPOTIFY_TOKEN_URL,
            data=urllib.parse.urlencode(form).encode("utf-8"),
            method="POST",
            headers={"Content-Type": "application/x-www-form-urlencoded"},
        )
        with urllib.request.urlopen(req, timeout=15.0) as resp:
            tok_data = json.loads(resp.read(256 * 1024).decode("utf-8"))
    if not tok_data.get("access_token"):
        print("Spotify token exchange returned no access_token.", file=sys.stderr)
        return 1
    save_oauth_token(config_dir, "spotify", {
        "access_token": tok_data["access_token"],
        "refresh_token": tok_data.get("refresh_token", ""),
        "expires_at": time.time() + int(tok_data.get("expires_in", 3600)) - 60,
        "client_id": client_id,
    })
    print(f"Spotify connected (saved 0600 to {config_dir / 'oauth-spotify.json'}).")
    return 0


def connect_google(
    config_dir: Path,
    *,
    input_fn: Callable[[str], str] = input,
    secret_fn: Callable[[str], str] = getpass.getpass,
    open_url: Callable[[str], None] = _open_browser,
    token_exchange: Callable[[dict[str, str]], dict[str, Any]] | None = None,
    port: int = 8899,
    timeout: float = 180.0,
) -> int:
    env = load_env_file(config_dir)
    client_id = env.get("GOOGLE_CLIENT_ID") or input_fn("Google OAuth Client ID: ").strip()
    client_secret = env.get("GOOGLE_CLIENT_SECRET") or secret_fn("Google OAuth Client Secret: ").strip()
    if not client_id or not client_secret:
        print("Cancelled: Google Client ID and Client Secret are required.", file=sys.stderr)
        return 1
    set_env_values(config_dir, {"GOOGLE_CLIENT_ID": client_id, "GOOGLE_CLIENT_SECRET": client_secret})
    verifier, challenge = generate_pkce()
    state = os.urandom(12).hex()
    redirect_uri, _p, done, cb = wait_for_oauth_callback(port=port, expected_state=state, timeout=timeout)
    auth_url = GOOGLE_AUTH_URL + "?" + urllib.parse.urlencode({
        "client_id": client_id,
        "response_type": "code",
        "redirect_uri": redirect_uri,
        "code_challenge_method": "S256",
        "code_challenge": challenge,
        "scope": GOOGLE_CALENDAR_SCOPE,
        "access_type": "offline",
        "prompt": "consent",
        "state": state,
    })
    print(f"Open this URL to authorize Google Calendar (callback {redirect_uri}):\n{auth_url}")
    open_url(auth_url)
    if not done.wait(timeout) or "code" not in cb:
        print(f"Google authorization failed: {cb.get('error', 'timeout')}", file=sys.stderr)
        return 1
    form = {
        "grant_type": "authorization_code",
        "code": cb["code"],
        "redirect_uri": redirect_uri,
        "client_id": client_id,
        "client_secret": client_secret,
        "code_verifier": verifier,
    }
    if token_exchange is not None:
        tok_data = token_exchange(form)
    else:
        req = urllib.request.Request(
            GOOGLE_TOKEN_URL,
            data=urllib.parse.urlencode(form).encode("utf-8"),
            method="POST",
            headers={"Content-Type": "application/x-www-form-urlencoded"},
        )
        with urllib.request.urlopen(req, timeout=15.0) as resp:
            tok_data = json.loads(resp.read(256 * 1024).decode("utf-8"))
    if not tok_data.get("access_token"):
        print("Google token exchange returned no access_token.", file=sys.stderr)
        return 1
    save_oauth_token(config_dir, "google", {
        "access_token": tok_data["access_token"],
        "refresh_token": tok_data.get("refresh_token", ""),
        "expires_at": time.time() + int(tok_data.get("expires_in", 3600)) - 60,
        "client_id": client_id,
    })
    print(f"Google Calendar connected (saved 0600 to {config_dir / 'oauth-google.json'}).")
    return 0


def main(argv: list[str] | None = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    if len(args) != 1 or args[0] not in ("spotify", "google", "github", "email"):
        print("Usage: modex-ctl connect <spotify|google|github|email>", file=sys.stderr)
        return 2
    cfg_dir = _config_dir()
    svc = args[0]
    if svc == "github":
        return connect_github(cfg_dir)
    if svc == "email":
        return connect_email(cfg_dir)
    if svc == "spotify":
        return connect_spotify(cfg_dir)
    return connect_google(cfg_dir)


if __name__ == "__main__":
    raise SystemExit(main())
