# Twitch Terminal Streaming

A **security-hardened**, modular streaming system for Linux. Stream your terminal, desktop, or any window—with optional webcam overlay—to **Twitch** or your **own RTMP server**.

[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](https://opensource.org/licenses/Apache-2.0)

## Features

- **🔒 Security-First**: HMAC token auth, fail2ban, rate limiting, non-root Docker containers, dropped capabilities
- **🖥️ Capture Anything**: Terminal (text-optimized), fullscreen desktop, or click-to-select window
- **📹 Webcam Overlay**: Picture-in-picture with auto-positioning
- **🏠 Self-Hosted RTMP**: Full server stack with HLS playback—own your streaming pipeline
- **🎛️ Modern Encoding**: H.264/AAC, CBR, Twitch-compliant keyframes
- **🔧 Modular Architecture**: SOLID-principled Bash libraries—each concern is isolated

## Quick Start

### Stream to Twitch

```bash
# 1. Install ffmpeg
sudo apt update && sudo apt install ffmpeg x11-utils

# 2. Add your Twitch stream key
echo "live_xxxxxxxxxxxxxxxxxxxxxxxxxxxx" > ./twitch_key

# 3. Stream your terminal
./bin/twitch-stream --terminal
```

### Self-Hosted Streaming Server

```bash
cd server
make up
make generate-token name=mystream
# Stream to: rtmp://YOUR_SERVER_IP:1935/live/mystream
# Watch at:  http://YOUR_SERVER_IP:8090/?key=mystream
```

## Installation

```bash
git clone https://github.com/shivaram19/twitch-terminal-streaming.git
cd twitch-terminal-streaming
```

No build step required. Pure Bash + FFmpeg + Docker (for server).

## Usage

```bash
./bin/twitch-stream [OPTIONS]

Options:
  -h, --help        Show help
  -f, --fullscreen  Capture entire screen
  -t, --terminal    Capture screen optimized for terminal/text
  -w, --window      Click to select a window (default)
  -c, --coords      Use coordinates from config
  -q, --quiet       Suppress ffmpeg output (hides stream key)
  -s, --save FILE   Save to file instead of streaming
  --no-audio        Disable audio capture
  --config FILE     Use alternate config file
  --dry-run         Print what would be executed
```

### Examples

```bash
# Fullscreen desktop stream
./bin/twitch-stream --fullscreen

# Terminal stream with webcam overlay, no audio
./bin/twitch-stream --terminal --no-audio

# Stream to your own server
CFG_CUSTOM_URL="rtmp://your-domain.com/live" ./bin/twitch-stream --fullscreen

# Save window capture to file for testing
./bin/twitch-stream --window --save test.flv
```

## Configuration

Edit `config/stream.conf` or set environment variables:

| Variable | Default | Description |
|---|---|---|
| `CFG_OUTRES` | `1280x720` | Output resolution |
| `CFG_FPS` | `30` | Frame rate |
| `CFG_CBR` | `3000k` | Video bitrate |
| `CFG_QUALITY` | `veryfast` | x264 preset |
| `CFG_WEBCAM` | `/dev/video0` | Webcam device (empty to disable) |
| `CFG_AUDIO_DEVICE` | (auto) | `pulse`, `alsa`, or `none` |
| `CFG_MODE` | `auto` | Default capture mode |
| `CFG_CUSTOM_URL` | | Self-hosted RTMP endpoint |

## Architecture

```
config/          # User configuration (data, not logic)
lib/             # Libraries (source-safe, no side effects)
  utils.sh         # Logging, guards, helpers
  config-loader.sh # Configuration loading and validation
  display.sh       # Display geometry detection
  audio.sh         # Audio backend abstraction
  video.sh         # Video tuning and webcam overlay
  stream.sh        # FFmpeg command builder
bin/
  twitch-stream    # Thin orchestrator entry point
server/          # Self-hosted RTMP/HLS stack (optional)
  docker-compose.yml   # Hardened multi-service orchestration
  nginx/nginx.conf     # RTMP + HLS + HTTP
  auth/                # HMAC token authentication
  www/                 # Video.js web player
  security/            # fail2ban, hardening scripts
  DEPLOY.md            # Production deployment guide
docs/
  adrs/            # Architecture Decision Records
  principles/      # Design principles
```

## Security

This project was designed with a **defense-in-depth** security model:

- **HMAC-SHA256 token authentication** for RTMP publish
- **Per-IP rate limiting** on auth attempts
- **Stream name validation** (alphanumeric only — prevents path traversal)
- **fail2ban** integration for brute-force protection
- **Docker hardening**: non-root user, dropped capabilities, read-only filesystem, resource limits
- **Host hardening**: UFW firewall, sysctl network security, log rotation
- **No telemetry, no external APIs, no data collection**

Read the full security audit: [`server/security/SECURITY.md`](server/security/SECURITY.md)

## Self-Hosted Server Setup

### Prerequisites

- Linux server with public IP
- Docker + Docker Compose
- Domain (optional, for SSL)

### Deploy

```bash
cd server
./deploy.sh root@YOUR_SERVER_IP
```

### Post-Deploy

```bash
# On the server
cd /opt/stream-server

# Generate a stream token
make generate-token name=mystream

# Add SSL (requires DNS A record pointing to your server)
sudo certbot --nginx -d live.your-domain.com
```

### Architecture

```
[ Streamer ] → RTMP → your-domain.com:1935
                           ↓
                    nginx-rtmp (Docker)
                      ├── HMAC auth check
                      ├── HLS fragment generation
                      └── HTTP serving (video.js player)
```

## ADRs

Every major decision is documented:

- **ADR-001**: Screen Capture Backend (x11grab)
- **ADR-002**: Audio Backend Abstraction
- **ADR-003**: Encoding Parameters for Screen/Terminal Content
- **ADR-004**: Modular Bash Architecture
- **ADR-005**: Twitch Ingestion Endpoint Strategy
- **ADR-006**: Self-Hosted RTMP Server Selection

Read them in [`docs/adrs/`](docs/adrs/).

## Requirements

- Linux with X11 (XWayland works for Wayland users)
- FFmpeg 4.x+ with `libx264` and `aac` encoder support
- One of: `xrandr`, `xdpyinfo`, or `xwininfo` (for display detection)
- Optional: PulseAudio or ALSA (for audio capture)
- Optional: V4L2 webcam (for overlay)
- Optional: Docker + Docker Compose (for self-hosted server)

## Contributing

1. Read `AGENTS.md` for the engineering philosophy
2. Follow the Research-First Covenant: no code without an ADR for architectural changes
3. Ensure `bash -n` passes on all shell scripts
4. Run `python3 -m py_compile` on Python files

## License

Apache License 2.0 — see [`LICENSE`](LICENSE) for details.

## Acknowledgments

Original concept by [Giovanni Dante Grazioli](https://github.com/wargio/Twitch-Streamer-Linux). Re-architected and security-hardened by the StreamServer contributors.
