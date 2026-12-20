#!/bin/bash

attach_time=30
custom_pid=""
is_thread=false
freq=99

usage() {
    cat <<'EOF'
Usage: attach_perf.sh [options] [pid]
  -p, --pid PID                 Omit to record the entire system
  -a, --attach_time SECONDS     Recording duration (default: 30)
  -t, --is_thread true|false    With PID: thread or process (default: false)
  -F, --freq HZ                Sampling frequency (default: 99)
  -h, --help                    Show help
EOF
}

fail() {
    echo "[ERROR] $*" >&2
    exit 1
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -p|--pid)
            [ -n "${2:-}" ] || fail "Missing value for $1"
            custom_pid=$2
            shift 2
            ;;
        -a|--attach_time|--attach-time)
            [ -n "${2:-}" ] || fail "Missing value for $1"
            attach_time=$2
            shift 2
            ;;
        -t|--is_thread|--is-thread)
            [ -n "${2:-}" ] || fail "Missing value for $1"
            is_thread=$2
            shift 2
            ;;
        -F|--freq)
            [ -n "${2:-}" ] || fail "Missing value for $1"
            freq=$2
            shift 2
            ;;
        -h|--help) usage; exit 0 ;;
        -*) fail "Unknown option: $1" ;;
        *) custom_pid=$1; shift ;;
    esac
done

[[ "$attach_time" =~ ^[0-9]+$ && "$attach_time" =~ [1-9] ]] || fail "attach_time must be a positive integer"
[[ "$freq" =~ ^[0-9]+$ && "$freq" =~ [1-9] ]] || fail "freq must be a positive integer"
[[ "$is_thread" == true || "$is_thread" == false ]] || fail "is_thread must be true or false"

# Without a PID, record the entire system.
proc_name=system
perf_args=(-a)
if [ -n "$custom_pid" ]; then
    [[ "$custom_pid" =~ ^[0-9]+$ && "$custom_pid" =~ [1-9] ]] || fail "pid must be a positive integer"
    proc_name=$(cat "/proc/$custom_pid/comm") || fail "Cannot read process name for PID $custom_pid"
    proc_name=${proc_name//\//_}

    if [ "$is_thread" = true ]; then
        perf_args=(-t "$custom_pid")
    else
        perf_args=(-p "$custom_pid")
    fi
fi

DIR_PATH=$(date '+%Y%m%d-%H%M.%6N')
mkdir -p -- "$DIR_PATH" || fail "Cannot create output directory: $DIR_PATH"
echo "[INFO] $DIR_PATH/${proc_name}.perf.data attach_time: $attach_time is_thread: $is_thread freq: $freq Hz"
perf record -F "$freq" --call-graph dwarf -o "$DIR_PATH/${proc_name}.perf.data" \
    "${perf_args[@]}" sleep "$attach_time"
