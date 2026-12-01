"""HTTP with size caps and redirect checks: only http(s), never to loopback, private or link-local hosts."""

from __future__ import annotations

import ipaddress
import json
import socket
import time
from typing import Any
from urllib.parse import urlsplit

MAX_BYTES = 512 * 1024
UA = "ModexAI/1.0"


def is_public_host(host: str) -> bool:
    """True only for names/addresses that resolve exclusively to globally routable addresses."""
    host = (host or "").strip("[]").rstrip(".").lower()
    if not host or host == "localhost" or host.endswith((".localhost", ".local", ".internal", ".lan", ".home.arpa")):
        return False
    try:
        return ipaddress.ip_address(host).is_global
    except ValueError:
        pass
    try:
        infos = socket.getaddrinfo(host, None, proto=socket.IPPROTO_TCP)
    except OSError:
        return False
    addrs = {i[4][0].split("%")[0] for i in infos}
    try:
        return bool(addrs) and all(ipaddress.ip_address(a).is_global for a in addrs)
    except ValueError:
        return False


def is_public_url(url: str) -> bool:
    try:
        u = urlsplit(url)
        return u.scheme in ("http", "https") and bool(u.hostname) and is_public_host(u.hostname)
    except ValueError:
        return False


def is_public_https(url: str) -> bool:
    """https on the standard port, no user name, a host with only public addresses."""
    try:
        u = urlsplit(url)
        return (not any(c <= " " or c == "\x7f" for c in url) and u.scheme == "https" and u.port in (None, 443)
                and u.username is None and u.password is None and "\\" not in url and is_public_host(u.hostname or ""))
    except ValueError:
        return False


def _check_peer(address: str) -> None:
    if not ipaddress.ip_address(address.split("%")[0]).is_global:
        raise OSError("the connection reached a non-public address")


def fetch_page(url: str, timeout: float = 8.0, max_bytes: int = MAX_BYTES) -> tuple[str, str, bytes]:
    """(final url, content type, body) of a public https page: redirects stay public https, the address really
    connected to is checked (no DNS rebinding), no proxy, size and total time are capped."""
    import http.client
    import urllib.request

    class Checked(http.client.HTTPSConnection):
        def connect(self) -> None:
            super().connect()
            try:
                _check_peer(self.sock.getpeername()[0])
            except BaseException:
                self.close()
                raise

    class Https(urllib.request.HTTPSHandler):
        def https_open(self, req):  # type: ignore[override]
            return self.do_open(Checked, req)

    if not is_public_https(url):
        raise ValueError("only public https URLs are allowed")
    deadline = time.monotonic() + timeout * 2
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "text/html,text/plain;q=0.9"})
    opener = _opener(is_public_https, urllib.request.ProxyHandler({}), Https())
    with opener.open(req, timeout=timeout) as resp:
        body = b""
        while len(body) < max_bytes and time.monotonic() < deadline:
            chunk = resp.read1(min(65536, max_bytes - len(body)))
            if not chunk:
                break
            body += chunk
        return resp.geturl(), resp.headers.get_content_type(), body


def _opener(allowed: Any = None, *handlers: Any) -> Any:
    import urllib.error
    import urllib.request

    class Guard(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):  # type: ignore[override]
            if not (allowed or is_public_url)(newurl):
                raise urllib.error.URLError(f"redirect to a non-public or non-http(s) address refused")
            return super().redirect_request(req, fp, code, msg, headers, newurl)

    return urllib.request.build_opener(Guard(), *handlers)


def fetch(url: str, timeout: float = 6.0, max_bytes: int = MAX_BYTES, headers: dict[str, str] | None = None) -> bytes:
    import urllib.request
    if urlsplit(url).scheme not in ("http", "https"):
        raise ValueError("only http(s) URLs are allowed")
    req = urllib.request.Request(url, headers={"User-Agent": UA, **(headers or {})})
    with _opener().open(req, timeout=timeout) as resp:
        return resp.read(max_bytes + 1)[:max_bytes]


def fetch_json(url: str, timeout: float = 6.0) -> Any:
    return json.loads(fetch(url, timeout=timeout).decode("utf-8", errors="replace"))


def is_offline_error(exc: BaseException) -> bool:
    import urllib.error
    return isinstance(exc, (urllib.error.URLError, socket.timeout, TimeoutError, ConnectionError, OSError))
