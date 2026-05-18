# ADR-006: Self-Hosted RTMP Server Selection

**Date:** 2026-05-17  
**Status:** Accepted  
**Scope:** Infrastructure for your-domain.com custom streaming endpoint.

---

## Context

The project owner operates the domain `your-domain.com` and wishes to stream to a self-controlled endpoint rather than (or in addition to) Twitch. This requires an RTMP ingestion server capable of receiving ffmpeg streams and serving them to viewers.

## Candidate Servers

| Server | RTMP Ingest | HLS Output | WebRTC | Complexity | Maturity |
|---|---|---|---|---|---|
| nginx-rtmp | ✅ | ✅ | ❌ | Low | Very High |
| SRS | ✅ | ✅ | ✅ | Medium | High |
| OvenMediaEngine | ✅ | ✅ | ✅ | High | Medium |
| MonaServer2 | ✅ | ✅ | ❌ | Low | Low |

## Decision

Select **nginx-rtmp** as the primary server, deployed via **Docker Compose**.

## Rationale

1. **Maturity:** nginx-rtmp-module has been in production use for over a decade. It is the de-facto standard for self-hosted RTMP [^1].
2. **Simplicity:** A single nginx.conf with the rtmp{} block is sufficient for ingest + HLS.
3. **HLS for browsers:** Modern browsers block Flash/RTMP. HLS (`*.m3u8`) is the universal playback format. nginx-rtmp generates HLS fragments automatically.
4. **Resource efficiency:** Suitable for small VPS instances (1–2 vCPU, 2GB RAM).
5. **WebRTC deferred:** While WebRTC offers lower latency, it adds significant complexity (TURN/STUN, SDP negotiation). HLS with a 3–6 second latency is acceptable for this phase.

## Architecture

```
Stream Source (ffmpeg) → RTMP → nginx-rtmp (your-domain.com:1935)
                                    ↓
                              HLS fragments (/tmp/hls/)
                                    ↓
              HTTPS → nginx web → HLS player (video.js or hls.js)
```

## Consequences

- **Positive:** Full ownership of the stream pipeline. No dependency on Twitch ingestion.
- **Positive:** Easy to add authentication (on_publish hook) and multi-bitrate later.
- **Negative:** Self-hosted means the operator is responsible for uptime, bandwidth, and scaling.
- **Negative:** HLS latency is higher than RTMP direct play. Acceptable trade-off for browser compatibility.

## Alternatives Considered

- **SRS:** Rejected as primary for this phase. Excellent features but adds operational surface area. Reserved for Phase 2 if WebRTC or clustering is needed.
- **OvenMediaEngine:** Rejected. Too complex for a single-domain deployment.
- **MonaServer2:** Rejected. Smaller community, less documentation.

## References

[^1]: Roman Arutyunyan. (2025). *nginx-rtmp-module documentation*. https://github.com/arut/nginx-rtmp-module
[^2]: Video.js Documentation. (2025). *HLS Playback*. https://videojs.com
