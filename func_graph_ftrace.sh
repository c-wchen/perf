#!/bin/bash

usage() {
    echo "Usage: func_graph_ftrace.sh -f|--filter <function_filter> -- <command> [args...]"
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

init_ftrace function_graph
trace_write set_graph_function "$function_filter"
set_trace_option funcgraph-irqs 0
set_trace_option function-fork
run_ftrace "$@"
