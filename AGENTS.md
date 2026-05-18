# Twitch Terminal Streaming — Agent Guide

## Philosophy: SOLID-Driven Systems File Making

Every file, module, and function in this project is designed around the **SOLID** principles of software engineering. The goal is a maintainable, extensible, and testable streaming system—not a monolithic script.

---

## Architecture Overview

```
.
├── AGENTS.md              # This file
├── README.md              # Human-facing documentation
├── config/
│   └── stream.conf        # User configuration (data, not logic)
├── lib/
│   ├── utils.sh           # Shared utilities (logging, guards)
│   ├── config-loader.sh   # S: Load and validate config
│   ├── display.sh         # S: Display geometry detection
│   ├── audio.sh           # S: Audio backend abstraction
│   ├── video.sh           # S: Video source abstraction
│   └── stream.sh          # S: FFmpeg orchestration
└── bin/
    └── twitch-stream      # Entry point (thin orchestrator)
```

---

## SOLID Mapping

### Single Responsibility (S)
- `config-loader.sh` — **Only** loads and validates configuration. It never touches ffmpeg.
- `display.sh` — **Only** answers "what is the capture geometry?" It knows nothing about Twitch.
- `audio.sh` — **Only** resolves audio backends and builds ffmpeg audio arguments.
- `video.sh` — **Only** resolves video sources and builds ffmpeg video arguments.
- `stream.sh` — **Only** assembles the ffmpeg command and executes it.

### Open/Closed (O)
- To add a new audio backend (e.g., JACK, PipeWire native), create a function in `audio.sh` and register it in `_audio_backends`. Do **not** modify the core stream logic.
- To add a new display detector (e.g., Wayland `wlroots` protocol), create a function in `display.sh` and register it in `_display_detectors`.

### Liskov Substitution (L)
- Any audio backend function must produce a valid `FFMPEG_AUDIO_INPUT` array. The stream engine does not care *which* backend produced it.
- Any display detector must set `TOPXY` and `INRES`. The stream engine does not care *how* they were detected.

### Interface Segregation (I)
- `config/stream.conf` exposes **only** the knobs a user needs. Internals (GOP math, buffer sizing) are hidden in `stream.sh`.
- Users who only want fullscreen never interact with window-selection code.

### Dependency Inversion (D)
- `bin/twitch-stream` depends on abstractions: `audio_get_input`, `display_get_geometry`, `stream_build_cmd`.
- It does **not** depend on `xrandr`, `pactl`, or `ffmpeg` directly.

---

## Coding Conventions

1. **Every library file** must be sourceable (`source lib/foo.sh`) without side effects. Initialization happens in explicit `*_init` functions.
2. **All functions** are prefixed with their module name: `audio_`, `display_`, `stream_`, `config_`.
3. **No global variables** are written outside of `*_init` or explicit setter functions.
4. **Fail fast**: Use `set -euo pipefail` in the entry point. Libraries use `die()` for fatal errors.
5. **Pure functions** that compute values should echo their result, not set globals when possible.
6. **Arrays** are preferred over strings for building command arguments (prevents word-splitting bugs).

---

## Agent Workflow

1. Read `config/stream.conf` to understand user-facing options.
2. Read `bin/twitch-stream` to understand the orchestration flow.
3. Modify libraries, not the entry point, when adding features.
4. Update this file if you change architectural boundaries.
