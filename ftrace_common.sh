#!/bin/bash
# Shared lifecycle for the ftrace command wrappers.

fail() {
    echo "[ERROR] $*" >&2
    exit 1
}

trace_write() {
    printf '%s\n' "$2" > "$trace_dir/$1" || fail "Cannot configure $1"
}

cleanup_ftrace() {
    local status=$?
    trap - EXIT
    trap '' INT TERM
    if [ -n "$trace_dir" ]; then
        echo 0 > "$trace_dir/tracing_on" || status=1
        if [ "$trace_started" = true ]; then
            echo "[INFO] Tracing stopped; writing trace to stdout" >&2
            cat "$trace_dir/trace" || status=1
        fi
        if rmdir -- "$trace_dir"; then
            echo "[INFO] Tracing instance removed: $trace_dir" >&2
        else
            echo "[ERROR] Cannot remove tracing instance: $trace_dir" >&2
            status=1
        fi
    fi
    exit "$status"
}

stop_ftrace() {
    local status=$1
    if [ -n "$command_pid" ]; then
        kill -TERM "$command_pid" 2>/dev/null
        wait "$command_pid" 2>/dev/null
    fi
    exit "$status"
}

init_ftrace() {
    local tracefs instance
    trace_dir=""
    trace_started=false
    command_pid=""
    trap cleanup_ftrace EXIT
    trap 'stop_ftrace 130' INT
    trap 'stop_ftrace 143' TERM

    tracefs=$(awk '$3 == "tracefs" {print $2; exit}' /proc/mounts)
    if [ -z "$tracefs" ]; then
        for tracefs in /sys/kernel/tracing /sys/kernel/debug/tracing; do
            [ -d "$tracefs/instances" ] && break
        done
    fi
    [ -d "$tracefs/instances" ] || fail "tracefs instances unavailable; check kernel support and mount tracefs first"

    instance="$tracefs/instances/perf-tool-$$"
    mkdir -- "$instance" || fail "Cannot create tracing instance; check permissions"
    trace_dir=$instance
    [ -f "$trace_dir/current_tracer" ] || fail "Kernel does not support the requested tracer in instances"
    trace_write tracing_on 0
    trace_write current_tracer "${1:-function}"
}

set_trace_option() {
    if [ -f "$trace_dir/options/$1" ]; then
        trace_write "options/$1" "${2:-1}"
    fi
}

run_ftrace() {
    echo "[INFO] Starting trace: $trace_dir" >&2
    printf '[INFO] Command:' >&2
    printf ' %q' "$@" >&2
    printf '\n' >&2
    trace_started=true
    (
        trap - EXIT INT TERM
        trace_write set_ftrace_pid "$BASHPID"
        trace_write set_event_pid "$BASHPID"
        trace_write tracing_on 1
        exec "$@"
    ) <&0 &
    command_pid=$!
    wait "$command_pid"
}
