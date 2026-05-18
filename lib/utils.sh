#!/bin/bash
#
# lib/utils.sh — Shared utilities and guards
# Contract: Source-safe. No side effects on load.
#

# Ensure this file is sourced, not executed
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    echo "[FATAL] utils.sh must be sourced, not executed directly." >&2
    exit 1
fi

# Logging ----------------------------------------------------------------------

__utils_log() {
    local level="$1"
    shift
    echo "[${level}] $*" >&2
}

utils_info()  { __utils_log "INFO" "$@"; }
utils_warn()  { __utils_log "WARN" "$@"; }
utils_error() { __utils_log "ERROR" "$@"; }

utils_die() {
    utils_error "$@"
    exit 1
}

# Guards -----------------------------------------------------------------------

utils_require_cmd() {
    local cmd="$1"
    local purpose="${2:-$cmd}"
    if ! command -v "$cmd" >/dev/null 2>&1; then
        utils_die "Missing required command: $cmd ($purpose). Please install it."
    fi
}

utils_require_file() {
    local file="$1"
    local purpose="${2:-file}"
    if [[ ! -f "$file" ]]; then
        utils_die "Missing required $purpose: $file"
    fi
}

utils_require_chardev() {
    local dev="$1"
    local purpose="${2:-device}"
    if [[ ! -c "$dev" ]]; then
        utils_die "Missing required char device $purpose: $dev"
    fi
}

# Process / Environment --------------------------------------------------------

utils_is_process_running() {
    local name="$1"
    pgrep -x "$name" >/dev/null 2>&1
}

utils_ensure_display() {
    if [[ -z "${DISPLAY:-}" ]]; then
        utils_warn "DISPLAY is not set. Attempting :0.0 fallback."
        export DISPLAY=:0.0
    fi
}

# Math / Strings ---------------------------------------------------------------

utils_gop_from_fps() {
    local fps="$1"
    echo "$(( fps * 2 ))"
}

utils_buffer_from_bitrate() {
    local bitrate="$1"
    # Accepts forms like 3000k, 4M
    local numeric
    numeric=$(echo "$bitrate" | sed -E 's/[^0-9]//g')
    local unit
    unit=$(echo "$bitrate" | sed -E 's/[0-9]//g')
    if [[ -z "$unit" ]]; then
        unit="k"
    fi
    echo "$(( numeric * 2 ))${unit}"
}
