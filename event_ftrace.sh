#!/bin/bash

usage() {
    echo "Usage: event_ftrace.sh -- <command> [args...]"
}

command_separator=false
while [ "$#" -gt 0 ]; do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --) command_separator=true; shift; break ;;
        *) usage >&2; exit 1 ;;
    esac
done

[ "$command_separator" = true ] && [ "$#" -gt 0 ] || { usage >&2; exit 1; }

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/ftrace_common.sh" || exit 1

init_ftrace
trace_write events/enable 1
set_trace_option event-fork
set_trace_option function-fork
run_ftrace "$@"
