#!/usr/bin/env bash
set -euo pipefail

# Filesystem management helpers. All names are deliberately narrower than a
# shell identifier and are resolved below the application-managed roots.
management_error() {
    printf 'Error: %s\n' "$*" >&2
}

managed_name() {
    [[ "${1:-}" =~ ^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$ \
        && "${1:-}" != . && "${1:-}" != .. ]]
}

managed_exam_dir() {
    local name=${1:-}

    managed_name "$name" || return 1
    printf '%s/%s' "${EXAM_ROOT:-${PROJECT_ROOT:-.}/Exams}" "$name"
}

managed_question_dir() {
    local exam=${1:-}
    local question=${2:-}

    [[ "$question" =~ ^(QuestionsNo-|Question-)?[0-9]+$ ]] || return 1
    question=${question#QuestionsNo-}
    question=${question#Question-}
    printf '%s/QuestionsNo-%s' "$(managed_exam_dir "$exam")" "$question"
}

ensure_managed_dir() {
    local path=${1:-}

    [[ -n "$path" && "$path" != / && "$path" != *..* && "$path" != *$'\n'* ]] || return 1
    mkdir -p -- "$path"
}

exam_create() {
    local name=${1:-} dir; managed_name "$name" || { management_error 'invalid examination name'; return 1; }
    dir=$(managed_exam_dir "$name"); [[ ! -e "$dir" ]] || { management_error 'examination already exists'; return 1; }
    mkdir -p "$dir" "$dir/Results"; printf 'ACTIVE\n' > "$dir/.status"; printf 'Created examination: %s\n' "$name"
}
exam_list() { local d found=0; mkdir -p "${EXAM_ROOT:-${PROJECT_ROOT:-.}/Exams}"; for d in "${EXAM_ROOT:-${PROJECT_ROOT:-.}/Exams}"/*; do if [[ -d "$d" && ! -L "$d" ]]; then printf '%s\n' "${d##*/}"; found=1; fi; done; (( found )) || printf 'No examinations found.\n'; return 0; }
exam_details() {
    local name=${1:-} d q submissions=0 questions=0 marks=0 reports=0 usage=0; d=$(managed_exam_dir "$name") || { management_error 'invalid examination name'; return 1; }; [[ -d "$d" && ! -L "$d" ]] || { management_error 'examination not found'; return 1; }
    for q in "$d"/QuestionsNo-*; do [[ -d "$q" && ! -L "$q" ]] || continue; questions=$((questions+1)); [[ -f "$q/config.conf" ]] && { local tm; tm=$(awk -F= '$1=="TOTAL_MARKS" {gsub(/[[:space:]]/,"",$2); print $2}' "$q/config.conf"); [[ "$tm" =~ ^[0-9]+$ ]] && marks=$((marks+tm)); }; for f in "$q/submissions"/*; do [[ -f "$f" ]] && submissions=$((submissions+1)); done; done
    [[ -d "${PROJECT_ROOT:-.}/Results/$name" ]] && reports=$(find "${PROJECT_ROOT:-.}/Results/$name" -type f 2>/dev/null | wc -l); usage=$(du -sk "$d" "${PROJECT_ROOT:-.}/Results/$name" 2>/dev/null | awk '{s+=$1} END {print s+0}')
    printf 'Examination: %s\nQuestions: %d\nSubmissions: %d\nConfigured marks: %d\nReports: %d\nStorage: %s KB\n' "$name" "$questions" "$submissions" "$marks" "$reports" "$usage"
}
exam_search() { local needle=${1:-} n; while IFS= read -r n; do [[ "$n" == *"$needle"* ]] && printf '%s\n' "$n"; done < <(exam_list); }
exam_rename() {
    local old=${1:-} new=${2:-} src dst; managed_name "$old" && managed_name "$new" || { management_error 'invalid examination name'; return 1; }; src=$(managed_exam_dir "$old"); dst=$(managed_exam_dir "$new"); [[ -d "$src" && ! -L "$src" ]] || { management_error 'examination not found'; return 1; }; [[ ! -e "$dst" ]] || { management_error 'destination examination already exists'; return 1; }; mv -- "$src" "$dst"; [[ -d "${PROJECT_ROOT:-.}/Results/$old" ]] && mv -- "${PROJECT_ROOT:-.}/Results/$old" "${PROJECT_ROOT:-.}/Results/$new"; printf 'Renamed examination: %s -> %s\n' "$old" "$new"
}
exam_delete() { local name=${1:-} confirmation=${2:-} d; d=$(managed_exam_dir "$name") || { management_error 'invalid examination name'; return 1; }; [[ -d "$d" && ! -L "$d" ]] || { management_error 'examination not found'; return 1; }; [[ "$confirmation" == "$name" ]] || { management_error 'deletion requires typing the examination name'; return 1; }; rm -rf -- "$d"; printf 'Deleted examination: %s\n' "$name"; }
exam_duplicate() { local src=${1:-} dst=${2:-} a b; a=$(managed_exam_dir "$src") || return 1; b=$(managed_exam_dir "$dst") || return 1; [[ -d "$a" && ! -L "$a" ]] || { management_error 'source examination not found'; return 1; }; [[ ! -e "$b" ]] || { management_error 'destination examination already exists'; return 1; }; mkdir -p "$b"; for q in "$a"/QuestionsNo-*; do [[ -d "$q" && ! -L "$q" ]] || continue; cp -R -- "$q" "$b/"; rm -rf -- "$b/$(basename "$q")/submissions"; mkdir -p "$b/$(basename "$q")/submissions"; done; printf 'ARCHIVED\n' > "$b/.status"; }

question_create() {
    local exam=${1:-} id=${2:-} title=${3:-Draft} total=${4:-100} compile=${5:-0} time=${6:-2} memory=${7:-128} d safe_title; [[ "$id" =~ ^[0-9]+$ && "$id" != 0 ]] || { management_error 'invalid question ID'; return 1; }; d=$(managed_question_dir "$exam" "$id") || return 1; [[ ! -e "$d" ]] || { management_error 'question already exists'; return 1; }; safe_title=$(printf '%s' "$title" | tr -d '"'); mkdir -p "$d/testcases" "$d/submissions"; { printf 'QUESTION_ID=%s\nQUESTION_TITLE="%s"\nTOTAL_MARKS=%s\nCOMPILE_MARKS=%s\nTEST_CASES=0\nTIME_LIMIT=%s\nMEMORY_LIMIT_MB=%s\n' "$id" "$safe_title" "$total" "$compile" "$time" "$memory"; } > "$d/config.conf"; printf 'Created question: %s\n' "$d"
}
question_list() { local d; for d in "$(managed_exam_dir "${1:-}")"/QuestionsNo-*; do [[ -d "$d" && ! -L "$d" ]] && printf '%s\n' "${d##*/}"; done; }
question_view() { local d; d=$(managed_question_dir "${1:-}" "${2:-}") || { management_error 'invalid question'; return 1; }; [[ -f "$d/config.conf" ]] || { management_error 'question not found'; return 1; }; cat -- "$d/config.conf"; }
question_update_config() { local d=${1:-} key=${2:-} value=${3:-} tmp; [[ "$key" =~ ^[A-Z_]+$ && "$key" != *[[:space:]]* ]] || { management_error 'invalid configuration key'; return 1; }; [[ -f "$d/config.conf" ]] || { management_error 'question configuration not found'; return 1; }; tmp=$(mktemp "${d}/.config.XXXXXX"); awk -v k="$key" -v v="$value" 'BEGIN{found=0} $0 ~ "^[[:space:]]*" k "=" {print k "=" v; found=1; next} {print} END{if(!found) print k "=" v}' "$d/config.conf" > "$tmp" && mv -- "$tmp" "$d/config.conf" || { rm -f -- "$tmp"; return 1; }; if declare -F mark_results_stale >/dev/null 2>&1; then mark_results_stale "$(basename "$(dirname "$d")")" "$(basename "$d")" || true; fi; }
question_delete() { local d; d=$(managed_question_dir "${1:-}" "${2:-}") || return 1; [[ "${3:-}" == CONFIRM ]] || { management_error 'confirmation required'; return 1; }; [[ -d "$d" && ! -L "$d" ]] || return 1; rm -rf -- "$d"; }
question_duplicate() { local a b; a=$(managed_question_dir "$1" "$2") || return 1; b=$(managed_question_dir "$1" "$3") || return 1; [[ -d "$a" && ! -e "$b" ]] || { management_error 'invalid source or existing destination'; return 1; }; cp -R -- "$a" "$b"; rm -rf -- "$b/submissions"; mkdir -p "$b/submissions"; sed -i "s/^QUESTION_ID=.*/QUESTION_ID=$3/" "$b/config.conf"; }

sync_testcase_config() { local d=${1:-} count=0 f; for f in "$d/testcases"/input*.txt; do [[ -f "$f" ]] || continue; [[ -f "${f/input/output}" ]] && count=$((count+1)); done; question_update_config "$d" TEST_CASES "$count"; }
testcase_create() { local d=${1:-} n=${2:-} input=${3:-} output=${4:-} marks=${5:-}; [[ "$n" =~ ^[1-9][0-9]*$ && "$marks" =~ ^[0-9]+$ ]] || return 1; mkdir -p "$d/testcases"; [[ ! -e "$d/testcases/input$n.txt" && ! -e "$d/testcases/output$n.txt" ]] || { management_error 'test case already exists'; return 1; }; printf '%s' "$input" > "$d/testcases/input$n.txt"; printf '%s' "$output" > "$d/testcases/output$n.txt"; sync_testcase_config "$d"; local old; old=$(awk -F= '$1=="TEST_CASE_MARKS"{print $2}' "$d/config.conf" | tr -d '"'); if [[ -n "$old" ]]; then question_update_config "$d" TEST_CASE_MARKS "\"$old,$marks\""; fi; }
testcase_view() { local d=${1:-} n=${2:-}; [[ -f "$d/testcases/input$n.txt" && -f "$d/testcases/output$n.txt" ]] || return 1; printf '%s\n' '--- INPUT ---'; sed -n '1,240p' "$d/testcases/input$n.txt"; printf '%s\n' '--- EXPECTED OUTPUT ---'; sed -n '1,240p' "$d/testcases/output$n.txt"; }
testcase_import_dir() { local d=${1:-} src=${2:-} f n; [[ -d "$src" && ! -L "$src" ]] || return 1; mkdir -p "$d/testcases"; for f in "$src"/input*.txt; do [[ -f "$f" ]] || continue; n=${f##*/}; n=${n#input}; n=${n%.txt}; [[ -f "$src/output$n.txt" ]] || { management_error "missing paired output for test case $n"; return 1; }; [[ ! -e "$d/testcases/input$n.txt" && ! -e "$d/testcases/output$n.txt" ]] || { management_error "test case $n already exists"; return 1; }; cp -- "$f" "$d/testcases/input$n.txt"; cp -- "$src/output$n.txt" "$d/testcases/output$n.txt"; done; sync_testcase_config "$d"; }
testcase_update() { local d=${1:-} n=${2:-} field=${3:-} value=${4:-} target; [[ "$field" == input || "$field" == output ]] || return 1; target="$d/testcases/${field}$n.txt"; [[ -f "$target" ]] || return 1; local tmp; tmp=$(mktemp "$d/testcases/.case.XXXXXX"); printf '%s' "$value" > "$tmp" && mv -- "$tmp" "$target" || { rm -f -- "$tmp"; return 1; }; if declare -F mark_results_stale >/dev/null 2>&1; then mark_results_stale "$(basename "$(dirname "$d")")" "$(basename "$d")" || true; fi; }
testcase_delete() { local d=${1:-} n=${2:-} f i; [[ "${3:-}" == CONFIRM ]] || return 1; [[ -f "$d/testcases/input$n.txt" && -f "$d/testcases/output$n.txt" ]] || return 1; rm -f -- "$d/testcases/input$n.txt" "$d/testcases/output$n.txt"; i=1; for f in "$d/testcases"/input*.txt; do [[ -f "$f" ]] || continue; local old=${f##*/}; old=${old#input}; old=${old%.txt}; [[ "$old" == "$i" ]] || { mv -- "$f" "$d/testcases/.input$i.txt"; mv -- "$d/testcases/output$old.txt" "$d/testcases/.output$i.txt"; mv -- "$d/testcases/.input$i.txt" "$d/testcases/input$i.txt"; mv -- "$d/testcases/.output$i.txt" "$d/testcases/output$i.txt"; }; i=$((i+1)); done; sync_testcase_config "$d"; }

submission_import() { local d=${1:-} src=${2:-} base dest; [[ -f "$src" && ! -L "$src" ]] || return 1; validate_submission "${src##*/}" || return 1; mkdir -p "$d/submissions"; base=${src##*/}; dest="$d/submissions/$base"; [[ ! -e "$dest" ]] || { management_error 'submission already exists'; return 1; }; cp -- "$src" "$dest"; }
submission_import_dir() { local d=${1:-} src=${2:-} f name id imported=0 rejected=0 duplicate=0; local -A seen=(); [[ -d "$src" && ! -L "$src" ]] || return 1; mkdir -p "$d/submissions"; for f in "$src"/*; do [[ -f "$f" ]] || continue; name=${f##*/}; if ! validate_submission "$name" >/dev/null 2>&1; then rejected=$((rejected+1)); continue; fi; id=${name%%.*}; if [[ -n "${seen[$id]:-}" || -e "$d/submissions/$name" ]]; then duplicate=$((duplicate+1)); continue; fi; seen["$id"]=1; if cp -- "$f" "$d/submissions/$name"; then imported=$((imported+1)); else rejected=$((rejected+1)); fi; done; printf 'Imported: %d | Rejected: %d | Duplicate student IDs: %d\n' "$imported" "$rejected" "$duplicate"; }
submission_view() { local d=${1:-} name=${2:-}; validate_submission "$name" || return 1; [[ -f "$d/submissions/$name" ]] || return 1; sed -n '1,400p' "$d/submissions/$name"; }
submission_delete() { local d=${1:-} name=${2:-}; [[ "${3:-}" == CONFIRM ]] || return 1; validate_submission "$name" || return 1; [[ -f "$d/submissions/$name" ]] || return 1; rm -f -- "$d/submissions/$name"; }
