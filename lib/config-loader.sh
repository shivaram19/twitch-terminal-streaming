#!/bin/bash
#
# lib/config-loader.sh — Configuration loading and validation
# Contract: Source-safe. Call config_load() to populate globals.
#

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "[FATAL] config-loader.sh must be sourced, not executed directly." >&2
    exit 1
fi

# Default configuration values -------------------------------------------------

declare -g CFG_FFMPEG_PATH="${CFG_FFMPEG_PATH:-ffmpeg}"
declare -g CFG_OUTRES="${CFG_OUTRES:-1280x720}"
declare -g CFG_FPS="${CFG_FPS:-30}"
declare -g CFG_THREADS="${CFG_THREADS:-4}"
declare -g CFG_QUALITY="${CFG_QUALITY:-veryfast}"
declare -g CFG_CBR="${CFG_CBR:-3000k}"
declare -g CFG_AUDIO_RATE="${CFG_AUDIO_RATE:-48000}"
declare -g CFG_AUDIO_CODEC="${CFG_AUDIO_CODEC:-aac}"
declare -g CFG_AUDIO_BITRATE="${CFG_AUDIO_BITRATE:-160k}"
declare -g CFG_AUDIO_DEVICE="${CFG_AUDIO_DEVICE:-}"
declare -g CFG_WEBCAM="${CFG_WEBCAM:-/dev/video0}"
declare -g CFG_WEBCAM_WH="${CFG_WEBCAM_WH:-320:240}"
declare -g CFG_WEBCAM_XY="${CFG_WEBCAM_XY:-}"
declare -g CFG_MODE="${CFG_MODE:-auto}"
declare -g CFG_SET_XY="${CFG_SET_XY:-0,0}"
declare -g CFG_SET_INRES="${CFG_SET_INRES:-1920x1080}"
declare -g CFG_SERVER="${CFG_SERVER:-live}"
declare -g CFG_CUSTOM_URL="${CFG_CUSTOM_URL:-}"
declare -g CFG_STREAM_KEY_FILE="${CFG_STREAM_KEY_FILE:-./twitch_key}"
declare -g CFG_GLOBAL_KEY_FILE="${CFG_GLOBAL_KEY_FILE:-$HOME/.twitch_key}"
declare -g CFG_SAVE_FILE="${CFG_SAVE_FILE:-}"
declare -g CFG_SUPPRESS_OUTPUT="${CFG_SUPPRESS_OUTPUT:-false}"

# Internal state ---------------------------------------------------------------

declare -g __CFG_STREAM_KEY=""

# Functions --------------------------------------------------------------------

config_load() {
    local config_file="${1:-config/stream.conf}"
    if [[ -f "$config_file" ]]; then
        # shellcheck source=/dev/null
        source "$config_file"
    fi
    config_validate
}

config_validate() {
    # Resolution must match WxH
    if [[ ! "$CFG_OUTRES" =~ ^[0-9]+x[0-9]+$ ]]; then
        utils_die "Invalid OUTRES: '$CFG_OUTRES'. Expected format: WIDTHxHEIGHT (e.g., 1280x720)"
    fi

    # FPS must be numeric
    if [[ ! "$CFG_FPS" =~ ^[0-9]+$ ]]; then
        utils_die "Invalid FPS: '$CFG_FPS'. Must be an integer."
    fi

    # Threads must be numeric
    if [[ ! "$CFG_THREADS" =~ ^[0-9]+$ ]]; then
        utils_die "Invalid THREADS: '$CFG_THREADS'. Must be an integer."
    fi

    # Quality preset whitelist
    local valid_presets=(ultrafast superfast veryfast faster fast medium slow slower veryslow placebo)
    local valid=false
    for p in "${valid_presets[@]}"; do
        if [[ "$CFG_QUALITY" == "$p" ]]; then
            valid=true
            break
        fi
    done
    if [[ "$valid" != true ]]; then
        utils_die "Invalid QUALITY preset: '$CFG_QUALITY'. Valid: ${valid_presets[*]}"
    fi

    # Bitrate must end in k or M and start with digits
    if [[ ! "$CFG_CBR" =~ ^[0-9]+[kM]$ ]]; then
        utils_die "Invalid CBR: '$CFG_CBR'. Expected format: 3000k or 4M"
    fi

    # Audio codec whitelist
    if [[ "$CFG_AUDIO_CODEC" != "aac" && "$CFG_AUDIO_CODEC" != "libmp3lame" ]]; then
        utils_die "Invalid AUDIO_CODEC: '$CFG_AUDIO_CODEC'. Valid: aac, libmp3lame"
    fi
}

config_detect_stream_key() {
    if [[ -f "$CFG_GLOBAL_KEY_FILE" ]]; then
        __CFG_STREAM_KEY=$(tr -d '[:space:]' < "$CFG_GLOBAL_KEY_FILE")
        utils_info "Using stream key from global key file."
    elif [[ -f "$CFG_STREAM_KEY_FILE" ]]; then
        __CFG_STREAM_KEY=$(tr -d '[:space:]' < "$CFG_STREAM_KEY_FILE")
        utils_info "Using stream key from local key file."
    else
        utils_die "Stream key not found. Create $CFG_STREAM_KEY_FILE or $CFG_GLOBAL_KEY_FILE with your Twitch stream key."
    fi

    if [[ -z "$__CFG_STREAM_KEY" ]]; then
        utils_die "Stream key file exists but is empty."
    fi
}

config_get_stream_key() {
    echo "$__CFG_STREAM_KEY"
}

config_summary() {
    utils_info "Configuration Summary:"
    utils_info "  Mode:       $CFG_MODE"
    utils_info "  Output:     $CFG_OUTRES @ ${CFG_FPS}fps"
    utils_info "  Bitrate:    $CFG_CBR (preset: $CFG_QUALITY, threads: $CFG_THREADS)"
    utils_info "  Audio:      $CFG_AUDIO_CODEC @ $CFG_AUDIO_BITRATE / $CFG_AUDIO_RATE Hz"
    utils_info "  Webcam:     ${CFG_WEBCAM:-(disabled)}"
    utils_info "  Server:     $CFG_SERVER"
    if [[ -n "$CFG_SAVE_FILE" ]]; then
        utils_info "  Target:     FILE ($CFG_SAVE_FILE)"
    else
        utils_info "  Target:     Twitch RTMP"
    fi
}
