#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$ROOT_DIR/temp/v21-timing-$$"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR/Exams/Demo/QuestionsNo-1/testcases" "$WORK_DIR/Exams/Demo/QuestionsNo-1/submissions" "$WORK_DIR/Results/Demo" "$WORK_DIR/logs" "$WORK_DIR/temp"
cat > "$WORK_DIR/Exams/Demo/QuestionsNo-1/config.conf" <<'EOF'
QUESTION_ID=1
QUESTION_TITLE="Echo"
TOTAL_MARKS=10
COMPILE_MARKS=2
TEST_CASES=1
TEST_CASE_MARKS="8"
TIME_LIMIT=2
MEMORY_LIMIT_MB=64
EOF
printf 'hello\n' > "$WORK_DIR/Exams/Demo/QuestionsNo-1/testcases/input1.txt"
printf 'hello\n' > "$WORK_DIR/Exams/Demo/QuestionsNo-1/testcases/output1.txt"
printf '#!/usr/bin/env bash\nread -r x; printf "%s\\n" "$x"\n' > "$WORK_DIR/Exams/Demo/QuestionsNo-1/submissions/221002001.sh"
PROJECT_ROOT="$WORK_DIR"; EXAM_ROOT="$WORK_DIR/Exams"
source "$ROOT_DIR/modules/question.sh"; source "$ROOT_DIR/modules/submission.sh"; source "$ROOT_DIR/modules/execution.sh"; source "$ROOT_DIR/modules/evaluator.sh"; source "$ROOT_DIR/modules/scoring.sh"; source "$ROOT_DIR/modules/report.sh"; source "$ROOT_DIR/modules/analytics.sh"; source "$ROOT_DIR/modules/batch.sh"
prepare_question "$WORK_DIR/Exams/Demo/QuestionsNo-1"; scan_submissions "$WORK_DIR/Exams/Demo/QuestionsNo-1" >/dev/null; source_file="${VALID_SUBMISSIONS[0]}"; prepare_shell_submission "$source_file"; execute_submission "$source_file" "$WORK_DIR/Exams/Demo/QuestionsNo-1/testcases/input1.txt" "$WORK_DIR/temp/run" || true
[[ "$EXECUTION_DURATION_MS" =~ ^[0-9]+$ ]] || { printf 'Timing was not measured.\n' >&2; exit 1; }
declare -gA RESULT=([STUDENT_ID]=221002001 [SOURCE_FILE]=student.sh [LANGUAGE]=Shell [TOTAL_OBTAINED]=10 [TOTAL_MARKS]=10 [EVALUATION_STATUS]=PASSED [COMPILE_STATUS]=SUCCESS [COMPILE_MARKS]=2 [TEST_CASES_TOTAL]=1 [TEST_CASE_1_STATUS]=PASS [TEST_CASE_1_MAX]=8 [TEST_CASE_1_DURATION_MS]="$EXECUTION_DURATION_MS")
persist_detailed_result Demo QuestionsNo-1 RUN1 source RESULT
question_analytics "$WORK_DIR/Results/Demo/Question-1.detailed.csv" | grep -q 'Accepted: 1'
printf 'v2.1 timing and analytics tests passed.\n'
