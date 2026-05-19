#!/bin/bash
#
# stream-to-trayini.sh — macOS/Linux compatible streaming script
# No modules, no declare -g, works with old bash.
#

set -e

# ── Configuration ──────────────────────────────────────────────────────────

STREAM_NAME="${STREAM_NAME:-mystream}"
RTMP_URL="${RTMP_URL:-rtmp://live.trayini.ai/live}"
TOKEN_FILE="${TOKEN_FILE:-./twitch_key}"

# Low-resource preset for 8GB RAM
OUTRES="${OUTRES:-854x480}"
FPS="${FPS:-24}"
THREADS="${THREADS:-2}"
QUALITY="${QUALITY:-ultrafast}"
CBR="${CBR:-1500k}"
AUDIO_RATE="${AUDIO_RATE:-48000}"
AUDIO_BITRATE="${AUDIO_BITRATE:-128k}"

# ── Validate ───────────────────────────────────────────────────────────────

if ! command -v ffmpeg >/dev/null 2>&1; then
    echo "[ERROR] ffmpeg not found. Install it first:"
    echo "  macOS: brew install ffmpeg"
    echo "  Ubuntu: sudo apt install ffmpeg"
    exit 1
fi

if [[ ! -f "$TOKEN_FILE" ]]; then
    echo "[ERROR] Token file not found: $TOKEN_FILE"
    echo "Create it with: echo 'YOUR_TOKEN' > $TOKEN_FILE"
    exit 1
fi

TOKEN="$(tr -d '[:space:]' < "$TOKEN_FILE")"
if [[ -z "$TOKEN" ]]; then
    echo "[ERROR] Token file is empty: $TOKEN_FILE"
    exit 1
fi

# ── Detect OS and capture method ───────────────────────────────────────────

IS_MACOS=false
if [[ "$(uname -s)" == "Darwin" ]]; then
    IS_MACOS=true
fi

# ── Detect screen resolution ───────────────────────────────────────────────

INRES="1920x1080"
if [[ "$IS_MACOS" == true ]]; then
    # macOS: try to get display resolution
    if command -v system_profiler >/dev/null 2>&1; then
        RES="$(system_profiler SPDisplaysDataType 2>/dev/null | grep 'Resolution' | head -1 | sed 's/.*Resolution: //' | sed 's/ //g')" || true
        if [[ -n "$RES" ]]; then
            INRES="$RES"
        fi
    fi
else
    # Linux
    if command -v xrandr >/dev/null 2>&1; then
        RES="$(xrandr 2>/dev/null | grep '\*' | awk '{print $1}' | head -1)" || true
        if [[ -n "$RES" ]]; then
            INRES="$RES"
        fi
    fi
    if [[ -z "${DISPLAY:-}" ]]; then
        DISPLAY=":0.0"
        export DISPLAY
    fi
fi

# ── Build ffmpeg input ─────────────────────────────────────────────────────

FFMPEG_INPUT=()

if [[ "$IS_MACOS" == true ]]; then
    # macOS: use avfoundation
    # Video from screen (index 0 is usually camera, 1+ may be screen)
    # Audio from default audio device
    echo "[INFO] macOS detected. Using avfoundation capture."
    echo "[INFO] If this fails, run: ffmpeg -f avfoundation -list_devices true -i \"\""
    echo ""
    
    # Try screen capture first (device index varies, 0=camera, 1=screen usually)
    # If you want CAMERA instead, change "1:none" to "0:none"
    FFMPEG_INPUT+=(-f avfoundation -framerate "$FPS" -video_size "$OUTRES" -i "1:none")
    FFMPEG_INPUT+=(-f avfoundation -i ":0")
else
    # Linux: use x11grab + pulse/alsa
    FFMPEG_INPUT+=(-f x11grab -framerate "$FPS" -s "$INRES" -i "${DISPLAY:-:0.0}+0,0")
    
    # Try to find audio
    if command -v pactl >/dev/null 2>&1; then
        FFMPEG_INPUT+=(-f pulse -i default)
    else
        FFMPEG_INPUT+=(-f alsa -i hw:0,0)
    fi
fi

# ── Build ffmpeg output ────────────────────────────────────────────────────

GOP=$((FPS * 2))
BUF="${CBR%k}00"  # Convert 1500k → 150000 for bufsize

OUTPUT_URL="${RTMP_URL}/${STREAM_NAME}?token=${TOKEN}"

echo "[INFO] Streaming to: $OUTPUT_URL"
echo "[INFO] Resolution: $INRES → $OUTRES @ ${FPS}fps"
echo "[INFO] Bitrate: $CBR (preset: $QUALITY, threads: $THREADS)"
echo "[INFO] Press 'q' or Ctrl+C to stop"
echo "[INFO] Watch at: https://live.trayini.ai/?key=$STREAM_NAME"
echo ""

# ── Run ffmpeg ─────────────────────────────────────────────────────────────

ffmpeg -hide_banner \
    "${FFMPEG_INPUT[@]}" \
    -c:v libx264 -preset "$QUALITY" -tune zerolatency \
    -pix_fmt yuv420p -s "$OUTRES" -r "$FPS" \
    -g "$GOP" -keyint_min "$FPS" \
    -b:v "$CBR" -maxrate "$CBR" -bufsize "${BUF}k" \
    -threads "$THREADS" \
    -c:a aac -b:a "$AUDIO_BITRATE" -ar "$AUDIO_RATE" -ac 2 \
    -f flv \
    "$OUTPUT_URL"
