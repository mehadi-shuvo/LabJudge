#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/modules/execution.sh"
source "$ROOT_DIR/modules/evaluator.sh"
WORK_DIR="$ROOT_DIR/temp/evaluator-tests-$$"; QUESTION_DIR="$WORK_DIR/Question"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$QUESTION_DIR/testcases"
fail() { printf 'Test failure: %s\n' "$*" >&2; exit 1; }
QUESTION_CONFIG[TEST_CASES]=3; QUESTION_CONFIG[TIME_LIMIT]=1; QUESTION_CONFIG[MEMORY_LIMIT_MB]=64
printf 'one\n' > "$QUESTION_DIR/testcases/input1.txt"; printf 'one\n' > "$QUESTION_DIR/testcases/output1.txt"
printf 'two\n' > "$QUESTION_DIR/testcases/input2.txt"; printf 'two\n' > "$QUESTION_DIR/testcases/output2.txt"
printf 'three\n' > "$QUESTION_DIR/testcases/input3.txt"; printf 'three\n' > "$QUESTION_DIR/testcases/output3.txt"
discover_test_cases "$QUESTION_DIR" || fail 'test case discovery failed'
[[ ${#TEST_CASE_IDS[@]} -eq 3 && ${TEST_CASE_IDS[0]} == 1 && ${TEST_CASE_IDS[2]} == 3 ]] || fail 'test case ordering failed'
printf 'x  \n' > "$WORK_DIR/actual"; printf 'x\n' > "$WORK_DIR/expected"
compare_output "$WORK_DIR/actual" "$WORK_DIR/expected" "$WORK_DIR/compare" || fail 'trailing whitespace was not ignored'
: > "$WORK_DIR/actual"; printf '\n' > "$WORK_DIR/expected"
compare_output "$WORK_DIR/actual" "$WORK_DIR/expected" "$WORK_DIR/compare-empty" || fail 'empty output/newline equivalence failed'
printf 'x\n' > "$WORK_DIR/actual"; printf 'y\n' > "$WORK_DIR/expected"
compare_output "$WORK_DIR/actual" "$WORK_DIR/expected" "$WORK_DIR/compare-diff" && fail 'meaningful mismatch was accepted' || true
printf '%s\n' 'read -r value; printf "%s  \n" "$value"' > "$WORK_DIR/pass.sh"
evaluate_submission "$QUESTION_DIR" "$WORK_DIR/pass.sh" || fail 'all-pass evaluation failed'
[[ $EVALUATION_TOTAL -eq 3 && $EVALUATION_PASSED -eq 3 && $EVALUATION_FAILED -eq 0 ]] || fail 'all-pass totals incorrect'
[[ ${TEST_CASE_STATUS[1]} == PASS && ${TEST_CASE_STATUS[3]} == PASS ]] || fail 'pass statuses missing'
printf '%s\n' 'read -r value; [[ "$value" == one ]] && printf one || printf wrong' > "$WORK_DIR/partial.sh"
evaluate_submission "$QUESTION_DIR" "$WORK_DIR/partial.sh" || true
[[ $EVALUATION_PASSED -eq 1 && $EVALUATION_FAILED -eq 2 && ${TEST_CASE_STATUS[2]} == FAIL ]] || fail 'partial results incorrect'
printf '%s\n' 'printf wrong' > "$WORK_DIR/fail.sh"
evaluate_submission "$QUESTION_DIR" "$WORK_DIR/fail.sh" || true
[[ $EVALUATION_PASSED -eq 0 && $EVALUATION_FAILED -eq 3 ]] || fail 'all-fail results incorrect'
printf '%s\n' 'exit 9' > "$WORK_DIR/runtime.sh"
evaluate_submission "$QUESTION_DIR" "$WORK_DIR/runtime.sh" || true
[[ ${TEST_CASE_STATUS[1]} == RUNTIME_ERROR ]] || fail 'runtime error was not recorded'
printf '%s\n' 'while :; do :; done' > "$WORK_DIR/timeout.sh"
evaluate_submission "$QUESTION_DIR" "$WORK_DIR/timeout.sh" || true
[[ ${TEST_CASE_STATUS[1]} == TIMEOUT ]] || fail 'timeout was not recorded'
printf '%s\n' 'int main( {' > "$WORK_DIR/bad.c"
evaluate_submission "$QUESTION_DIR" "$WORK_DIR/bad.c" || true
[[ ${TEST_CASE_STATUS[1]} == COMPILE_ERROR && $EVALUATION_FAILED -eq 3 ]] || fail 'compile error was not recorded'
rm "$QUESTION_DIR/testcases/input2.txt"
evaluate_submission "$QUESTION_DIR" "$WORK_DIR/pass.sh" && fail 'missing input was accepted' || true
printf 'two\n' > "$QUESTION_DIR/testcases/input2.txt"; rm "$QUESTION_DIR/testcases/output2.txt"
evaluate_submission "$QUESTION_DIR" "$WORK_DIR/pass.sh" && fail 'missing expected output was accepted' || true
printf 'Evaluator tests passed.\n'
