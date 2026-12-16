#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$ROOT_DIR/temp/v21-management-$$"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR/Exams" "$WORK_DIR/Results" "$WORK_DIR/logs" "$WORK_DIR/temp" "$WORK_DIR/Archives"
PROJECT_ROOT="$WORK_DIR"; EXAM_ROOT="$WORK_DIR/Exams"
source "$ROOT_DIR/modules/question.sh"; source "$ROOT_DIR/modules/submission.sh"; source "$ROOT_DIR/modules/management.sh"; source "$ROOT_DIR/modules/analytics.sh"; source "$ROOT_DIR/modules/storage.sh"
fail() { printf 'Test failure: %s\n' "$*" >&2; exit 1; }
exam_create Demo || fail 'exam create'; ! exam_create Demo >/dev/null 2>&1 || fail 'duplicate exam accepted'
! exam_create '../unsafe' >/dev/null 2>&1 || fail 'unsafe exam accepted'
question_create Demo 1 Echo 10 2 1 64 || fail 'question create'
d="$EXAM_ROOT/Demo/QuestionsNo-1"
testcase_create "$d" 1 $'one\n' $'one\n' 8 || fail 'test case create'
[[ "$(awk -F= '$1=="TEST_CASES"{print $2}' "$d/config.conf")" == 1 ]] || fail 'test-case count not synchronized'
testcase_update "$d" 1 input $'one\ntwo\n' || fail 'multiline update'
! testcase_delete "$d" 1 >/dev/null 2>&1 || fail 'delete without confirmation'
testcase_delete "$d" 1 CONFIRM || fail 'confirmed delete'
submission_file="$WORK_DIR/submit/221002001.c"; mkdir -p "${submission_file%/*}"; printf 'int main(void){return 0;}\n' > "$submission_file"
submission_import "$d" "$submission_file" || fail 'submission import'
cmp -s "$submission_file" "$d/submissions/221002001.c" || fail 'import did not copy source'
! submission_delete "$d" 221002001.c >/dev/null 2>&1 || fail 'delete without confirmation'
submission_delete "$d" 221002001.c CONFIRM || fail 'confirmed submission delete'
exam_duplicate Demo Copy || fail 'duplicate exam'
[[ -d "$EXAM_ROOT/Copy/QuestionsNo-1" && -z "$(find "$EXAM_ROOT/Copy/QuestionsNo-1/submissions" -type f -print -quit)" ]] || fail 'duplicate copied submissions'
archive=$(archive_create Demo) || fail 'archive create'
rm -rf "$EXAM_ROOT/Demo"; archive_restore "${archive##*/}" || fail 'archive restore'
[[ -d "$EXAM_ROOT/Demo" ]] || fail 'restored exam missing'
printf 'v2.1 management tests passed.\n'
