#!/bin/bash

freq=99
command_key=""

usage() {
    echo "Usage: cmd_perf.sh [-F|--freq HZ] [command_key]"
    echo "Omit command_key to list available commands. Default frequency: 99 Hz."
}

fail() {
    echo "[ERROR] $*" >&2
    exit 1
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        -F|--freq)
            [ -n "${2:-}" ] || fail "Missing value for $1"
            freq=$2
            shift 2
            ;;
        -h|--help) usage; exit 0 ;;
        -*) fail "Unknown option: $1" ;;
        *)
            [ -z "$command_key" ] || fail "Only one command key is allowed"
            command_key=$1
            shift
            ;;
    esac
done

[[ "$freq" =~ ^[0-9]+$ && "$freq" =~ [1-9] ]] || fail "freq must be a positive integer"

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
config_file="$script_dir/commands.conf"
[ -r "$config_file" ] || fail "Cannot read command configuration: $config_file"
declare -A cmd_map
while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue
    [[ "$line" == *=* ]] || fail "Expected KEY=COMMAND: $line"
    key=${line%%=*}
    [[ "$key" =~ ^[a-zA-Z0-9_]+$ ]] || fail "Invalid command key: $key"
    cmd_map["$key"]=${line#*=}
done < "$config_file"

if [ -z "$command_key" ]; then
    usage
    echo "Available commands:"
    for key in "${!cmd_map[@]}"; do
        printf '  %s: %s\n' "$key" "${cmd_map[$key]}"
    done
    exit 0
fi

cmdline=${cmd_map[$command_key]}
[ -n "$cmdline" ] || fail "Unknown command key: $command_key"

DIR_PATH=$(date '+%Y%m%d-%H%M.%6N')
mkdir -p -- "$DIR_PATH" || fail "Cannot create output directory: $DIR_PATH"
echo "[INFO] exec cmd: $cmdline (freq: $freq Hz)"
perf record -F "$freq" --call-graph dwarf \
    -o "$DIR_PATH/${command_key}.perf.data" -- bash -c "$cmdline"
