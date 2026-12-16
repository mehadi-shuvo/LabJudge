#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/modules/submission.sh"
WORK_DIR="$ROOT_DIR/temp/submission-tests-$$"
SUB_DIR="$WORK_DIR/Question/submissions"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$SUB_DIR"
fail() { printf 'Test failure: %s\n' "$*" >&2; exit 1; }
assert_fail() { "$@" >/dev/null 2>&1 && fail "expected failure: $*" || true; }

printf 'int main(void) { return 0; }\n' > "$SUB_DIR/221002001.c"
printf 'int main() { return 0; }\n' > "$SUB_DIR/221002002.cpp"
printf '#!/usr/bin/env bash\nprintf ok\\n\n' > "$SUB_DIR/221002003.sh"
: > "$SUB_DIR/123.c"
printf 'data\n' > "$SUB_DIR/221002004.py"
printf 'data\n' > "$SUB_DIR/221002005.c.txt"
: > "$SUB_DIR/221002006.c"
printf 'duplicate\n' > "$SUB_DIR/221002001.cpp"

validate_submission 221002001.c || fail 'valid C filename rejected'
validate_submission 221002002.cpp || fail 'valid C++ filename rejected'
validate_submission 221002003.sh || fail 'valid shell filename rejected'
assert_fail validate_submission 123.c
assert_fail validate_submission 221002004.py
assert_fail validate_submission 221002005.c.txt

scan_submissions "$WORK_DIR/Question" >/dev/null 2>&1 || true
[[ ${#VALID_SUBMISSIONS[@]} -eq 2 ]] || fail 'multiple valid submissions were not collected'
[[ ${#INVALID_SUBMISSIONS[@]} -eq 6 ]] || fail 'mixed invalid submissions were not collected'
[[ ${#DUPLICATE_STUDENT_IDS[@]} -eq 1 && ${DUPLICATE_STUDENT_IDS[0]} == 221002001 ]] || fail 'duplicate ID was not detected'

list_output=$(list_submissions "$WORK_DIR/Question")
[[ "$list_output" == *221002001.c* && "$list_output" == *221002002.cpp* && "$list_output" == *221002003.sh* ]] || fail 'valid submissions were not listed'
[[ "$list_output" != *221002004.py* ]] || fail 'unsupported submission was listed'

assert_fail scan_submissions "$WORK_DIR/MissingQuestion"
mkdir -p "$WORK_DIR/EmptyQuestion/submissions"
assert_fail scan_submissions "$WORK_DIR/EmptyQuestion"
printf 'Submission manager tests passed.\n'
