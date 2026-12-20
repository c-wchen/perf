#!/bin/bash

process_name=""
attach_time=30
freq=99

usage() {
    cat <<'EOF'
Usage: bash startup_perf.sh [options] [process_name]
  -n, --name NAME              Process name to wait for (required)
  -a, --attach_time SECONDS    Recording duration after detection (default: 30)
  -F, --freq HZ                Sampling frequency (default: 99)
  -h, --help                   Show help
EOF
}

fail() {
    echo "[ERROR] $*" >&2
    exit 1
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -n|--name)
            [ -n "${2:-}" ] || fail "Missing value for $1"
            process_name=$2
            shift 2
            ;;
        -a|--attach_time|--attach-time)
            [ -n "${2:-}" ] || fail "Missing value for $1"
            attach_time=$2
            shift 2
            ;;
        -F|--freq)
            [ -n "${2:-}" ] || fail "Missing value for $1"
            freq=$2
            shift 2
            ;;
        -h|--help) usage; exit 0 ;;
        -*) fail "Unknown option: $1" ;;
        *)
            [ -z "$process_name" ] || fail "Only one process name is allowed"
            process_name=$1
            shift
            ;;
    esac
done

[ -n "$process_name" ] || { usage; exit 1; }
[[ "$attach_time" =~ ^[0-9]+$ && "$attach_time" =~ [1-9] ]] || fail "attach_time must be a positive integer"
[[ "$freq" =~ ^[0-9]+$ && "$freq" =~ [1-9] ]] || fail "freq must be a positive integer"
command -v pgrep >/dev/null 2>&1 || fail "pgrep is not installed or not in PATH"
command -v perf >/dev/null 2>&1 || fail "perf is not installed or not in PATH"

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# Escape regex characters so pgrep matches the literal process name.
name_pattern=$(printf '%s' "$process_name" | sed 's/[][\\.^$*+?(){}|]/\\&/g')
echo "[INFO] Waiting for process: $process_name (Ctrl+C to stop)"
while true; do
    pid=$(pgrep -n -x -- "$name_pattern")
    status=$?
    if [ "$status" -eq 0 ]; then
        echo "[INFO] Found $process_name, pid: $pid"
        exec bash "$script_dir/attach_perf.sh" --pid "$pid" \
            --attach_time "$attach_time" --freq "$freq" --is_thread false
    fi
    [ "$status" -eq 1 ] || fail "pgrep failed"
    sleep 0.1
done
