#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../modules/question.sh
source "$ROOT_DIR/modules/question.sh"
WORK_DIR="$ROOT_DIR/temp/question-tests-$$"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR/Exam/QuestionsNo-1/testcases" "$WORK_DIR/Exam/QuestionsNo-2/testcases"
fail() { printf 'Test failure: %s\n' "$*" >&2; exit 1; }
assert_fail() { "$@" >/dev/null 2>&1 && fail "expected failure: $*" || true; }

cat > "$WORK_DIR/Exam/QuestionsNo-1/config.conf" <<'EOF'
QUESTION_ID=1
QUESTION_TITLE="Find the Largest Number"
TOTAL_MARKS=20
COMPILE_MARKS=2
TEST_CASES=2
TIME_LIMIT=2
MEMORY_LIMIT_MB=128
EOF
printf '1\n' > "$WORK_DIR/Exam/QuestionsNo-1/testcases/input1.txt"
printf '1\n' > "$WORK_DIR/Exam/QuestionsNo-1/testcases/output1.txt"
printf '2\n' > "$WORK_DIR/Exam/QuestionsNo-1/testcases/input2.txt"
printf '2\n' > "$WORK_DIR/Exam/QuestionsNo-1/testcases/output2.txt"
load_question_config "$WORK_DIR/Exam/QuestionsNo-1/config.conf" || fail 'valid config rejected'
validate_question_config || fail 'valid config failed validation'
validate_testcases "$WORK_DIR/Exam/QuestionsNo-1" || fail 'valid test cases rejected'
[[ "${QUESTION_CONFIG[QUESTION_TITLE]}" == 'Find the Largest Number' ]] || fail 'quoted title was not parsed'

for content in \
    $'QUESTION_ID=1\nTOTAL_MARKS=20\nCOMPILE_MARKS=2\nTEST_CASES=1\nTIME_LIMIT=2\nMEMORY_LIMIT_MB=128\n' \
    $'QUESTION_ID=1\nQUESTION_TITLE=Title\nTOTAL_MARKS=no\nCOMPILE_MARKS=2\nTEST_CASES=1\nTIME_LIMIT=2\nMEMORY_LIMIT_MB=128\n' \
    $'QUESTION_ID=1\nQUESTION_TITLE=Title\nTOTAL_MARKS=20\nTOTAL_MARKS=10\nCOMPILE_MARKS=2\nTEST_CASES=1\nTIME_LIMIT=2\nMEMORY_LIMIT_MB=128\n' \
    $'QUESTION_ID=1\nQUESTION_TITLE=Title\nTOTAL_MARKS=20\nCOMPILE_MARKS=2\nTEST_CASES=3\nTIME_LIMIT=2\nMEMORY_LIMIT_MB=128\n' \
    $'QUESTION_ID=1\nQUESTION_TITLE=Title\nTOTAL_MARKS=20\nCOMPILE_MARKS=2\nTEST_CASES=1\nTIME_LIMIT=2\nMEMORY_LIMIT_MB=128\nBAD_KEY=1\n'; do
    printf '%s' "$content" > "$WORK_DIR/config.conf"
    if load_question_config "$WORK_DIR/config.conf" && validate_question_config && validate_testcases "$WORK_DIR/Exam/QuestionsNo-1"; then
        fail 'invalid configuration accepted'
    fi
done

printf 'QUESTION_ID=1\nQUESTION_TITLE="$(touch %s/pwned)"\nTOTAL_MARKS=20\nCOMPILE_MARKS=2\nTEST_CASES=1\nTIME_LIMIT=2\nMEMORY_LIMIT_MB=128\n' "$WORK_DIR" > "$WORK_DIR/config.conf"
load_question_config "$WORK_DIR/config.conf" || fail 'safe malicious value was rejected'
validate_question_config || fail 'safe malicious value failed validation'
[[ ! -e "$WORK_DIR/pwned" ]] || fail 'configuration was executed'

printf '2\n' | select_question "$WORK_DIR/Exam" >/dev/null || fail 'valid selection failed'
printf '9\n' | select_question "$WORK_DIR/Exam" >/dev/null 2>&1 && fail 'invalid selection accepted' || true
printf 'Question manager tests passed.\n'
