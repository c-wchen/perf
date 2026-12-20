#!/bin/bash

usage() {
    echo "Usage: func_ftrace.sh -f|--filter <function_filter> -- <command> [args...]"
}

function_filter=""
command_separator=false
while [ "$#" -gt 0 ]; do
    case "$1" in
        -f|--filter)
            [ -n "${2:-}" ] || { echo "Missing value for $1" >&2; exit 1; }
            function_filter=$2
            shift 2
            ;;
        -h|--help) usage; exit 0 ;;
        --) command_separator=true; shift; break ;;
        *) usage >&2; exit 1 ;;
    esac
done

[ "$command_separator" = true ] && [ "$#" -gt 0 ] && [ -n "$function_filter" ] || { usage >&2; exit 1; }

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source "$script_dir/ftrace_common.sh" || exit 1

init_ftrace
trace_write set_ftrace_filter "$function_filter"
set_trace_option func_stack_trace
set_trace_option function-fork
run_ftrace "$@"
