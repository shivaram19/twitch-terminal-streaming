# ADR-002: Audio Backend Abstraction

**Date:** 2026-05-17  
**Status:** Accepted  
**Scope:** Audio capture subsystem design.

---

## Context

Linux audio is fragmented across ALSA (kernel), PulseAudio (user-space mixer), and PipeWire (modern unified server). FFmpeg supports `-f alsa`, `-f pulse`, and indirectly PipeWire via PulseAudio compatibility. The script must work on systems with any of these subsystems.

## Decision

Implement a **detect-and-delegate** abstraction layer:

1. Auto-detect the active audio server by probing running processes and available commands.
2. Build the appropriate FFmpeg input arguments (`-f pulse -i default`, `-f alsa -i default`, or none).
3. Allow explicit override via `AUDIO_DEVICE` configuration.

## Rationale

1. **User experience:** Users should not need to know their audio subsystem. Auto-detection removes configuration burden.
2. **Open/Closed:** New backends (e.g., native PipeWire `-f pipewire`) are added by extending the detection array, not by rewriting the stream logic.
3. **Fail-safe:** If no audio server is detected, the system streams video-only rather than crashing.

## Consequences

- **Positive:** Works on ALSA-only systems, PulseAudio systems, and PipeWire systems (via Pulse compatibility layer).
- **Positive:** Supports headless/CI scenarios where audio is intentionally absent (`AUDIO_DEVICE=none`).
- **Negative:** Auto-detection adds a small startup latency (~50–100ms for process probing).
- **Negative:** PipeWire-native capture (higher quality, lower latency) is not yet utilized; we rely on the PA compatibility shim.

## Alternatives Considered

- **Hard-code PulseAudio:** Rejected. Breaks on ALSA-only containers and minimal systems.
- **Require user to specify audio device:** Rejected. Violates zero-config philosophy for common cases.
- **Use PulseAudio null-sink module loading:** Rejected. The original `twitch_ffmpeg.sh` loaded `module-null-sink` automatically, but this is invasive (modifies the user's audio graph) and fails on PipeWire or ALSA. Audio routing is now the user's responsibility via `pavucontrol`.

## References

[^1]: FFmpeg Documentation. (2025). *ALSA and PulseAudio input devices*. https://ffmpeg.org/ffmpeg-devices.html#alsa
[^2]: PulseAudio Documentation. (2025). *Module loading*. https://www.freedesktop.org/wiki/Software/PulseAudio/Documentation/User/Modules/
