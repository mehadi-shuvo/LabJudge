#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output=$(printf '0\n' | "$ROOT_DIR/main.sh" --workspace "$ROOT_DIR/temp/cli-empty-$$")
grep -q 'Create New Exam' <<<"$output"
grep -q 'Import Student Answers' <<<"$output"
grep -q 'Storage & Settings' <<<"$output"
! grep -q 'available through the CLI APIs' <<<"$output"
rm -rf "$ROOT_DIR/temp/cli-empty-$$"
printf 'v2.2 interactive CLI smoke tests passed.\n'
