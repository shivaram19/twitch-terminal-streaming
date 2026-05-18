# ADR-001: Screen Capture Backend

**Date:** 2026-05-17  
**Status:** Accepted  
**Scope:** Video capture source for Linux desktop/terminal streaming.

---

## Context

To stream the Linux desktop or terminal to Twitch, we must capture the framebuffer or a window's contents. Multiple capture backends exist:

| Backend | Mechanism | Root Required | Wayland Compatible | Performance |
|---|---|---|---|---|
| x11grab | X11 SHM/record extension | No | No (XWayland only) | Medium |
| kmsgrab | Direct DRM/KMS framebuffer | Yes | N/A (kernel-level) | Very High |
| pipewire | Portal/screencast | No | Yes | High |
| v4l2loopback + obs | Indirect | No | Yes | High |

## Decision

We select **x11grab** as the primary capture backend.

## Rationale

1. **Zero-privilege operation:** `kmsgrab` requires root or video group membership, violating the principle of least privilege [^1].
2. **Ubiquity:** X11 remains the dominant display server for gaming and streaming workloads on Linux. Wayland adoption is growing but screen capture on Wayland requires a compositor-specific portal [^2].
3. **Simplicity:** `x11grab` is a built-in FFmpeg input device with no additional dependencies.
4. **Terminal focus:** This project targets terminal and desktop streaming. X11 window selection (`xwininfo`) provides exact geometry without guesswork.

## Consequences

- **Positive:** Works out of the box on Ubuntu 20.04–24.04, Debian, and most gaming distributions.
- **Negative:** Does not natively capture Wayland-native windows. Users on pure Wayland sessions must run the target application under XWayland.
- **Negative:** Slightly higher CPU usage than `kmsgrab` due to X11 protocol overhead.

## Alternatives Considered

- **kmsgrab:** Rejected due to privilege requirements and framebuffer coordinate complexity.
- **pipewire:** Rejected as primary because it requires a running PipeWire session and portal negotiation, adding failure modes. Reserved for future ADR if Wayland support becomes mandatory.

## References

[^1]: FFmpeg Documentation. (2025). *x11grab device options*. https://ffmpeg.org/ffmpeg-devices.html#x11grab
[^2]: freedesktop.org. (2025). *XDG Desktop Portal*. https://flatpak.github.io/xdg-desktop-portal/docs/
