# ADR-003: Encoding Parameters for Screen/Terminal Content

**Date:** 2026-05-17  
**Status:** Accepted  
**Scope:** Video codec, preset, tune, and bitrate selection for desktop/terminal streaming.

---

## Context

Twitch accepts H.264/AAC via RTMP. The original project used `libx264`, `-tune film`, `-preset ultrafast`, and `libmp3lame` audio. These choices must be re-evaluated for terminal/text content and modern Twitch guidelines.

## Decision

### Video
- **Codec:** `libx264` (still the universal standard for RTMP/H.264).
- **Preset:** `veryfast` (balance between CPU usage and compression efficiency).
- **Tune:** `zerolatency` for general use; `stillimage` for pure terminal/static text streams.
- **Pixel Format:** `yuv420p` (mandatory for Twitch compatibility).
- **GOP:** `2 * FPS` (keyframe every 2 seconds, matching Twitch requirement [^1]).
- **Bitrate:** CBR with `bufsize = 2 * bitrate` (Twitch recommends CBR for stability).

### Audio
- **Codec:** `aac` (native FFmpeg AAC encoder). Twitch recommends AAC over MP3 [^1].
- **Bitrate:** `160k` (standard for stereo streaming).
- **Sample Rate:** `48000 Hz` (modern standard; 44100 also accepted).

## Rationale

1. **`-tune film` → `zerolatency`:** Film tune optimizes for high-motion cinematic content with grain. Desktop and terminal content have sharp edges and static regions. `zerolatency` reduces encoding latency and is preferred for streaming [^2].
2. **`libmp3lame` → `aac`:** AAC is the modern standard for RTMP streams and is natively supported by FFmpeg without external libraries.
3. **CBR with 2x buffer:** Twitch explicitly recommends CBR to prevent bitrate spikes that cause transcoding artifacts [^1].
4. **Preset `veryfast`:** `ultrafast` produces significantly larger bitstreams for marginal CPU savings. `veryfast` is the sweet spot for 720p30 streaming on modern CPUs.

## Consequences

- **Positive:** Lower stream latency, better Twitch compatibility, sharper text.
- **Positive:** AAC encoder is built into FFmpeg; no extra compile flags needed.
- **Negative:** `zerolatency` produces slightly larger files than `film` at the same quality for cinematic content. This is irrelevant for our use case.

## Alternatives Considered

- **NVENC/VA-API hardware encoding:** Rejected as default because it requires specific GPUs and drivers. Reserved for future ADR.
- **VP9/AV1:** Rejected. Twitch RTMP ingestion does not support these codecs.
- **CRF instead of CBR:** Rejected. Twitch recommends CBR for live streaming to avoid transcoding buffer overflows.

## References

[^1]: Twitch. (2025). *Broadcast Ingest Guide — Encoder Settings*. https://help.twitch.tv/s/article/broadcast-guidelines
[^2]: FFmpeg Documentation. (2025). *x264 tuning*. https://trac.ffmpeg.org/wiki/Encode/H.264
