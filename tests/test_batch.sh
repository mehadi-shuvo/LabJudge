#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$ROOT_DIR/temp/batch-tests-$$"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR/Exams/Demo/QuestionsNo-1/testcases" "$WORK_DIR/Exams/Demo/QuestionsNo-1/submissions"
cat > "$WORK_DIR/Exams/Demo/QuestionsNo-1/config.conf" <<'EOF'
QUESTION_ID=1
QUESTION_TITLE="Echo"
TOTAL_MARKS=10
COMPILE_MARKS=2
TEST_CASES=2
TEST_CASE_MARKS="4,4"
TIME_LIMIT=1
MEMORY_LIMIT_MB=64
EOF
printf 'one\n' > "$WORK_DIR/Exams/Demo/QuestionsNo-1/testcases/input1.txt"
printf 'one\n' > "$WORK_DIR/Exams/Demo/QuestionsNo-1/testcases/output1.txt"
printf 'two\n' > "$WORK_DIR/Exams/Demo/QuestionsNo-1/testcases/input2.txt"
printf 'two\n' > "$WORK_DIR/Exams/Demo/QuestionsNo-1/testcases/output2.txt"
printf '#!/usr/bin/env bash\nread -r value\nprintf "%%s\\n" "$value"\n' > "$WORK_DIR/Exams/Demo/QuestionsNo-1/submissions/221002001.sh"
printf 'bad\n' > "$WORK_DIR/Exams/Demo/QuestionsNo-1/submissions/221002002.py"

source "$ROOT_DIR/modules/question.sh"
source "$ROOT_DIR/modules/submission.sh"
source "$ROOT_DIR/modules/execution.sh"
source "$ROOT_DIR/modules/evaluator.sh"
source "$ROOT_DIR/modules/scoring.sh"
source "$ROOT_DIR/modules/report.sh"
source "$ROOT_DIR/modules/batch.sh"
process_question "$WORK_DIR" Demo QuestionsNo-1 >/dev/null
report="$WORK_DIR/Results/Demo/Question-1.csv"
[[ -f "$report" ]] || { printf 'batch report missing\n' >&2; exit 1; }
[[ $(wc -l < "$report") -eq 2 ]] || { printf 'batch report row count incorrect\n' >&2; exit 1; }
[[ -n "$(find "$WORK_DIR/logs" -maxdepth 1 -type f -name 'evaluation-*.log' -print -quit)" ]] || { printf 'batch log missing\n' >&2; exit 1; }
printf 'Batch integration tests passed.\n'
