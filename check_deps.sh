#!/bin/bash
# Read-only checks; no installation, sysctl changes, or recording.
mode=${1:-capture}
case "$mode" in
    capture|render|ftrace|all) ;;
    *) echo "Usage: bash check_deps.sh [capture|render|ftrace|all]"; exit 1 ;;
esac

missing=0
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
check_commands() {
    local cmd
    for cmd in "$@"; do
        if command -v "$cmd" >/dev/null 2>&1; then
            echo "[OK] $cmd"
        else
            echo "[MISSING] $cmd"
            missing=1
        fi
    done
}
check_file() {
    if [ -r "$script_dir/$1" ]; then
        echo "[OK] $1"
    else
        echo "[MISSING] $1"
        missing=1
    fi
}

if [ "$(uname -s)" != Linux ]; then
    echo "[ERROR] Run this check on the target Linux host"
    exit 1
fi
if [ "${BASH_VERSINFO[0]}" -lt 4 ]; then
    echo "[MISSING] Bash >= 4 (required by commands.conf loader)"
    missing=1
fi
echo "[INFO] Kernel: $(uname -r), architecture: $(uname -m), mode: $mode"

if [[ "$mode" == capture || "$mode" == render || "$mode" == all ]]; then
    check_commands perf
    if command -v perf >/dev/null 2>&1; then
        perf version || missing=1
        echo "[INFO] perf build features (check DWARF/libunwind/libdw support):"
        perf version --build-options || echo "[WARN] Cannot query perf build options"
    fi
fi

if [[ "$mode" == capture || "$mode" == all ]]; then
    check_commands date mkdir cat sleep pgrep sed
    check_file commands.conf
    timestamp=$(date '+%Y%m%d-%H%M.%6N')
    [[ "$timestamp" =~ ^[0-9]{8}-[0-9]{4}\.[0-9]{6}$ ]] || {
        echo "[MISSING] date with %6N support (GNU coreutils)"
        missing=1
    }
    if [ -r /proc/sys/kernel/perf_event_paranoid ]; then
        echo "[INFO] perf_event_paranoid=$(cat /proc/sys/kernel/perf_event_paranoid), uid=$EUID"
    else
        echo "[WARN] perf_events interface not visible in /proc"
    fi
    command -v uuidgen >/dev/null 2>&1 || echo "[WARN] uuidgen missing; required only by the file-write dd preset"
    echo "[INFO] Presets additionally require their commands, target directories, and devices"
fi

if [[ "$mode" == render || "$mode" == ftrace || "$mode" == all ]]; then
    check_commands perl
    check_file FlameGraph/flamegraph.pl
    if command -v perl >/dev/null 2>&1; then
        perl -c "$script_dir/FlameGraph/flamegraph.pl" || missing=1
    fi
fi

if [[ "$mode" == render || "$mode" == all ]]; then
    check_commands find basename rm
    check_file FlameGraph/stackcollapse-perf.pl
    if command -v perl >/dev/null 2>&1; then
        perl -c "$script_dir/FlameGraph/stackcollapse-perf.pl" || missing=1
    fi
    echo "[INFO] gen_html.sh requires perf script --no-inline and DWARF unwinding support"
fi

if [[ "$mode" == ftrace || "$mode" == all ]]; then
    check_commands trace-cmd python3 mount awk head mktemp du cut wc rm sleep cat date mkdir rmdir
    check_file fg2folded.py
    if command -v python3 >/dev/null 2>&1; then
        python3 -c 'import sys; assert sys.version_info >= (3, 6), "Python >= 3.6 required"' || missing=1
    fi
    if [ -r /sys/kernel/tracing/available_tracers ]; then
        echo "[INFO] Available tracers: $(cat /sys/kernel/tracing/available_tracers)"
    elif [ -r /sys/kernel/debug/tracing/available_tracers ]; then
        echo "[INFO] Available tracers: $(cat /sys/kernel/debug/tracing/available_tracers)"
    else
        echo "[WARN] tracefs not accessible; check mount, kernel support, and permissions"
    fi
fi

if [ "$missing" -ne 0 ]; then
    echo "[ERROR] Missing dependencies or failed checks; see DEPENDENCIES.md"
    exit 1
fi
echo "[OK] Dependency checks passed; recording permissions, PMU, and stack quality still need a target-host smoke test"
