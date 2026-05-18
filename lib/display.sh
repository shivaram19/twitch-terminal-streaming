#!/bin/bash
#
# lib/display.sh — Display geometry detection
# Contract: Source-safe. Exposes display_detect_geometry() which echoes "WxH+X,Y".
#

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "[FATAL] display.sh must be sourced, not executed directly." >&2
    exit 1
fi

# Detector registry: each function returns geometry string or empty on failure.
# Order matters: preferred detectors first.

declare -a _DISPLAY_DETECTORS=(
    "display_detect_xrandr"
    "display_detect_xdpyinfo"
    "display_detect_xwininfo_root"
)

display_detect_xrandr() {
    if ! command -v xrandr >/dev/null 2>&1; then
        return 1
    fi
    local out
    out=$(xrandr 2>/dev/null | awk '/\*/ {print $1; exit}')
    if [[ -n "$out" ]]; then
        echo "${out}+0,0"
        return 0
    fi
    return 1
}

display_detect_xdpyinfo() {
    if ! command -v xdpyinfo >/dev/null 2>&1; then
        return 1
    fi
    local out
    out=$(xdpyinfo 2>/dev/null | awk '/dimensions:/ {print $2}')
    if [[ -n "$out" ]]; then
        echo "${out}+0,0"
        return 0
    fi
    return 1
}

display_detect_xwininfo_root() {
    if ! command -v xwininfo >/dev/null 2>&1; then
        return 1
    fi
    local out
    out=$(xwininfo -root 2>/dev/null | awk '/geometry/ {print $2}' | sed 's/+[0-9]*//g')
    if [[ -n "$out" ]]; then
        echo "${out}+0,0"
        return 0
    fi
    return 1
}

display_get_window_geometry() {
    if ! command -v xwininfo >/dev/null 2>&1; then
        utils_warn "xwininfo not available. Falling back to fullscreen."
        return 1
    fi
    utils_info "Click on the window you want to capture..."
    local tmpfile
    tmpfile=$(mktemp /tmp/twitch_stream_geo.XXXXXX)
    if ! xwininfo -stats > "$tmpfile" 2>/dev/null; then
        rm -f "$tmpfile"
        return 1
    fi
    local x y w h
    x=$(awk 'NR==8 {print $4}' "$tmpfile")
    y=$(awk 'NR==9 {print $4}' "$tmpfile")
    w=$(awk 'NR==12 {print $2}' "$tmpfile")
    h=$(awk 'NR==13 {print $2}' "$tmpfile")
    rm -f "$tmpfile"
    echo "${w}x${h}+${x},${y}"
}

# Main API ----------------------------------------------------------------------

# Echoes geometry in format "WxH+X,Y" or returns 1 on failure.
display_detect_geometry() {
    local mode="${1:-auto}"
    local custom_xy="${2:-0,0}"
    local custom_inres="${3:-1920x1080}"

    case "$mode" in
        fullscreen|terminal)
            for detector in "${_DISPLAY_DETECTORS[@]}"; do
                local geo
                geo=$($detector)
                if [[ -n "$geo" ]]; then
                    echo "$geo"
                    return 0
                fi
            done
            utils_warn "Could not auto-detect screen resolution. Using fallback ${custom_inres}+0,0."
            echo "${custom_inres}+0,0"
            ;;
        coords)
            echo "${custom_inres}+${custom_xy}"
            ;;
        auto|window|*)
            local geo
            geo=$(display_get_window_geometry)
            if [[ -n "$geo" ]]; then
                echo "$geo"
                return 0
            fi
            # Fallback to fullscreen if window selection fails
            display_detect_geometry "fullscreen" "$custom_xy" "$custom_inres"
            ;;
    esac
}
