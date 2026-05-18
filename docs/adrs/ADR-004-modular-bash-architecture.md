# ADR-004: Modular Bash Architecture

**Date:** 2026-05-17  
**Status:** Accepted  
**Scope:** Project structure and language choice.

---

## Context

The original project was a single 374-line Bash script with mixed concerns: configuration, window detection, audio module loading, ffmpeg invocation, and argument parsing all in one file. This is unmaintainable and untestable.

## Decision

Restructure into a **modular Bash project** with explicit interfaces:

```
config/          # Data (user-configurable values)
lib/             # Libraries (sourcable, no side effects on load)
bin/             # Entry point (thin orchestrator)
docs/adrs/       # Decision records
```

Each library exposes a stable contract:
- `lib/audio.sh` → `audio_detect()`, `audio_build_input()`
- `lib/display.sh` → `display_detect_geometry()`
- `lib/stream.sh` → `stream_build_cmd()`, `stream_run()`

## Rationale

1. **Testability:** Individual functions can be sourced and unit-tested in isolation.
2. **Readability:** A new contributor understands the system by reading `bin/twitch-stream` (the orchestrator) and then diving into one concern at a time.
3. **Bash is sufficient:** This is a glue system (ffmpeg + x11grab + audio). Rewriting in Python or Go adds dependencies and build steps without meaningful benefit. Bash is the correct tool for the job when architected well.
4. **Single Responsibility:** A developer debugging audio issues reads only `lib/audio.sh`.

## Consequences

- **Positive:** Clear boundaries. Easy to extend.
- **Positive:** No build step. Clone and run.
- **Negative:** Bash lacks true namespaces and import systems. We mitigate this with strict function naming conventions.
- **Negative:** Error handling in Bash is verbose. We mitigate with `set -euo pipefail` and a shared `die()` utility.

## Alternatives Considered

- **Python with asyncio:** Rejected. Adds Python dependency and does not solve the core problem (invoking ffmpeg correctly).
- **Go binary:** Rejected. Requires compilation and cross-platform build considerations for a simple ffmpeg wrapper.
- **OBS CLI:** Rejected. OBS is a heavy GUI application; this project targets lightweight terminal-driven workflows.

## References

[^1]: Google Shell Style Guide. (2025). https://google.github.io/styleguide/shellguide.html
