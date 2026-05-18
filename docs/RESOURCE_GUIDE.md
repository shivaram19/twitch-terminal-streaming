# Resource Guide — Running on 8GB Machines

**Date:** 2026-05-18  
**Scope:** Memory and CPU requirements for the twitch-stream client

---

## Benchmark Results

Tests run on a headless cloud VM (2 vCPU, 15GB RAM) using ffmpeg 4.4.2.

### Video-Only Stream (no audio, no webcam)

| Resolution | FPS | Preset | Bitrate | Peak RAM | Avg CPU |
|---|---|---|---|---|---|
| 640×480 | 30 | ultrafast | 1500k | **80 MB** | ~160% |
| 854×480 | 24 | ultrafast | 1500k | **120 MB** | ~160% |
| 1280×720 | 30 | ultrafast | 3000k | **157 MB** | ~155% |
| 1280×720 | 30 | veryfast | 3000k | **258 MB** | ~250% |
| 1920×1080 | 30 | ultrafast | 4500k | **~300 MB** | ~180% |

### With Audio (+ AAC 96k–160k)

Add approximately **20–40 MB** to the above figures.

### With Webcam Overlay

Add approximately **30–60 MB** for the V4L2 input + overlay filter.

---

## Recommended Settings for 8GB Machines

With a browser (~1.5GB), OS (~1.5GB), and your HBM process running, you have roughly **4–5GB of headroom**. Streaming fits easily.

Use `config/low-resource.conf`:

```bash
./bin/twitch-stream --config config/low-resource.conf --fullscreen
```

### Why these settings are safe

- **854×480 @ 24fps**: Half the pixels of 720p. Crisp enough for terminal/desktop.
- **ultrafast preset**: Lowest CPU usage. The quality difference vs. veryfast is negligible for screen content.
- **2 threads**: Leaves CPU cores available for your browser and OS.
- **1500k bitrate**: Low enough for most home upload speeds (needs ~2 Mbps upload).
- **No webcam by default**: Eliminates the biggest RAM/CPU overhead.

**Expected total usage: ~150–200 MB RAM, ~150–200% CPU.**

---

## What Happens If You Push Too Hard?

If you use **1080p + medium preset + 4 threads** on an 8GB machine:
- RAM: ~400–600 MB (still fine)
- CPU: 300–400% (may cause frame drops, stutter, or system lag)
- ffmpeg will log warnings: `cpu capacity exceed` or `frame dropped`

**The system will NOT crash.** ffmpeg degrades gracefully. You’ll just get a bad stream.

---

## How to Test Before Going Live

Always test with `--save` first:

```bash
./bin/twitch-stream --terminal --save test_stream.flv --no-audio
```

Watch the terminal output for:
- `fps=` — should stay near your target (e.g., 24)
- `speed=` — should be **> 1.0x**. If it drops below 1.0, your CPU can’t keep up.
- `size=` and `bitrate=` — should be near your target

Press **Ctrl+C** after 30 seconds, then play the file:

```bash
ffplay test_stream.flv
```

If it plays smoothly, your settings are safe.

---

## If You Have a GPU

If your 8GB machine has an NVIDIA GPU, you can reduce CPU load dramatically:

```bash
# Replace libx264 with NVENC
ffmpeg -f x11grab ... -c:v h264_nvenc -preset p1 -b:v 1500k ...
```

This offloads encoding to the GPU and drops CPU usage to ~20–30%.

We do not enable this by default because it requires proprietary drivers.

---

## Quick Reference: Safe vs. Unsafe

| Setting | Safe on 8GB | Risky on 8GB |
|---|---|---|
| **Resolution** | 854×480, 1280×720 | 1920×1080 |
| **Preset** | ultrafast, veryfast | medium, slow |
| **Threads** | 1–2 | 4–6 |
| **FPS** | 24, 30 | 60 |
| **Webcam** | Off | On (adds load) |
| **Audio** | AAC 96k | AAC 320k |

---

## Bottom Line

**8GB RAM is enough.** The bottleneck is CPU, not memory. Use `config/low-resource.conf`, test with `--save`, and monitor `speed=` in the ffmpeg output. If `speed > 1.0x`, you’re good to go live.
