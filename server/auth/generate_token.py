#!/usr/bin/env python3
"""
Generate HMAC-signed publish tokens for the StreamServer streaming server.
Usage: python generate_token.py <stream_name>
"""

import hmac
import hashlib
import os
import sys
import time

SECRET_FILE = os.environ.get("HMAC_SECRET_FILE", "../secrets/hmac_secret.txt")

def load_secret():
    if os.path.exists(SECRET_FILE):
        with open(SECRET_FILE, "r") as f:
            return f.read().strip().encode("utf-8")
    fallback = os.environ.get("HMAC_SECRET", "").encode("utf-8")
    if not fallback:
        raise RuntimeError("No HMAC_SECRET_FILE or HMAC_SECRET configured")
    return fallback

def generate_token(name, ttl=3600):
    secret = load_secret()
    ts = str(int(time.time()))
    payload = f"{name}:{ts}".encode("utf-8")
    sig = hmac.new(secret, payload, hashlib.sha256).hexdigest()
    return f"{ts}:{sig}"

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python generate_token.py <stream_name>")
        print("Example: python generate_token.py mystream")
        sys.exit(1)

    name = sys.argv[1]
    token = generate_token(name)
    print(f"Stream name: {name}")
    print(f"Token:       {token}")
    print(f"")
    print(f"Use this token as your stream key, or append ?token={token} to RTMP URL")
    print(f"(Legacy plain-key mode is disabled by default for security)")
