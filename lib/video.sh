#!/bin/bash
#
# lib/video.sh — Video source and webcam overlay logic
# Contract: Source-safe.
#

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "[FATAL] video.sh must be sourced, not executed directly." >&2
    exit 1
fi

# Webcam filter string for ffmpeg filter_complex
declare -g VIDEO_WEBCAM_FILTER=""

# Validates and configures webcam overlay.
# Args: webcam_device webcam_wh webcam_xy screen_width
video_configure_webcam() {
    local webcam="${1:-}"
    local webcam_wh="${2:-}"
    local webcam_xy="${3:-}"
    local screen_w="${4:-1920}"

    VIDEO_WEBCAM_FILTER=""

    if [[ -z "$webcam" ]]; then
        utils_info "Webcam disabled (not configured)."
        return
    fi

    if [[ ! -c "$webcam" ]]; then
        utils_warn "Webcam not found: $webcam. Skipping overlay."
        return
    fi

    if [[ -z "$webcam_wh" ]]; then
        utils_warn "WEBCAM_WH not set. Disabling webcam overlay."
        return
    fi

    local pos="$webcam_xy"
    if [[ -z "$pos" ]]; then
        local webcam_w
        webcam_w=$(echo "$webcam_wh" | cut -d: -f1)
        pos="$(( screen_w - webcam_w - 10 )):10"
        utils_info "Webcam position auto-set to $pos"
    fi

    VIDEO_WEBCAM_FILTER="[0:v][1:v]overlay=${pos}[outv]"
    utils_info "Webcam overlay enabled: $webcam at $pos (size $webcam_wh)"
}

# Returns the x264 tune based on mode.
# Args: mode (auto, fullscreen, terminal, coords)
video_get_tune() {
    local mode="${1:-auto}"
    if [[ "$mode" == "terminal" ]]; then
        echo "stillimage"
    else
        echo "zerolatency"
    fi
}
