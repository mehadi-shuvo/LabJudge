#!/usr/bin/env bash
set -euo pipefail

declare -ga TEST_CASE_WEIGHTS=()
declare -gA QUESTION_CONFIG=()
declare -gA SCORING_RESULT=()
declare -g SCORING_COMPILE_STATUS='' SCORING_COMPILE_MARKS=0 SCORING_TEST_CASE_MARKS=0
declare -g SCORING_TOTAL_OBTAINED=0 SCORING_TOTAL_MARKS=0 SCORING_PERCENTAGE='0.00' SCORING_STATUS=''

scoring_error() {
    printf 'Error: %s\n' "$*" >&2
}

validate_marking_config() {
    local key value remainder i total_cases
    local -a configured=()
    for key in TOTAL_MARKS COMPILE_MARKS TEST_CASES; do
        value=${QUESTION_CONFIG[$key]:-}
        [[ "$value" =~ ^(0|[1-9][0-9]*)$ ]] || { scoring_error "invalid or missing marking field: $key"; return 1; }
    done
    total_cases=$((10#${QUESTION_CONFIG[TEST_CASES]}))
    (( 10#${QUESTION_CONFIG[TOTAL_MARKS]} > 0 )) || { scoring_error 'TOTAL_MARKS must be greater than zero'; return 1; }
    (( 10#${QUESTION_CONFIG[COMPILE_MARKS]} <= 10#${QUESTION_CONFIG[TOTAL_MARKS]} )) || { scoring_error 'COMPILE_MARKS exceeds TOTAL_MARKS'; return 1; }
    remainder=$((10#${QUESTION_CONFIG[TOTAL_MARKS]} - 10#${QUESTION_CONFIG[COMPILE_MARKS]}))

    TEST_CASE_WEIGHTS=()
    if [[ -v 'QUESTION_CONFIG[TEST_CASE_MARKS]' ]]; then
        IFS=',' read -r -a configured <<< "${QUESTION_CONFIG[TEST_CASE_MARKS]}"
        ((${#configured[@]} == total_cases)) || { scoring_error 'TEST_CASE_MARKS count does not match TEST_CASES'; return 1; }
        for value in "${configured[@]}"; do
            value="${value#"${value%%[![:space:]]*}"}"; value="${value%"${value##*[![:space:]]}"}"
            [[ "$value" =~ ^(0|[1-9][0-9]*)$ ]] || { scoring_error 'TEST_CASE_MARKS contains a non-negative integer error'; return 1; }
            TEST_CASE_WEIGHTS+=("$value")
        done
    else
        (( total_cases > 0 && remainder % total_cases == 0 )) || { scoring_error 'TEST_CASE_MARKS is required when marks cannot be divided equally'; return 1; }
        for ((i=0; i<total_cases; i++)); do TEST_CASE_WEIGHTS+=("$((remainder / total_cases))"); done
    fi
    local sum=0
    for value in "${TEST_CASE_WEIGHTS[@]}"; do sum=$((sum + 10#$value)); done
    (( 10#${QUESTION_CONFIG[COMPILE_MARKS]} + sum == 10#${QUESTION_CONFIG[TOTAL_MARKS]} )) || { scoring_error 'compile marks plus test-case marks must equal TOTAL_MARKS'; return 1; }
}

calculate_submission_marks() {
    local case_id i status
    validate_marking_config || return 1
    SCORING_TOTAL_OBTAINED=0; SCORING_COMPILE_MARKS=0; SCORING_TEST_CASE_MARKS=0
    SCORING_TOTAL_MARKS=$((10#${QUESTION_CONFIG[TOTAL_MARKS]}))
    case "${COMPILE_STATUS:-SUCCESS}" in
        FAILURE|MISSING_SOURCE|UNSUPPORTED|TIMEOUT|BUILD_ERROR) SCORING_COMPILE_STATUS='COMPILE_ERROR' ;;
        *) SCORING_COMPILE_STATUS='SUCCESS' ;;
    esac
    for case_id in "${TEST_CASE_IDS[@]}"; do
        [[ -v "TEST_CASE_STATUS[$case_id]" ]] || { scoring_error "missing result for test case $case_id"; return 1; }
    done
    for status in "${TEST_CASE_STATUS[@]}"; do
        case "$status" in COMPILE_ERROR) SCORING_COMPILE_STATUS='COMPILE_ERROR';; INVALID_SHELL) SCORING_COMPILE_STATUS='SYNTAX_ERROR';; esac
    done
    if [[ "$SCORING_COMPILE_STATUS" == COMPILE_ERROR || "$SCORING_COMPILE_STATUS" == SYNTAX_ERROR ]]; then
        SCORING_TOTAL_OBTAINED=0
    else
        SCORING_COMPILE_MARKS=$((10#${QUESTION_CONFIG[COMPILE_MARKS]})); SCORING_TOTAL_OBTAINED=$SCORING_COMPILE_MARKS
        for i in "${!TEST_CASE_IDS[@]}"; do
            case_id=${TEST_CASE_IDS[$i]}; status=${TEST_CASE_STATUS[$case_id]}
            if [[ "$status" == PASS ]]; then SCORING_TEST_CASE_MARKS=$((SCORING_TEST_CASE_MARKS + 10#${TEST_CASE_WEIGHTS[$i]})); fi
        done
        SCORING_TOTAL_OBTAINED=$((SCORING_COMPILE_MARKS + SCORING_TEST_CASE_MARKS))
    fi
    (( SCORING_TOTAL_OBTAINED <= SCORING_TOTAL_MARKS )) || { scoring_error 'calculated marks exceed TOTAL_MARKS'; return 1; }
}

determine_evaluation_status() {
    local case_id status passed=0 failed=0 runtime=0
    if [[ "$SCORING_COMPILE_STATUS" == COMPILE_ERROR ]]; then SCORING_STATUS='COMPILE_ERROR'; return 0; fi
    if [[ "$SCORING_COMPILE_STATUS" == SYNTAX_ERROR ]]; then SCORING_STATUS='SYNTAX_ERROR'; return 0; fi
    for case_id in "${TEST_CASE_IDS[@]}"; do
        status=${TEST_CASE_STATUS[$case_id]:-MISSING}
        [[ "$status" == PASS ]] && ((passed += 1)) || ((failed += 1))
        [[ "$status" == RUNTIME_ERROR || "$status" == TIMEOUT || "$status" == EXECUTION_ERROR ]] && runtime=1
    done
    if (( passed == ${#TEST_CASE_IDS[@]} )); then SCORING_STATUS='PASSED'
    elif (( passed == 0 && runtime )); then SCORING_STATUS='RUNTIME_ERROR'
    elif (( passed == 0 )); then SCORING_STATUS='FAILED'
    else SCORING_STATUS='PARTIAL'; fi
}

calculate_percentage() {
    local obtained=${1:-$SCORING_TOTAL_OBTAINED} maximum=${2:-$SCORING_TOTAL_MARKS}
    [[ "$obtained" =~ ^[0-9]+$ && "$maximum" =~ ^[0-9]+$ ]] || { SCORING_PERCENTAGE='0.00'; return 1; }
    (( 10#$maximum > 0 )) || { SCORING_PERCENTAGE='0.00'; return 1; }
    SCORING_PERCENTAGE=$(awk -v a="$obtained" -v b="$maximum" 'BEGIN { printf "%.2f", (a / b) * 100 }')
}

prepare_scoring_result() {
    local student_id source_file language case_id passed=0 failed=0
    student_id=${1:-}; source_file=${2:-}
    calculate_submission_marks || return 1
    determine_evaluation_status
    calculate_percentage "$SCORING_TOTAL_OBTAINED" "$SCORING_TOTAL_MARKS" || return 1
    for case_id in "${TEST_CASE_IDS[@]}"; do [[ "${TEST_CASE_STATUS[$case_id]}" == PASS ]] && ((passed += 1)) || ((failed += 1)); done
    language=${source_file##*.}; [[ "$language" == cpp ]] && language='C++'; [[ "$language" == c ]] && language='C'; [[ "$language" == sh ]] && language='Shell'
    SCORING_RESULT=([STUDENT_ID]="$student_id" [SOURCE_FILE]="$source_file" [LANGUAGE]="$language" [COMPILE_STATUS]="${SCORING_COMPILE_STATUS:-SUCCESS}" [COMPILE_MARKS]="$SCORING_COMPILE_MARKS" [TEST_CASES_PASSED]="$passed" [TEST_CASES_FAILED]="$failed" [TEST_CASES_TOTAL]="${#TEST_CASE_IDS[@]}" [TEST_CASE_MARKS]="$SCORING_TEST_CASE_MARKS" [TOTAL_OBTAINED]="$SCORING_TOTAL_OBTAINED" [TOTAL_MARKS]="$SCORING_TOTAL_MARKS" [PERCENTAGE]="$SCORING_PERCENTAGE" [EVALUATION_STATUS]="$SCORING_STATUS")
}
