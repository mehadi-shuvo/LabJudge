#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
passed=0
failed=0
for test_file in "$ROOT_DIR"/tests/test_*.sh; do
    [[ "$test_file" == "$ROOT_DIR/tests/test_setup.sh" ]] && continue
    printf '=== %s ===\n' "${test_file##*/}"
    if bash "$test_file"; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
done
if bash "$ROOT_DIR/tests/test_setup.sh"; then passed=$((passed + 1)); else failed=$((failed + 1)); fi
printf 'Passed: %d\nFailed: %d\n' "$passed" "$failed"
(( failed == 0 ))
