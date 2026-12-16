#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/modules/scoring.sh"
fail() { printf 'Test failure: %s\n' "$*" >&2; exit 1; }
QUESTION_CONFIG=([TOTAL_MARKS]=20 [COMPILE_MARKS]=10 [TEST_CASES]=3 [TEST_CASE_MARKS]='2,3,5')
TEST_CASE_IDS=(1 2 3); TEST_CASE_STATUS=([1]=PASS [2]=PASS [3]=PASS); COMPILE_STATUS=SUCCESS
validate_marking_config || fail 'valid weighted marking config rejected'
calculate_submission_marks || fail 'full scoring failed'
[[ $SCORING_TOTAL_OBTAINED -eq 20 && $SCORING_TEST_CASE_MARKS -eq 10 ]] || fail 'full marks incorrect'
determine_evaluation_status; [[ $SCORING_STATUS == PASSED ]] || fail 'passed status incorrect'
calculate_percentage 20 20; [[ $SCORING_PERCENTAGE == 100.00 ]] || fail 'percentage incorrect'

TEST_CASE_STATUS=([1]=PASS [2]=FAIL [3]=TIMEOUT); calculate_submission_marks || fail 'partial scoring failed'
[[ $SCORING_TOTAL_OBTAINED -eq 12 ]] || fail 'weighted partial marks incorrect'
determine_evaluation_status; [[ $SCORING_STATUS == PARTIAL ]] || fail 'partial status incorrect'

TEST_CASE_STATUS=([1]=FAIL [2]=FAIL [3]=FAIL); calculate_submission_marks || fail 'zero scoring failed'
[[ $SCORING_TOTAL_OBTAINED -eq 10 ]] || fail 'zero test marks should retain compile marks'
determine_evaluation_status; [[ $SCORING_STATUS == FAILED ]] || fail 'failed status incorrect'

TEST_CASE_STATUS=([1]=COMPILE_ERROR [2]=COMPILE_ERROR [3]=COMPILE_ERROR); COMPILE_STATUS=FAILURE
calculate_submission_marks || fail 'compile failure scoring failed'
[[ $SCORING_TOTAL_OBTAINED -eq 0 ]] || fail 'compile failure was awarded marks'
determine_evaluation_status; [[ $SCORING_STATUS == COMPILE_ERROR ]] || fail 'compile error status incorrect'

TEST_CASE_STATUS=([1]=INVALID_SHELL [2]=INVALID_SHELL [3]=INVALID_SHELL); COMPILE_STATUS=''
calculate_submission_marks || fail 'syntax failure scoring failed'
[[ $SCORING_TOTAL_OBTAINED -eq 0 ]] || fail 'syntax failure was awarded marks'
determine_evaluation_status; [[ $SCORING_STATUS == SYNTAX_ERROR ]] || fail 'syntax error status incorrect'

TEST_CASE_STATUS=([1]=RUNTIME_ERROR [2]=RUNTIME_ERROR [3]=RUNTIME_ERROR); COMPILE_STATUS=SUCCESS
calculate_submission_marks || fail 'runtime scoring failed'
[[ $SCORING_TOTAL_OBTAINED -eq 10 ]] || fail 'runtime errors did not retain compile marks'
determine_evaluation_status; [[ $SCORING_STATUS == RUNTIME_ERROR ]] || fail 'runtime status incorrect'

prepare_scoring_result 221002001 /tmp/student.cpp || fail 'result preparation failed'
[[ ${SCORING_RESULT[STUDENT_ID]} == 221002001 && ${SCORING_RESULT[LANGUAGE]} == C++ && ${SCORING_RESULT[TOTAL_OBTAINED]} -eq 10 ]] || fail 'result structure incorrect'

TEST_CASE_STATUS=([1]=PASS [2]=PASS); TEST_CASE_IDS=(1 2); QUESTION_CONFIG[TEST_CASES]=3; QUESTION_CONFIG[TEST_CASE_MARKS]='4,4'
if validate_marking_config; then fail 'inconsistent test-case config accepted'; fi
TEST_CASE_IDS=(1 2 3); QUESTION_CONFIG[TEST_CASES]=3; QUESTION_CONFIG[TEST_CASE_MARKS]='10,10,10'
if validate_marking_config; then fail 'marks exceeding total accepted'; fi
QUESTION_CONFIG[TEST_CASE_MARKS]='1,2,3'; QUESTION_CONFIG[TOTAL_MARKS]=0
if validate_marking_config; then fail 'zero total marks accepted'; fi
calculate_percentage 1 0 && fail 'zero maximum percentage accepted' || true
QUESTION_CONFIG=([TOTAL_MARKS]=10 [COMPILE_MARKS]=2 [TEST_CASES]=2)
validate_marking_config || fail 'divisible backward-compatible default rejected'
QUESTION_CONFIG=([TOTAL_MARKS]=10 [COMPILE_MARKS]=2 [TEST_CASES]=2 [TEST_CASE_MARKS]='4,4'); TEST_CASE_IDS=(1 2); TEST_CASE_STATUS=([1]=PASS)
calculate_submission_marks && fail 'missing test result accepted' || true
printf 'Scoring manager tests passed.\n'
