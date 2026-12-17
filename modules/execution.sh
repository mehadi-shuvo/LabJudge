#!/usr/bin/env bash
set -euo pipefail

declare -gA COMPILED_BINARIES=()
declare -gA QUESTION_CONFIG=()
declare -g COMPILE_STATUS='' COMPILE_OUTPUT='' COMPILE_ERROR='' COMPILED_BINARY=''
declare -g SHELL_SUBMISSION=''
declare -g EXECUTION_STATUS='' EXECUTION_STDOUT='' EXECUTION_STDERR='' EXECUTION_EXIT_CODE='' EXECUTION_OUTPUT_DIR='' EXECUTION_DURATION_MS=''

execution_error() {
    printf 'Error: %s\n' "$*" >&2
}

execution_timeout() {
    local value=${QUESTION_CONFIG[TIME_LIMIT]:-2}

    [[ "$value" =~ ^[1-9][0-9]*$ ]] && printf '%ss' "$value" || printf '2s'
}

execution_memory_kb() {
    local value=${QUESTION_CONFIG[MEMORY_LIMIT_MB]:-128}

    [[ "$value" =~ ^[1-9][0-9]*$ ]] && printf '%s' "$((10#$value * 1024))" || printf '131072'
}

compile_submission() {
    local source=${1:-} build_dir=${2:-${TMPDIR:-/tmp}/labjudge-build-$$}
    local filename extension compiler output binary error_file rc standard
    COMPILE_STATUS=''; COMPILE_OUTPUT=''; COMPILE_ERROR=''; COMPILED_BINARY=''
    [[ -f "$source" && -r "$source" ]] || { execution_error "source file missing or unreadable: $source"; COMPILE_STATUS='MISSING_SOURCE'; return 1; }
    filename=${source##*/}; extension=${filename##*.}
    case "$extension" in c) compiler=gcc; standard=c11;; cpp) compiler=g++; standard=c++17;; *) execution_error "cannot compile unsupported source type: $filename"; COMPILE_STATUS='UNSUPPORTED'; return 1;; esac
    mkdir -p "$build_dir" || { execution_error "cannot create build directory: $build_dir"; COMPILE_STATUS='BUILD_ERROR'; return 1; }
    output=${filename%.*}; output=${output//[^[:alnum:]_.]/_}
    binary="$build_dir/$output"; error_file="$build_dir/$output.compile.err"
    set +e
    timeout 10s "$compiler" "-std=$standard" -O2 "$source" -o "$binary" > /dev/null 2> "$error_file"
    rc=$?
    set -e
    if (( rc == 0 )); then COMPILE_STATUS='SUCCESS'; COMPILE_ERROR=''; COMPILED_BINARY="$binary"; COMPILED_BINARIES["$source"]="$binary"; return 0; fi
    COMPILE_ERROR="$error_file"; COMPILE_STATUS=$([[ $rc -eq 124 ]] && printf 'TIMEOUT' || printf 'FAILURE'); return 1
}

prepare_shell_submission() {
    local source=${1:-}; SHELL_SUBMISSION=''
    [[ -f "$source" && -r "$source" ]] || { execution_error "shell submission missing or unreadable: $source"; return 1; }
    [[ "${source##*.}" == sh ]] || { execution_error "not a shell submission: $source"; return 1; }
    bash -n "$source" || { execution_error "invalid shell syntax: $source"; return 1; }
    SHELL_SUBMISSION="$source"
}

execute_submission() {
    local source=${1:-} input_file=${2:-} output_dir=${3:-${TMPDIR:-/tmp}/labjudge-run-$$}
    local -a command=(); local binary rc memory_kb timeout_value start_ns end_ns
    EXECUTION_STATUS=''; EXECUTION_STDOUT=''; EXECUTION_STDERR=''; EXECUTION_EXIT_CODE=''; EXECUTION_OUTPUT_DIR=''; EXECUTION_DURATION_MS=''
    [[ -f "$input_file" && -r "$input_file" ]] || { execution_error "input file missing or unreadable: $input_file"; EXECUTION_STATUS='MISSING_INPUT'; return 1; }
    mkdir -p "$output_dir" || { execution_error "cannot create execution directory: $output_dir"; EXECUTION_STATUS='OUTPUT_ERROR'; return 1; }
    EXECUTION_STDOUT="$output_dir/stdout.txt"; EXECUTION_STDERR="$output_dir/stderr.txt"; EXECUTION_OUTPUT_DIR="$output_dir"
    case "${source##*.}" in
        c|cpp) binary=${COMPILED_BINARIES[$source]:-}; [[ -n "$binary" && -x "$binary" ]] || { execution_error "submission has not been compiled successfully: $source"; EXECUTION_STATUS='NOT_COMPILED'; return 1; }; command=("$binary");;
        sh) [[ "$SHELL_SUBMISSION" == "$source" ]] || { prepare_shell_submission "$source" || { EXECUTION_STATUS='INVALID_SHELL'; return 1; }; }; command=(bash "$source");;
        *) execution_error "unsupported submission type: $source"; EXECUTION_STATUS='UNSUPPORTED'; return 1;;
    esac
    timeout_value=$(execution_timeout); memory_kb=$(execution_memory_kb)
    start_ns=$(date +%s%N)
    set +e
    timeout --signal=TERM --kill-after=1s "$timeout_value" bash -c 'ulimit -v "$1"; shift; exec "$@"' -- "$memory_kb" "${command[@]}" < "$input_file" > "$EXECUTION_STDOUT" 2> "$EXECUTION_STDERR"
    rc=$?
    set -e
    end_ns=$(date +%s%N)
    if [[ "$start_ns" =~ ^[0-9]+$ && "$end_ns" =~ ^[0-9]+$ && $end_ns -ge $start_ns ]]; then
        EXECUTION_DURATION_MS=$(( (end_ns - start_ns) / 1000000 ))
    fi
    EXECUTION_EXIT_CODE=$rc
    if (( rc == 124 || rc == 137 )); then EXECUTION_STATUS='TIMEOUT'; return 1; fi
    if (( rc == 0 )); then EXECUTION_STATUS='SUCCESS'; return 0; fi
    EXECUTION_STATUS='NONZERO_EXIT'; return 1
}

cleanup_execution_artifacts() {
    local directory=${1:-}
    [[ -n "$directory" && "$directory" != / && -d "$directory" ]] || { execution_error 'refusing unsafe cleanup target'; return 1; }
    rm -rf -- "$directory"
}
