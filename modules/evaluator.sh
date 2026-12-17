#!/usr/bin/env bash
set -euo pipefail

declare -ga TEST_CASE_IDS=() TEST_CASE_INPUTS=() TEST_CASE_OUTPUTS=()
declare -gA TEST_CASE_STATUS=() TEST_CASE_ERROR=() TEST_CASE_DURATION_MS=() TEST_CASE_EXIT_STATUS=()
declare -g EVALUATION_TOTAL=0 EVALUATION_PASSED=0 EVALUATION_FAILED=0 EVALUATION_OUTPUT_DIR=''

evaluator_error() {
    printf 'Error: %s\n' "$*" >&2
}

discover_test_cases() {
    local question_dir=${1:-} test_dir i count
    TEST_CASE_IDS=()
    TEST_CASE_INPUTS=()
    TEST_CASE_OUTPUTS=()
    [[ -v 'QUESTION_CONFIG[TEST_CASES]' ]] || {
        evaluator_error 'question configuration is not loaded'
        return 1
    }
    test_dir="$question_dir/testcases"; count=${QUESTION_CONFIG[TEST_CASES]}
    [[ -d "$test_dir" ]] || {
        evaluator_error "testcases directory missing: $test_dir"
        return 1
    }
    for ((i=1; i<=10#$count; i++)); do
        [[ -f "$test_dir/input$i.txt" && -r "$test_dir/input$i.txt" ]] || { evaluator_error "missing input test case: $i"; return 1; }
        [[ -f "$test_dir/output$i.txt" && -r "$test_dir/output$i.txt" ]] || { evaluator_error "missing expected output: $i"; return 1; }
        TEST_CASE_IDS+=("$i")
        TEST_CASE_INPUTS+=("$test_dir/input$i.txt")
        TEST_CASE_OUTPUTS+=("$test_dir/output$i.txt")
    done
    EVALUATION_TOTAL=${#TEST_CASE_IDS[@]}
}

# Comparison deliberately removes whitespace at the end of each line only.
# Internal spaces, non-whitespace characters, and line ordering remain significant.
compare_output() {
    local actual=${1:-} expected=${2:-} work_dir=${3:-${TMPDIR:-/tmp}/labjudge-compare-$$}
    local actual_normalized expected_normalized
    [[ -f "$actual" && -r "$actual" && -f "$expected" && -r "$expected" ]] || return 1
    mkdir -p "$work_dir" || return 1
    actual_normalized="$work_dir/actual.txt"; expected_normalized="$work_dir/expected.txt"
    awk '{ sub(/[[:space:]]*$/, ""); lines[++n]=$0 } END { while (n > 0 && lines[n] == "") n--; for (i = 1; i <= n; i++) print lines[i] }' "$actual" > "$actual_normalized" || return 1
    awk '{ sub(/[[:space:]]*$/, ""); lines[++n]=$0 } END { while (n > 0 && lines[n] == "") n--; for (i = 1; i <= n; i++) print lines[i] }' "$expected" > "$expected_normalized" || return 1
    cmp -s "$actual_normalized" "$expected_normalized"
}

evaluate_submission() {
    local question_dir=${1:-} source_file=${2:-}
    local build_dir eval_dir case_id index status
    EVALUATION_TOTAL=0; EVALUATION_PASSED=0; EVALUATION_FAILED=0; EVALUATION_OUTPUT_DIR=''
    TEST_CASE_STATUS=(); TEST_CASE_ERROR=(); TEST_CASE_DURATION_MS=(); TEST_CASE_EXIT_STATUS=()
    [[ -f "$source_file" && -r "$source_file" ]] || { evaluator_error "submission missing or unreadable: $source_file"; return 1; }
    discover_test_cases "$question_dir" || return 1
    build_dir="${TMPDIR:-/tmp}/labjudge-eval-build-$$"; eval_dir="${TMPDIR:-/tmp}/labjudge-eval-run-$$"
    mkdir -p "$build_dir" "$eval_dir" || { evaluator_error 'could not create evaluator temporary directories'; return 1; }
    EVALUATION_OUTPUT_DIR="$eval_dir"

    case "${source_file##*.}" in
        c|cpp) compile_submission "$source_file" "$build_dir" || {
            for case_id in "${TEST_CASE_IDS[@]}"; do TEST_CASE_STATUS["$case_id"]='COMPILE_ERROR'; TEST_CASE_ERROR["$case_id"]="${COMPILE_ERROR:-$COMPILE_STATUS}"; done
            EVALUATION_FAILED=$EVALUATION_TOTAL
            return 1
        } ;;
        sh) prepare_shell_submission "$source_file" || {
            for case_id in "${TEST_CASE_IDS[@]}"; do TEST_CASE_STATUS["$case_id"]='INVALID_SHELL'; TEST_CASE_ERROR["$case_id"]='shell syntax validation failed'; done
            EVALUATION_FAILED=$EVALUATION_TOTAL
            return 1
        } ;;
        *) evaluator_error "unsupported submission type: $source_file"; return 1 ;;
    esac

    for index in "${!TEST_CASE_IDS[@]}"; do
        case_id=${TEST_CASE_IDS[$index]}
        if execute_submission "$source_file" "${TEST_CASE_INPUTS[$index]}" "$eval_dir/case-$case_id"; then
            TEST_CASE_DURATION_MS["$case_id"]=${EXECUTION_DURATION_MS:-}
            TEST_CASE_EXIT_STATUS["$case_id"]=${EXECUTION_EXIT_CODE:-}
            if compare_output "$EXECUTION_STDOUT" "${TEST_CASE_OUTPUTS[$index]}" "$eval_dir/compare-$case_id"; then
                status='PASS'; ((EVALUATION_PASSED += 1))
            else
                status='FAIL'; TEST_CASE_ERROR["$case_id"]='output mismatch'; ((EVALUATION_FAILED += 1))
            fi
        else
            TEST_CASE_DURATION_MS["$case_id"]=${EXECUTION_DURATION_MS:-}
            TEST_CASE_EXIT_STATUS["$case_id"]=${EXECUTION_EXIT_CODE:-}
            case "$EXECUTION_STATUS" in
                TIMEOUT) status='TIMEOUT' ;;
                NONZERO_EXIT) status='RUNTIME_ERROR' ;;
                *) status='EXECUTION_ERROR' ;;
            esac
            TEST_CASE_ERROR["$case_id"]="${EXECUTION_STATUS:-execution failed}"
            ((EVALUATION_FAILED += 1))
        fi
        TEST_CASE_STATUS["$case_id"]=$status
    done
    (( EVALUATION_FAILED == 0 ))
}
