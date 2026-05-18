#!/usr/bin/env python3
"""
StreamServer Stream Auth Server — Hardened
- HMAC-SHA256 token validation (time-limited)
- Per-IP rate limiting (in-memory sliding window)
- Strict input validation
- Audit logging to stdout (captured by Docker)
- No stack traces in error responses
"""

import hmac
import hashlib
import os
import time
import re
from http.server import HTTPServer, BaseHTTPRequestHandler
from collections import defaultdict
from urllib.parse import parse_qs

# Configuration ----------------------------------------------------------------

SECRET_FILE = os.environ.get("HMAC_SECRET_FILE", "/run/secrets/hmac_secret")
PORT = int(os.environ.get("PORT", "5001"))
RATE_LIMIT_WINDOW = int(os.environ.get("RATE_LIMIT_WINDOW", "60"))  # seconds
RATE_LIMIT_MAX = int(os.environ.get("RATE_LIMIT_MAX", "5"))  # requests per window
TOKEN_TTL_SECONDS = 3600  # 1 hour validity for publish tokens

# Load secret ------------------------------------------------------------------

def load_secret():
    if os.path.exists(SECRET_FILE):
        with open(SECRET_FILE, "r") as f:
            return f.read().strip().encode("utf-8")
    fallback = os.environ.get("HMAC_SECRET", "").encode("utf-8")
    if not fallback:
        raise RuntimeError("No HMAC_SECRET_FILE or HMAC_SECRET configured")
    return fallback

SECRET = load_secret()

# Rate limiting ----------------------------------------------------------------

_rate_limit_store = defaultdict(list)  # ip -> [timestamps]

def check_rate_limit(ip):
    now = time.time()
    window_start = now - RATE_LIMIT_WINDOW
    timestamps = _rate_limit_store[ip]
    # Purge old entries
    timestamps[:] = [t for t in timestamps if t > window_start]
    if len(timestamps) >= RATE_LIMIT_MAX:
        return False
    timestamps.append(now)
    return True

# Validation -------------------------------------------------------------------

STREAM_NAME_RE = re.compile(r"^[a-zA-Z0-9_-]{1,64}$")

def validate_stream_name(name):
    return bool(STREAM_NAME_RE.match(name))

def validate_token(name, token):
    """
    Token format: BASE64(HMAC-SHA256(name + ':' + timestamp))
    The token must be generated with the shared secret.
    For simplicity, we also accept raw stream names as legacy tokens
    (controlled by ALLOW_LEGACY_KEYS env var).
    """
    if not token:
        return False

    # Legacy mode: plain key match (disabled by default for security)
    allow_legacy = os.environ.get("ALLOW_LEGACY_KEYS", "false").lower() == "true"
    if allow_legacy:
        valid_keys = load_legacy_keys()
        if token in valid_keys:
            return True

    # HMAC token validation
    # Expected: token = base64(hmac(name + ':' + timestamp))
    # Client must include timestamp in the token or as a separate param
    # For this implementation, we accept tokens in format "ts:signature"
    try:
        if ":" in token:
            ts_str, sig = token.split(":", 1)
            ts = int(ts_str)
            if abs(time.time() - ts) > TOKEN_TTL_SECONDS:
                return False
            payload = f"{name}:{ts_str}".encode("utf-8")
            expected = hmac.new(SECRET, payload, hashlib.sha256).hexdigest()
            return hmac.compare_digest(expected, sig)
    except (ValueError, TypeError):
        pass

    return False

def load_legacy_keys():
    keys_file = "/app/keys.txt"
    if not os.path.exists(keys_file):
        return set()
    with open(keys_file, "r") as f:
        return {line.strip() for line in f if line.strip() and not line.startswith("#")}

# Request handler --------------------------------------------------------------

class AuthHandler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        # Structured security logging
        client_ip = self.client_address[0]
        print(f"[AUTH] {client_ip} - {fmt % args}")

    def _send(self, code, body=b"", content_type="text/plain"):
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        if body:
            self.wfile.write(body)

    def _get_client_ip(self):
        # Respect X-Forwarded-For from reverse proxy
        forwarded = self.headers.get("X-Forwarded-For", "")
        if forwarded:
            return forwarded.split(",")[0].strip()
        return self.client_address[0]

    def _parse_body(self):
        cl = int(self.headers.get("Content-Length", 0))
        if cl > 4096:
            return {}
        body = self.rfile.read(cl).decode("utf-8", errors="replace")
        return parse_qs(body, keep_blank_values=True)

    def do_GET(self):
        if self.path == "/health":
            self._send(200, b"AUTH_OK")
            return
        self._send(404)

    def do_POST(self):
        client_ip = self._get_client_ip()

        # Rate limit check
        if not check_rate_limit(client_ip):
            print(f"[AUTH] RATE_LIMITED ip={client_ip}")
            self._send(429, b"RATE_LIMITED")
            return

        params = self._parse_body()
        name = params.get("name", [""])[0]
        token = params.get("token", [""])[0]

        # Input validation
        if not validate_stream_name(name):
            print(f"[AUTH] INVALID_NAME ip={client_ip} name='{name[:50]}'")
            self._send(403, b"INVALID_NAME")
            return

        # Path traversal sanity check (extra layer)
        if ".." in name or "/" in name or "\\" in name:
            print(f"[AUTH] PATH_TRAVERSAL ip={client_ip} name='{name}'")
            self._send(403, b"PATH_TRAVERSAL")
            return

        # Token validation
        if not validate_token(name, token):
            print(f"[AUTH] DENY ip={client_ip} name='{name}'")
            self._send(403, b"FORBIDDEN")
            return

        print(f"[AUTH] ALLOW ip={client_ip} name='{name}'")
        self._send(200, b"OK")

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "POST, OPTIONS")
        self.end_headers()


if __name__ == "__main__":
    print(f"[AUTH] HMAC secret loaded ({len(SECRET)} bytes)")
    print(f"[AUTH] Rate limit: {RATE_LIMIT_MAX}/{RATE_LIMIT_WINDOW}s")
    print(f"[AUTH] Token TTL: {TOKEN_TTL_SECONDS}s")
    print(f"[AUTH] Listening on port {PORT}")
    server = HTTPServer(("0.0.0.0", PORT), AuthHandler)
    server.serve_forever()
