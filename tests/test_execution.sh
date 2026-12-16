#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/modules/execution.sh"
WORK_DIR="$ROOT_DIR/temp/execution-tests-$$"
BUILD_DIR="$WORK_DIR/build"; RUN_DIR="$WORK_DIR/run"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR"
fail() { printf 'Test failure: %s\n' "$*" >&2; exit 1; }
QUESTION_CONFIG[TIME_LIMIT]=2
QUESTION_CONFIG[MEMORY_LIMIT_MB]=8

cat > "$WORK_DIR/good.c" <<'EOF'
#include <stdio.h>
int main(void) { int n; if (scanf("%d", &n) != 1) return 2; fprintf(stderr, "notice\n"); printf("value=%d\n", n * 2); return 0; }
EOF
cat > "$WORK_DIR/good.cpp" <<'EOF'
#include <iostream>
int main() { int n; std::cin >> n; std::cout << n + 1 << "\n"; return 0; }
EOF
printf '%s\n' 'echo shell-ok' > "$WORK_DIR/good.sh"
printf '%s\n' 'int main( {' > "$WORK_DIR/bad.c"
printf '%s\n' 'int main( {' > "$WORK_DIR/bad.cpp"
printf '%s\n' 'if then' > "$WORK_DIR/bad.sh"
printf '7\n' > "$WORK_DIR/input.txt"

compile_submission "$WORK_DIR/good.c" "$BUILD_DIR" || fail 'C compilation failed'
[[ "$COMPILE_STATUS" == SUCCESS && -x "$COMPILED_BINARY" && -s "$COMPILED_BINARY" ]] || fail 'C compile result missing'
C_BINARY="$COMPILED_BINARY"
compile_submission "$WORK_DIR/good.cpp" "$BUILD_DIR" || fail 'C++ compilation failed'
compile_submission "$WORK_DIR/bad.c" "$BUILD_DIR" && fail 'bad C compiled' || true
[[ "$COMPILE_STATUS" == FAILURE && -s "$COMPILE_ERROR" ]] || fail 'C error was not captured'
compile_submission "$WORK_DIR/bad.cpp" "$BUILD_DIR" && fail 'bad C++ compiled' || true
prepare_shell_submission "$WORK_DIR/good.sh" || fail 'valid shell rejected'
prepare_shell_submission "$WORK_DIR/bad.sh" && fail 'bad shell accepted' || true
compile_submission "$WORK_DIR/missing.c" "$BUILD_DIR" && fail 'missing source accepted' || true

compile_submission "$WORK_DIR/good.c" "$BUILD_DIR" || fail 'C recompilation failed'
execute_submission "$WORK_DIR/good.c" "$WORK_DIR/input.txt" "$RUN_DIR" || fail 'program execution failed'
[[ "$(<"$EXECUTION_STDOUT")" == 'value=14' ]] || fail 'stdout was not captured'
[[ "$(<"$EXECUTION_STDERR")" == 'notice' ]] || fail 'stderr was not captured'
[[ "$EXECUTION_STATUS" == SUCCESS ]] || fail 'success status missing'

cat > "$WORK_DIR/loop.sh" <<'EOF'
while :; do :; done
EOF
QUESTION_CONFIG[TIME_LIMIT]=1
prepare_shell_submission "$WORK_DIR/loop.sh" || fail 'loop shell syntax rejected'
execute_submission "$WORK_DIR/loop.sh" "$WORK_DIR/input.txt" "$WORK_DIR/loop-run" && fail 'infinite loop succeeded' || true
[[ "$EXECUTION_STATUS" == TIMEOUT ]] || fail 'timeout was not detected'

printf 'exit 7\n' > "$WORK_DIR/fail.sh"
prepare_shell_submission "$WORK_DIR/fail.sh" || fail 'nonzero shell syntax rejected'
execute_submission "$WORK_DIR/fail.sh" "$WORK_DIR/input.txt" "$WORK_DIR/fail-run" && fail 'nonzero program succeeded' || true
[[ "$EXECUTION_STATUS" == NONZERO_EXIT && "$EXECUTION_EXIT_CODE" -eq 7 ]] || fail 'nonzero exit was not reported'

printf '%s\n' '#include <stdlib.h>' 'int main(void) { volatile char *p = malloc(128UL * 1024UL * 1024UL); if (!p) return 3; for (unsigned long i = 0; i < 128UL * 1024UL * 1024UL; i += 4096) p[i] = 1; return 0; }' > "$WORK_DIR/memory.c"
compile_submission "$WORK_DIR/memory.c" "$BUILD_DIR" || fail 'memory test did not compile'
execute_submission "$WORK_DIR/memory.c" "$WORK_DIR/input.txt" "$WORK_DIR/memory-run" && fail 'memory-limited program unexpectedly succeeded' || true
[[ "$EXECUTION_STATUS" == NONZERO_EXIT || "$EXECUTION_STATUS" == TIMEOUT ]] || fail 'memory limit was not applied'

[[ -d "$BUILD_DIR" && -d "$RUN_DIR" ]] || fail 'expected temporary directories missing'
cleanup_execution_artifacts "$BUILD_DIR" || fail 'cleanup failed'
[[ ! -e "$BUILD_DIR" ]] || fail 'temporary build directory was not cleaned'
printf 'Execution engine tests passed.\n'
