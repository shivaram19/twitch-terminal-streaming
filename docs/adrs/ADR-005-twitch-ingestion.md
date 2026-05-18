# ADR-005: Twitch Ingestion Endpoint Strategy

**Date:** 2026-05-17  
**Status:** Accepted  
**Scope:** RTMP endpoint selection and stream key handling.

---

## Context

Twitch provides multiple ingestion servers globally. The original script used `live-fra.twitch.tv` (Frankfurt) as a hard-coded default. Modern Twitch ingestion uses a central `live.twitch.tv` endpoint that geo-load-balances automatically.

## Decision

1. **Primary endpoint:** `rtmp://live.twitch.tv/app/${STREAM_KEY}`
2. **Override:** Users may specify `SERVER=live-fra`, `SERVER=live-jfk`, etc., via config.
3. **Key storage:** Support `./twitch_key` (local, gitignored) and `~/.twitch_key` (global). The local file takes precedence.
4. **Key hygiene:** Keys are trimmed of whitespace on load. Keys are never logged.

## Rationale

1. **Auto-routing:** `live.twitch.tv` automatically routes to the nearest ingest point [^1]. Hard-coding a regional server is a footgun when traveling or deploying to cloud regions.
2. **Security:** Stream keys are credentials. They must not appear in process listings (`ps aux`) or logs. We use `-loglevel error` in quiet mode and never echo the key.
3. **Precedence:** Local keys allow per-project streaming accounts; global keys allow user-wide defaults.

## Consequences

- **Positive:** Zero-config geo-routing for most users.
- **Positive:** Explicit override for users with known-optimal ingest servers.
- **Negative:** `live.twitch.tv` occasionally routes to a suboptimal ingest during regional outages. Users can override via `SERVER`.

## Alternatives Considered

- **Ingest API query:** Rejected. Adds a network dependency and latency on startup. Users who need this can set `SERVER` manually.
- **Single key file only:** Rejected. Flexibility between project-local and global keys is a common user expectation.

## References

[^1]: Twitch. (2025). *Ingest Endpoints and RTMP URLs*. https://help.twitch.tv/s/article/broadcast-guidelines
