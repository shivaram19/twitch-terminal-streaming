# Design Principles

**Date:** 2026-05-17  
**Scope:** Engineering culture and structural decisions for this project.  
**Version:** 1.0

---

## SOLID-Driven Systems File Making

Every file is a system component with a single, well-defined contract.

- **Single Responsibility:** A file changes for exactly one reason. `lib/audio.sh` changes only when audio capture requirements change.
- **Open/Closed:** New display detectors or audio backends are added by registration, not by modifying existing code.
- **Liskov Substitution:** Any audio backend can be swapped without changing the stream orchestrator.
- **Interface Segregation:** The entry point depends only on high-level functions (`audio_get_input`, `display_get_geometry`), not on `pactl` or `xrandr` directly.
- **Dependency Inversion:** `bin/twitch-stream` depends on abstractions (shell functions with stable contracts), not on concrete tools.

---

## Modularity in Bash

Bash is not an obstacle to good architecture. We enforce modularity through:

1. **Source-isolation:** Every `lib/*.sh` can be `source`d without side effects.
2. **Namespacing:** All functions prefixed with module name (`audio_`, `display_`, `stream_`).
3. **Explicit initialization:** Side-effectful setup happens in `*_init` functions called by the orchestrator.
4. **Array-based argument building:** Prevents word-splitting and quoting bugs when constructing ffmpeg commands.

---

## The Ten Personas Applied

### 01. Research Scientist
Every encoding parameter (preset, tune, GOP, bufsize) is traceable to FFmpeg documentation or Twitch ingestion guidelines.

### 02. First-Principles Engineer
The streaming pipeline is decomposed into axiomatic stages:
`Capture → Filter/Overlay → Encode → Mux → Transmit`
Each stage is independently replaceable.

### 03. Distributed Systems Architect
While this is a single-node streamer, we design for failure modes: network drops, encoder crashes, audio subsystem restarts. The system must degrade gracefully.

### 04. Infrastructure-First SRE
Observability is mandatory. Every script supports `--verbose` and `--dry-run`. Exit codes are meaningful. Logs are structured.

### 05. Ethical Technologist
Stream keys live only in user-owned files. No telemetry. No external API calls beyond the RTMP endpoint.

### 06. Resource Strategist
Bitrate presets are documented with CPU impact estimates. Users can trade quality for CPU.

### 07. Diagnostic Problem-Solver
Error messages suggest root causes, not symptoms. "ffmpeg not found" links to installation docs.

### 08. Curious Explorer
Rejected alternatives (e.g., `avconv`, `ffmpeg -f kmsgrab`) are documented in ADRs, not deleted from history.

### 09. Clarity-Driven Communicator
ADRs exist for every architectural boundary. Code comments explain *why*, not *what*.

### 10. Inner-Self Guided Builder
We build a correct, minimal system. No cargo-culted flags. No "it worked on my machine" configurations.
