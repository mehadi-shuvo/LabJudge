#!/usr/bin/env bash
set -euo pipefail

declare -ga REPORT_RESULTS=()
declare -gA SCORING_RESULT=()
declare -g RESULTS_DIRECTORY=''
declare -g REPORT_FILE=''

report_error() {
    printf 'Error: %s\n' "$*" >&2
}

initialize_results_directory() {
    local exam_name=${1:-} base_dir=${2:-${PROJECT_ROOT:-.}/Results}
    [[ -n "$exam_name" && "$exam_name" != */* ]] || { report_error 'invalid examination name'; return 1; }
    mkdir -p "$base_dir/$exam_name" || { report_error "could not create results directory: $base_dir/$exam_name"; return 1; }
    RESULTS_DIRECTORY="$base_dir/$exam_name"
}

write_csv_header() {
    local csv_file=${1:-}
    [[ -n "$csv_file" ]] || { report_error 'CSV file path is required'; return 1; }
    [[ -d "${csv_file%/*}" ]] || { report_error "results directory does not exist: ${csv_file%/*}"; return 1; }
    printf 'Student_ID,Language,Obtained_Marks,Total_Marks,Status\n' > "$csv_file"
}

csv_escape() {
    local value=${1-}
    value=${value//\"/\"\"}
    printf '"%s"' "$value"
}

report_status() {
    case "${1:-}" in
        PASSED) printf 'Accepted';; PARTIAL) printf 'Partial';; FAILED) printf 'Failed';;
        COMPILE_ERROR) printf 'Compilation_Error';; SYNTAX_ERROR) printf 'Syntax_Error';; RUNTIME_ERROR) printf 'Runtime_Error';;
        *) printf '%s' "${1:-Unknown}";;
    esac
}

report_language() {
    local source=${1:-} language=${2:-}
    case "$language" in C) printf 'C';; C++|CPP|cpp) printf 'CPP';; SH|Shell|sh) printf 'SH';; esac && return 0
    case "${source##*.}" in c) printf 'C';; cpp) printf 'CPP';; sh) printf 'SH';; *) return 1;; esac
}

report_separator() { printf '%s\n' '------------------------------------------------------------'; }
report_status_display() {
    local status=${1:-Unknown} label
    label=$(report_status "$status")
    if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
        case "$status" in
            PASSED) printf '\033[32m%s\033[0m' "$label";;
            PARTIAL) printf '\033[33m%s\033[0m' "$label";;
            *) printf '\033[31m%s\033[0m' "$label";;
        esac
    else
        printf '%s' "$label"
    fi
}

append_student_result() {
    local csv_file=${1:-} result_name=${2:-SCORING_RESULT}
    declare -p "$result_name" &>/dev/null || { report_error "result variable not found: $result_name"; return 1; }
    local -n result="$result_name"
    local language status
    [[ -n "$csv_file" && -f "$csv_file" ]] || { report_error 'CSV file is missing'; return 1; }
    for key in STUDENT_ID SOURCE_FILE LANGUAGE TOTAL_OBTAINED TOTAL_MARKS EVALUATION_STATUS; do
        [[ -v "result[$key]" && -n "${result[$key]}" ]] || { report_error "missing result field: $key"; return 1; }
    done
    language=$(report_language "${result[SOURCE_FILE]}" "${result[LANGUAGE]}") || { report_error 'unsupported result language'; return 1; }
    status=$(report_status "${result[EVALUATION_STATUS]}")
    {
        csv_escape "${result[STUDENT_ID]}"; printf ','
        csv_escape "$language"; printf ','
        csv_escape "${result[TOTAL_OBTAINED]}"; printf ','
        csv_escape "${result[TOTAL_MARKS]}"; printf ','
        csv_escape "$status"; printf '\n'
    } >> "$csv_file"
}

generate_csv_report() {
    local exam_name=${1:-} question_name=${2:-} base_dir=${3:-${PROJECT_ROOT:-.}/Results}
    local final_file temp_file result_name
    initialize_results_directory "$exam_name" "$base_dir" || return 1
    [[ "$question_name" =~ ^QuestionsNo-([0-9]+)$ || "$question_name" =~ ^Question-([0-9]+)$ ]] || { report_error "invalid question name: $question_name"; return 1; }
    final_file="$RESULTS_DIRECTORY/Question-${BASH_REMATCH[1]}.csv"
    temp_file="$RESULTS_DIRECTORY/.Question-${BASH_REMATCH[1]}.$$.tmp"
    write_csv_header "$temp_file" || return 1
    if ((${#REPORT_RESULTS[@]} > 0)); then
        for result_name in "${REPORT_RESULTS[@]}"; do append_student_result "$temp_file" "$result_name" || { rm -f -- "$temp_file"; return 1; }; done
    elif [[ -v 'SCORING_RESULT[STUDENT_ID]' ]]; then
        append_student_result "$temp_file" SCORING_RESULT || { rm -f -- "$temp_file"; return 1; }
    fi
    mv -f -- "$temp_file" "$final_file" || { report_error "could not replace report: $final_file"; rm -f -- "$temp_file"; return 1; }
    REPORT_FILE="$final_file"
}

display_evaluation_summary() {
    local result_name student_id status obtained maximum count=0 accepted=0 partial=0 failed=0 compile_errors=0 total_obtained=0 total_marks=0 max_marks=0
    for result_name in "${REPORT_RESULTS[@]}"; do
        local -n result="$result_name"
        count=$((count + 1)); obtained=${result[TOTAL_OBTAINED]:-0}; maximum=${result[TOTAL_MARKS]:-0}; status=${result[EVALUATION_STATUS]:-FAILED}
        total_obtained=$((total_obtained + obtained)); total_marks=$((total_marks + maximum)); (( maximum > max_marks )) && max_marks=$maximum
        case "$status" in PASSED) accepted=$((accepted + 1));; PARTIAL) partial=$((partial + 1));; COMPILE_ERROR|SYNTAX_ERROR) compile_errors=$((compile_errors + 1));; *) failed=$((failed + 1));; esac
    done
    local average='0.00'; (( count > 0 )) && average=$(awk -v a="$total_obtained" -v n="$count" 'BEGIN { printf "%.2f", a / n }')
    report_separator
    printf '%-18s %-10s %-12s %-12s %s\n' 'Student ID' 'Language' 'Obtained' 'Total' 'Status'
    report_separator
    for result_name in "${REPORT_RESULTS[@]}"; do
        local -n row="$result_name"
        printf '%-18s %-10s %6s       %6s       ' "${row[STUDENT_ID]:-}" "${row[LANGUAGE]:-}" "${row[TOTAL_OBTAINED]:-0}" "${row[TOTAL_MARKS]:-0}"
        report_status_display "${row[EVALUATION_STATUS]:-FAILED}"
        printf '\n'
    done
    report_separator
    printf 'Total submissions: %d\nAccepted submissions: %d\nPartial submissions: %d\nFailed submissions: %d\nCompilation errors: %d\nAverage obtained marks: %s\nMaximum available marks: %d\nTotal available marks: %d\n' "$count" "$accepted" "$partial" "$failed" "$compile_errors" "$average" "$max_marks" "$total_marks"
}
