#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXAM_DIR="$PROJECT_DIR/Exams/Lab_Final_2026"
QUESTION_DIR="$EXAM_DIR/QuestionsNo-1"
TEST_DIR="$QUESTION_DIR/testcases"
SUBMISSION_DIR="$QUESTION_DIR/submissions"

check_dependencies() {
    local command_name missing=0
    for command_name in bash gcc g++ timeout; do
        if command -v "$command_name" >/dev/null 2>&1; then
            printf '[OK] %s\n' "$command_name"
        else
            printf 'Error: required command not found: %s\n' "$command_name" >&2
            missing=1
        fi
    done
    return "$missing"
}

create_if_missing() {
    local target=$1 contents=$2
    if [[ -e "$target" ]]; then
        printf '[SKIP] %s already exists\n' "${target#"$PROJECT_DIR/"}"
        return 0
    fi
    printf '%s' "$contents" > "$target" || {
        printf 'Error: could not create %s\n' "$target" >&2
        return 1
    }
    printf '[CREATE] %s\n' "${target#"$PROJECT_DIR/"}"
}

printf '%s\n' 'Checking required commands...'
check_dependencies || {
    printf '%s\n' 'Error: install the missing dependencies before running setup again.' >&2
    exit 1
}

mkdir -p "$TEST_DIR" "$SUBMISSION_DIR" \
    "$EXAM_DIR/QuestionsNo-2/testcases" "$EXAM_DIR/QuestionsNo-2/submissions" \
    "$PROJECT_DIR/Results" "$PROJECT_DIR/modules" "$PROJECT_DIR/temp" \
    "$PROJECT_DIR/logs" "$PROJECT_DIR/tests"

create_if_missing "$QUESTION_DIR/config.conf" $'QUESTION_ID=1\nQUESTION_TITLE="Find Largest Number"\n\nTOTAL_MARKS=20\nCOMPILE_MARKS=2\n\nTEST_CASES=2\nTIME_LIMIT=2\nMEMORY_LIMIT_MB=128\n'
create_if_missing "$TEST_DIR/input1.txt" $'10 20 30\n'
create_if_missing "$TEST_DIR/output1.txt" $'30\n'
create_if_missing "$TEST_DIR/input2.txt" $'50 25 10\n'
create_if_missing "$TEST_DIR/output2.txt" $'50\n'
create_if_missing "$SUBMISSION_DIR/221002001.c" $'#include <stdio.h>\n\nint main(void) {\n    int a, b, c;\n    if (scanf("%d %d %d", &a, &b, &c) != 3) return 1;\n    int largest = a;\n    if (b > largest) largest = b;\n    if (c > largest) largest = c;\n    printf("%d\\n", largest);\n    return 0;\n}\n'
create_if_missing "$SUBMISSION_DIR/221002002.cpp" $'#include <algorithm>\n#include <iostream>\n\nint main() {\n    int a, b, c;\n    if (!(std::cin >> a >> b >> c)) return 1;\n    std::cout << std::max({a, b, c}) << '\''\\n'\'';\n    return 0;\n}\n'
create_if_missing "$SUBMISSION_DIR/221002003.sh" $'#!/usr/bin/env bash\nset -euo pipefail\nread -r a b c\nlargest=$a\n(( b > largest )) && largest=$b\n(( c > largest )) && largest=$c\nprintf "%s\\n" "$largest"\n'
chmod +x "$SUBMISSION_DIR/221002003.sh"
QUESTION_TWO_DIR="$EXAM_DIR/QuestionsNo-2"
create_if_missing "$QUESTION_TWO_DIR/config.conf" $'QUESTION_ID=2\nQUESTION_TITLE="Echo Text"\n\nTOTAL_MARKS=10\nCOMPILE_MARKS=2\nTEST_CASES=2\nTEST_CASE_MARKS="4,4"\nTIME_LIMIT=2\nMEMORY_LIMIT_MB=128\n'
create_if_missing "$QUESTION_TWO_DIR/testcases/input1.txt" $'hello\n'
create_if_missing "$QUESTION_TWO_DIR/testcases/output1.txt" $'hello\n'
create_if_missing "$QUESTION_TWO_DIR/testcases/input2.txt" $'world\n'
create_if_missing "$QUESTION_TWO_DIR/testcases/output2.txt" $'world\n'
create_if_missing "$QUESTION_TWO_DIR/submissions/221002010.sh" $'#!/usr/bin/env bash\nset -euo pipefail\nread -r value\nprintf "%s\\n" "$value"\n'
create_if_missing "$QUESTION_TWO_DIR/submissions/221002011.c" $'#include <stdio.h>\nint main( { return 1; }\n'
chmod +x "$QUESTION_TWO_DIR/submissions/221002010.sh"
printf '%s\n' 'LabJudge setup completed.'
