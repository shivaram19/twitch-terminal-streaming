# Research-First Covenant

**Date:** 2026-05-17  
**Scope:** All architectural and engineering decisions in the Twitch Terminal Streaming project.  
**Research Phase:** Foundation  
**Version:** 1.0

---

## Preamble

This project streams terminal, desktop, and webcam content to Twitch.tv. Even at small scale, the interaction between capture APIs, audio subsystems, video codecs, and network streaming creates a complex systems problem. Decisions made without research lead to broken streams, audio drift, desync, and unmaintainable scripts.

The Research-First Covenant mandates a rigorous workflow before any production code is committed.

---

## The Workflow

```
Decompose → BFS → DFS → Bidirectional → ADR → Code
```

1. **Decompose:** Break the problem into orthogonal concerns (capture, audio, encoding, transport, control).
2. **BFS (Breadth-First):** Map the full landscape of available technologies for each concern.
3. **DFS (Depth-First):** Deep-dive into 2–3 leading candidates per concern.
4. **Bidirectional:** Cross-analyze interactions (e.g., how audio backend choice impacts A/V sync).
5. **ADR:** Write an Architecture Decision Record with context, decision, consequences, and alternatives.
6. **Code:** Only after ADR approval.

---

## Citation Requirements

Every claim requires a numbered reference to a Tier 1–3 source:

- **T1:** Peer-reviewed papers, RFCs, kernel documentation, FFmpeg official docs.
- **T2:** arXiv papers with reproduction steps, canonical whitepapers (e.g., Twitch ingestion docs).
- **T3:** Official project documentation (ffmpeg.org, freedesktop.org PulseAudio docs).

**Prohibited as primary citations:** Unverified blog posts, Stack Overflow answers, marketing materials, Reddit threads.

---

## The 10-Persona Filter

Every change must satisfy evidence demands from all ten personas:

| Persona | Evidence Required |
|---|---|
| Research Scientist | Citations for every technical claim. |
| First-Principles Engineer | Derivation from capture pipeline axioms (pixels → encode → mux → transmit). |
| Distributed Systems Architect | Failure modes and recovery (reconnection, bitrate adaptation). |
| Infrastructure-First SRE | Observability hooks, log levels, health checks. |
| Ethical Technologist | Minimal resource usage, no telemetry, user-owned keys. |
| Resource Strategist | CPU/memory/network trade-off analysis per preset. |
| Diagnostic Problem-Solver | Structured error codes, debuggability. |
| Curious Explorer | Documented experiment logs for rejected alternatives. |
| Clarity-Driven Communicator | ADR for every architectural boundary. |
| Inner-Self Guided Builder | Build what is correct, not what is easiest to copy-paste. |

---

## Anti-Patterns (Architectural Malpractice)

The following phrases and patterns are instant violations:

- "Just use X, everyone does."
- "The docs say it's fast." (without measurement or citation)
- "We'll fix it in production."
- "It's just a bash script, who cares about architecture?"
- Adding dependencies without TCO analysis.
- Making architectural decisions without an ADR.

---

## References

[^1]: FFmpeg Documentation. (2025). *FFmpeg Streaming Guide*. https://ffmpeg.org/ffmpeg.html
[^2]: Twitch. (2025). *Broadcast Ingest Guide*. https://help.twitch.tv/s/article/broadcast-guidelines
