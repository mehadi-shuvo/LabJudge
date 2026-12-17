#!/usr/bin/env bash
set -euo pipefail

declare -gA QUESTION_CONFIG=()
declare -g SELECTED_QUESTION=''

question_error() {
    printf 'Error: %s\n' "$*" >&2
}

list_questions() {
    local exam_dir=${1:-} question found=0
    [[ -d "$exam_dir" ]] || { question_error "examination directory not found: $exam_dir"; return 1; }
    for question in "$exam_dir"/QuestionsNo-*; do
        [[ -d "$question" ]] || continue
        printf '%s\n' "$(basename "$question")"
        found=1
    done
    (( found )) || { question_error 'no question directories found'; return 1; }
}

select_question() {
    local exam_dir=${1:-} choice question
    local -a questions=()
    [[ -d "$exam_dir" ]] || { question_error "examination directory not found: $exam_dir"; return 1; }
    for question in "$exam_dir"/QuestionsNo-*; do
        [[ -d "$question" ]] && questions+=("$question")
    done
    ((${#questions[@]})) || { question_error 'no question directories found'; return 1; }
    printf '%s\n' 'Available questions:'
    local i
    for i in "${!questions[@]}"; do printf '%d) %s\n' "$((i + 1))" "$(basename "${questions[$i]}")"; done
    read -r -p 'Select question: ' choice || { question_error 'could not read selection'; return 1; }
    [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#questions[@]} )) || { question_error 'invalid question selection'; return 1; }
    SELECTED_QUESTION=${questions[$((choice - 1))]}
    printf '%s\n' "$SELECTED_QUESTION"
}

load_question_config() {
    local config_file=${1:-} line key value line_number=0
    [[ -f "$config_file" && -r "$config_file" ]] || { question_error "configuration file missing or unreadable: $config_file"; return 1; }
    QUESTION_CONFIG=()
    while IFS= read -r line || [[ -n "$line" ]]; do
        ((line_number += 1))
        [[ "$line" =~ ^[[:space:]]*$ || "$line" =~ ^[[:space:]]*# ]] && continue
        [[ "$line" =~ ^[[:space:]]*([A-Z_]+)[[:space:]]*=[[:space:]]*(.*)$ ]] || { question_error "invalid syntax at line $line_number"; return 1; }
        key=${BASH_REMATCH[1]}; value=${BASH_REMATCH[2]}
        case "$key" in
            QUESTION_ID|QUESTION_TITLE|QUESTION_DESCRIPTION|ALLOWED_LANGUAGES|TOTAL_MARKS|COMPILE_MARKS|TEST_CASES|TIME_LIMIT|MEMORY_LIMIT_MB|TEST_CASE_MARKS) ;;
            *) question_error "unknown configuration key: $key"; return 1 ;;
        esac
        [[ -v "QUESTION_CONFIG[$key]" ]] && { question_error "duplicate configuration key: $key"; return 1; }
        value="${value#"${value%%[![:space:]]*}"}"; value="${value%"${value##*[![:space:]]}"}"
        if [[ "$value" =~ ^\"(.*)\"$ ]]; then
            value=${BASH_REMATCH[1]}
        elif [[ "$value" =~ ^'(.*)'$ ]]; then
            value=${BASH_REMATCH[1]}
        elif [[ "$value" == *'"'* || "$value" == *"'"* ]]; then
            question_error "invalid quoted value at line $line_number"; return 1
        fi
        QUESTION_CONFIG["$key"]=$value
    done < "$config_file"
}

validate_question_config() {
    local key value
    local -a required=(QUESTION_ID QUESTION_TITLE TOTAL_MARKS COMPILE_MARKS TEST_CASES TIME_LIMIT MEMORY_LIMIT_MB)
    for key in "${required[@]}"; do
        [[ -v "QUESTION_CONFIG[$key]" && -n "${QUESTION_CONFIG[$key]}" ]] || { question_error "missing configuration field: $key"; return 1; }
    done
    for key in QUESTION_ID TOTAL_MARKS TEST_CASES TIME_LIMIT MEMORY_LIMIT_MB; do
        value=${QUESTION_CONFIG[$key]}
        [[ "$value" =~ ^(0|[1-9][0-9]*)$ ]] || { question_error "invalid numeric value for $key"; return 1; }
        (( 10#$value > 0 )) || { question_error "$key must be greater than zero"; return 1; }
    done
    value=${QUESTION_CONFIG[COMPILE_MARKS]}
    [[ "$value" =~ ^(0|[1-9][0-9]*)$ ]] || { question_error 'invalid numeric value for COMPILE_MARKS'; return 1; }
    (( 10#$value <= 10#${QUESTION_CONFIG[TOTAL_MARKS]} )) || { question_error 'COMPILE_MARKS cannot exceed TOTAL_MARKS'; return 1; }
    [[ -n "${QUESTION_CONFIG[QUESTION_TITLE]//[[:space:]]/}" ]] || { question_error 'QUESTION_TITLE cannot be empty'; return 1; }
}

validate_testcases() {
    local question_dir=${1:-} test_dir i count
    [[ -v 'QUESTION_CONFIG[TEST_CASES]' ]] || { question_error 'configuration must be loaded before validating test cases'; return 1; }
    test_dir="$question_dir/testcases"; count=${QUESTION_CONFIG[TEST_CASES]}
    [[ -d "$test_dir" ]] || { question_error "testcases directory missing: $test_dir"; return 1; }
    for ((i=1; i<=10#$count; i++)); do
        [[ -f "$test_dir/input$i.txt" && -r "$test_dir/input$i.txt" ]] || { question_error "missing input test case: input$i.txt"; return 1; }
        [[ -f "$test_dir/output$i.txt" && -r "$test_dir/output$i.txt" ]] || { question_error "missing output test case: output$i.txt"; return 1; }
    done
}

prepare_question() {
    local question_dir=${1:-}
    load_question_config "$question_dir/config.conf" || return 1
    validate_question_config || return 1
    validate_testcases "$question_dir" || return 1
}
