#!/bin/bash
#
# lib/audio.sh — Audio backend abstraction
# Contract: Source-safe. Call audio_build_input() to populate FFMPEG_AUDIO_INPUT array.
#

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "[FATAL] audio.sh must be sourced, not executed directly." >&2
    exit 1
fi

# Audio input array for ffmpeg (populated by audio_build_input)
declare -a FFMPEG_AUDIO_INPUT=()

# Backend registry ----------------------------------------------------------------

audio_backend_pulse() {
    if command -v pactl >/dev/null 2>&1 && utils_is_process_running pulseaudio; then
        echo "pulse"
        return 0
    fi
    # PipeWire exposes PulseAudio compatibility
    if command -v pw-cli >/dev/null 2>&1 && utils_is_process_running pipewire; then
        echo "pulse"
        return 0
    fi
    return 1
}

audio_backend_alsa() {
    if [[ -e /proc/asound/cards ]]; then
        echo "alsa"
        return 0
    fi
    return 1
}

# Main API ------------------------------------------------------------------------

# Detects the active audio backend and builds FFMPEG_AUDIO_INPUT.
# If audio is disabled or unavailable, FFMPEG_AUDIO_INPUT remains empty.
audio_build_input() {
    local explicit_device="${1:-}"
    FFMPEG_AUDIO_INPUT=()

    if [[ "$explicit_device" == "none" ]]; then
        utils_info "Audio capture disabled by user."
        return
    fi

    local backend=""
    if [[ -n "$explicit_device" ]]; then
        backend="$explicit_device"
        utils_info "Using explicit audio device: $backend"
    else
        backend=$(audio_backend_pulse)
        if [[ -z "$backend" ]]; then
            backend=$(audio_backend_alsa)
        fi
        if [[ -n "$backend" ]]; then
            utils_info "Auto-detected audio backend: $backend"
        fi
    fi

    if [[ -z "$backend" ]]; then
        utils_warn "No audio backend detected. Streaming without audio."
        return
    fi

    case "$backend" in
        pulse)
            FFMPEG_AUDIO_INPUT=(-f pulse -i default)
            ;;
        alsa)
            FFMPEG_AUDIO_INPUT=(-f alsa -i default)
            ;;
        *)
            FFMPEG_AUDIO_INPUT=(-f "$backend" -i default)
            ;;
    esac
}
