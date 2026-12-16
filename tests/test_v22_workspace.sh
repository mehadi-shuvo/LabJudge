#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$ROOT_DIR/temp/v22-workspace-$$"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir -p "$WORK_DIR/answers"
wizard_input=$'1\nOS_Lab_Final\n2\nEcho one\nFirst\n10\n2\n2\n128\nC,C++,Bash\n1\nE\nhello\n.\nhello\n.\nEcho two\nSecond\n10\n2\n2\n128\nC,C++,Bash\n1\nE\nworld\n.\nworld\n.\n0\n'
printf '%s' "$wizard_input" | "$ROOT_DIR/main.sh" --workspace "$WORK_DIR" >/dev/null
cat > "$WORK_DIR/answers/222002101.c" <<'EOF'
#include <stdio.h>
int main(void) { char s[64]; if (!fgets(s, sizeof s, stdin)) return 1; fputs(s, stdout); return 0; }
EOF
cat > "$WORK_DIR/answers/222002102.cpp" <<'EOF'
#include <iostream>
#include <string>
int main() { std::string s; std::getline(std::cin, s); std::cout << s << '\n'; }
EOF
cat > "$WORK_DIR/answers/222002103.sh" <<'EOF'
#!/usr/bin/env bash
read -r value
printf '%s\n' "$value"
EOF
before=$(sha256sum "$WORK_DIR/answers"/*)
"$ROOT_DIR/main.sh" --workspace "$WORK_DIR" --import-answers --exam OS_Lab_Final --question 1 --from "$WORK_DIR/answers" >/dev/null
"$ROOT_DIR/main.sh" --workspace "$WORK_DIR" --import-answers --exam OS_Lab_Final --question 2 --from "$WORK_DIR/answers" >/dev/null
"$ROOT_DIR/main.sh" --workspace "$WORK_DIR" --evaluate-all --exam OS_Lab_Final >/dev/null
"$ROOT_DIR/main.sh" --workspace "$WORK_DIR" --combined --exam OS_Lab_Final >/dev/null
after=$(sha256sum "$WORK_DIR/answers"/*)
[[ "$before" == "$after" ]] || { printf 'external answer files changed\n' >&2; exit 1; }
[[ -f "$WORK_DIR/Results/OS_Lab_Final/Question-1.csv" && -f "$WORK_DIR/Results/OS_Lab_Final/Question-2.csv" ]] || exit 1
[[ -f "$WORK_DIR/Results/OS_Lab_Final/Question-1.detailed.csv" ]] || exit 1
[[ $(grep -c 'Accepted' "$WORK_DIR/Results/OS_Lab_Final/Question-1.csv") -eq 3 ]] || exit 1
[[ $(grep -c 'Accepted' "$WORK_DIR/Results/OS_Lab_Final/Question-2.csv") -eq 3 ]] || exit 1
[[ -f "$WORK_DIR/Results/OS_Lab_Final/Combined.csv" ]] || exit 1
grep -q 'Duration_ms' "$WORK_DIR/Results/OS_Lab_Final/Question-1.detailed.csv"
printf 'v2.2 empty-workspace demonstration tests passed.\n'
