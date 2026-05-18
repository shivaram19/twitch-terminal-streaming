#!/bin/bash
#
# lib/stream.sh — FFmpeg command builder and execution
# Contract: Source-safe.
#

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "[FATAL] stream.sh must be sourced, not executed directly." >&2
    exit 1
fi

# Builds and executes the ffmpeg command.
# All arguments are passed explicitly to avoid hidden global dependencies.
stream_run() {
    local ffmpeg_path="$1"
    local mode="$2"
    local inres="$3"
    local topxy="$4"
    local fps="$5"
    local outres="$6"
    local quality="$7"
    local cbr="$8"
    local threads="$9"
    local audio_rate="${10}"
    local audio_codec="${11}"
    local audio_bitrate="${12}"
    local webcam="${13}"
    local webcam_wh="${14}"
    local server="${15}"
    local stream_key="${16}"
    local save_file="${17}"
    local suppress_output="${18}"
    local webcam_filter="${19}"
    shift 19
    local -a audio_input=("$@")

    local gop gopmin bufsize tune output_url
    gop=$(utils_gop_from_fps "$fps")
    gopmin="$fps"
    bufsize=$(utils_buffer_from_bitrate "$cbr")
    tune=$(video_get_tune "$mode")

    # Determine output target
    if [[ -n "$save_file" ]]; then
        output_url="$save_file"
        utils_info "Saving to file: $save_file"
        if [[ -f "$save_file" ]]; then
            local i=0 backup
            while true; do
                backup="OLD_${i}_${save_file}"
                if [[ ! -f "$backup" ]]; then
                    mv "$save_file" "$backup"
                    utils_info "Renamed existing file to $backup"
                    break
                fi
                ((i++)) || true
            done
        fi
    elif [[ "$server" == *":"* ]] || [[ "$server" == *"/"* ]]; then
        # Custom RTMP URL provided directly in server field
        output_url="${server}/${stream_key}"
        utils_info "Streaming to custom RTMP endpoint..."
    else
        output_url="rtmp://${server}.twitch.tv/app/${stream_key}"
        utils_info "Streaming to Twitch ingest..."
    fi

    local -a cmd=()
    cmd+=("$ffmpeg_path")
    cmd+=(-hide_banner)
    [[ "$suppress_output" == "true" ]] && cmd+=(-loglevel error)

    # Video input: x11grab
    cmd+=(-f x11grab -framerate "$fps" -s "$inres" -i ":0.0+${topxy}")

    # Webcam input (if enabled)
    if [[ -n "$webcam" ]]; then
        cmd+=(-f v4l2 -video_size "$webcam_wh" -i "$webcam")
    fi

    # Audio input
    if [[ ${#audio_input[@]} -gt 0 ]]; then
        cmd+=("${audio_input[@]}")
    fi

    # Output format and video encoding
    cmd+=(-f flv)
    cmd+=(-c:v libx264)
    cmd+=(-preset "$quality")
    cmd+=(-tune "$tune")
    cmd+=(-pix_fmt yuv420p)
    cmd+=(-s "$outres")
    cmd+=(-r "$fps")
    cmd+=(-g "$gop")
    cmd+=(-keyint_min "$gopmin")
    cmd+=(-b:v "$cbr")
    cmd+=(-maxrate "$cbr")
    cmd+=(-bufsize "$bufsize")
    cmd+=(-threads "$threads")

    # Webcam overlay filter + stream mapping
    if [[ -n "$webcam_filter" ]]; then
        cmd+=(-filter_complex "$webcam_filter")
        cmd+=(-map "[outv]")
        if [[ ${#audio_input[@]} -gt 0 ]]; then
            # With webcam: 0=x11, 1=webcam, 2=audio
            cmd+=(-map "2:a")
        fi
    fi

    # Audio encoding
    if [[ ${#audio_input[@]} -gt 0 ]]; then
        cmd+=(-c:a "$audio_codec")
        cmd+=(-b:a "$audio_bitrate")
        cmd+=(-ar "$audio_rate")
        cmd+=(-ac 2)
    fi

    cmd+=("$output_url")

    utils_info "Starting ffmpeg..."
    if [[ "$suppress_output" != "true" ]]; then
        utils_info "Command: ${cmd[*]}"
    fi

    local ret=0
    "${cmd[@]}" || ret=$?

    if [[ $ret -ne 0 ]]; then
        utils_warn "ffmpeg exited with code $ret"
    fi
    return $ret
}
