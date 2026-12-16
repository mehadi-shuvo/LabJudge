#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SETUP_SCRIPT="$ROOT_DIR/setup.sh"
fail() { printf 'Test failure: %s\n' "$*" >&2; exit 1; }

[[ -x "$SETUP_SCRIPT" ]] || fail 'setup.sh is not executable'
bash -n "$SETUP_SCRIPT" || fail 'setup.sh has invalid Bash syntax'
"$SETUP_SCRIPT" >/tmp/labjudge-setup-test.log

for path in \
    "$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/config.conf" \
    "$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/testcases/input1.txt" \
    "$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/testcases/output1.txt" \
    "$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/testcases/input2.txt" \
    "$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/testcases/output2.txt" \
    "$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/submissions/221002001.c" \
    "$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/submissions/221002002.cpp" \
    "$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/submissions/221002003.sh"; do
    [[ -f "$path" ]] || fail "missing generated file: $path"
done

[[ -x "$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/submissions/221002003.sh" ]] || fail 'shell submission is not executable'
sentinel="$ROOT_DIR/Exams/Lab_Final_2026/QuestionsNo-1/config.conf"
before=$(sha256sum "$sentinel")
"$SETUP_SCRIPT" >/tmp/labjudge-setup-test-second.log
after=$(sha256sum "$sentinel")
[[ "$before" == "$after" ]] || fail 'setup overwrote existing examination data'
printf 'All setup tests passed.\n'
