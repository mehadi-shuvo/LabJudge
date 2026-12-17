#!/usr/bin/env bash
set -euo pipefail

MAIN_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
APP_ROOT="$(cd "$(dirname "$MAIN_PATH")" && pwd)"
REQUESTED_WORKSPACE=''
for ((arg_index=1; arg_index<=$#; arg_index++)); do
    if [[ "${!arg_index}" == --workspace && $((arg_index + 1)) -le $# ]]; then
        next_index=$((arg_index + 1)); REQUESTED_WORKSPACE=${!next_index}; break
    fi
done
if [[ -n "$REQUESTED_WORKSPACE" ]]; then
    case "$REQUESTED_WORKSPACE" in
        ~/*) PROJECT_ROOT="$HOME/${REQUESTED_WORKSPACE#~/}";;
        /*) PROJECT_ROOT="$REQUESTED_WORKSPACE";;
        *) PROJECT_ROOT="$PWD/$REQUESTED_WORKSPACE";;
    esac
elif [[ "$APP_ROOT" == /usr/lib/labjudge || "$APP_ROOT" == */lib/labjudge ]]; then
    PROJECT_ROOT="${LABJUDGE_DATA_DIR:-$HOME/LabJudge}"
    mkdir -p "$PROJECT_ROOT"
else
    PROJECT_ROOT="$APP_ROOT"
fi
EXAM_ROOT="$PROJECT_ROOT/Exams"
mkdir -p "$PROJECT_ROOT"/{Exams,Results,logs,temp,Archives}
source "$APP_ROOT/modules/question.sh"
source "$APP_ROOT/modules/submission.sh"
source "$APP_ROOT/modules/execution.sh"
source "$APP_ROOT/modules/evaluator.sh"
source "$APP_ROOT/modules/scoring.sh"
source "$APP_ROOT/modules/report.sh"
source "$APP_ROOT/modules/batch.sh"
source "$APP_ROOT/modules/management.sh"
source "$APP_ROOT/modules/analytics.sh"
source "$APP_ROOT/modules/storage.sh"

LABJUDGE_VERSION='2.2.0'

usage() {
    cat <<'EOF'
Usage:
  ./main.sh --version
  ./main.sh --help
  ./main.sh --workspace PATH
  ./main.sh --list-exams
  ./main.sh --list-questions --exam EXAM_NAME
  ./main.sh --evaluate --exam EXAM_NAME --question NUMBER
  ./main.sh --evaluate-all --exam EXAM_NAME
  ./main.sh --import-answers --exam EXAM_NAME --question NUMBER --from DIRECTORY
  ./main.sh --create-exam NAME
  ./main.sh --exam-details NAME
  ./main.sh --analytics --exam EXAM_NAME --question NUMBER
  ./main.sh --combined --exam EXAM_NAME

Evaluation runs reviewed local submissions on the host. It is not a security sandbox.
EOF
}

list_exams() {
    local directory found=0

    [[ -d "$EXAM_ROOT" ]] || {
        printf 'Error: examination directory not found: %s\n' "$EXAM_ROOT" >&2
        return 1
    }

    for directory in "$EXAM_ROOT"/*; do
        if [[ -d "$directory" && ! -L "$directory" ]]; then
            printf '%s\n' "${directory##*/}"
            found=1
        fi
    done

    (( found )) || printf 'No examinations found.\n'
    return 0
}

interactive_menu() {
    ACTIVE_EXAM=''
    ACTIVE_QUESTION=''
    CURRENT_MENU='Main Menu'

    ui_rule() {
        printf '%s\n' '============================================================'
    }

    ui_header() {
        printf '\n'
        ui_rule
        printf '%30s\n' 'LabJudge'
        printf '%30s\n' 'Automated Programming Lab Assessment'
        ui_rule
        [[ "$CURRENT_MENU" != 'Main Menu' ]] && printf 'Section: %s\n' "$CURRENT_MENU"
        [[ -n "$ACTIVE_EXAM" ]] && printf 'Examination: %s\n' "$ACTIVE_EXAM"
        [[ -n "$ACTIVE_QUESTION" ]] && printf 'Question: %s\n' "$ACTIVE_QUESTION"
        printf '\n'
    }

    ui_ok() {
        printf '[OK] %s\n' "$*"
    }

    ui_warn() {
        printf '[WARNING] %s\n' "$*"
    }

    ui_error() {
        printf '[ERROR] %s\n' "$*" >&2
    }

    pause_read() { return 0; }
    confirm_action() {
        local answer

        printf '%s [y/N]: ' "$1"
        IFS= read -r answer || return 1
        [[ "$answer" == y || "$answer" == Y ]]
    }
    select_exam() { local -a a=() d; local n i; for d in "$EXAM_ROOT"/*; do [[ -d "$d" && ! -L "$d" ]] && a+=("${d##*/}"); done; ((${#a[@]})) || { ui_warn 'No examinations found.'; return 1; }; printf 'Select examination (B=back):\n'; for i in "${!a[@]}"; do printf '%d) %s\n' "$((i+1))" "${a[$i]}"; done; printf 'Choice: '; IFS= read -r n || return 1; [[ "$n" == B || "$n" == b ]] && return 1; [[ "$n" =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#a[@]} )) || { ui_error 'Invalid examination.'; return 1; }; ACTIVE_EXAM=${a[$((n-1))]}; ACTIVE_QUESTION=''; ui_ok "Active examination: $ACTIVE_EXAM"; }
    require_exam() { [[ -n "$ACTIVE_EXAM" && -d "$EXAM_ROOT/$ACTIVE_EXAM" && ! -L "$EXAM_ROOT/$ACTIVE_EXAM" ]] || { ui_warn 'Select an examination first.'; select_exam; }; }
    select_question() { require_exam || return 1; local -a a=() d; local n i; for d in "$EXAM_ROOT/$ACTIVE_EXAM"/QuestionsNo-*; do [[ -d "$d" && ! -L "$d" ]] && a+=("${d##*/}"); done; ((${#a[@]})) || { ui_warn 'No questions found.'; return 1; }; printf 'Select question (B=back):\n'; for i in "${!a[@]}"; do printf '%d) %s\n' "$((i+1))" "${a[$i]}"; done; printf 'Choice: '; IFS= read -r n || return 1; [[ "$n" == B || "$n" == b ]] && return 1; [[ "$n" =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#a[@]} )) || { ui_error 'Invalid question.'; return 1; }; ACTIVE_QUESTION=${a[$((n-1))]}; ui_ok "Active question: $ACTIVE_QUESTION"; }
    ensure_context() { ensure_question_context; }
    multiline_value() { local line out=''; printf '%s\n' 'Enter text; finish with a line containing only a single dot (.)' >&2; while IFS= read -r line; do [[ "$line" == . ]] && break; out+="$line"$'\n'; done; printf '%s' "$out"; }
    show_marks() { local d=$1 v allocated=0 remaining=0; load_question_config "$d/config.conf" >/dev/null 2>&1 || { ui_error 'Invalid configuration.'; return 1; }; if validate_marking_config >/dev/null 2>&1; then for v in "${TEST_CASE_WEIGHTS[@]}"; do allocated=$((allocated + v)); done; remaining=0; ui_ok 'Marking configuration is valid.'; else local total=${QUESTION_CONFIG[TOTAL_MARKS]:-0} compile=${QUESTION_CONFIG[COMPILE_MARKS]:-0}; [[ "$total" =~ ^[0-9]+$ && "$compile" =~ ^[0-9]+$ ]] && remaining=$((total - compile)); ui_warn 'Marking configuration is incomplete or invalid.'; fi; printf 'Total: %s | Compilation: %s | Test cases: %s | Allocated: %s | Remaining: %s\n' "${QUESTION_CONFIG[TOTAL_MARKS]:-?}" "${QUESTION_CONFIG[COMPILE_MARKS]:-?}" "${QUESTION_CONFIG[TEST_CASES]:-?}" "$allocated" "$remaining"; }
    exam_menu() { local c old new; while :; do CURRENT_MENU='Examination Management'; ui_header; printf '1) Create  2) List  3) Details  4) Search  5) Rename  6) Duplicate\n7) Delete  8) Archive  9) Select active examination\nB) Back  H) Home  0) Exit\nChoice: '; IFS= read -r c || return 0; case "$c" in 0) exit 0;; B|b) return;; H|h) return;; 1) printf 'Name (C cancels): '; read -r new || return 0; [[ "$new" == C || "$new" == c ]] && continue; if exam_create "$new"; then ACTIVE_EXAM=$new; ACTIVE_QUESTION=''; ui_ok 'The new examination is active.'; fi; pause_read || true;; 2) exam_list; pause_read || true;; 3) require_exam && exam_details "$ACTIVE_EXAM"; pause_read || true;; 4) printf 'Search text: '; read -r new || return 0; exam_search "$new"; pause_read || true;; 5) require_exam && { printf 'New name: '; read -r new || return 0; old=$ACTIVE_EXAM; if exam_rename "$old" "$new"; then ACTIVE_EXAM=$new; ACTIVE_QUESTION=''; fi; }; pause_read || true;; 6) require_exam && { printf 'Destination name: '; read -r new || return 0; exam_duplicate "$ACTIVE_EXAM" "$new"; }; pause_read || true;; 7) require_exam && { if confirm_action "Type the examination name to confirm deletion: $ACTIVE_EXAM"; then printf 'Confirmation text: '; read -r new || return 0; [[ "$new" == "$ACTIVE_EXAM" ]] && exam_delete "$ACTIVE_EXAM" "$new" && ACTIVE_EXAM='' && ACTIVE_QUESTION=''; fi; }; pause_read || true;; 8) require_exam && archive_create "$ACTIVE_EXAM"; pause_read || true;; 9) select_exam; pause_read || true;; *) ui_error 'Invalid choice.';; esac; done; }
    question_menu() { local c d key value new total compile time memory; while :; do CURRENT_MENU='Question Management'; ui_header; printf '1) Create  2) List  3) View  4) Update configuration\n5) Delete  6) Duplicate  7) Select active question\n8) Test cases  9) Submissions  10) Evaluate\nB) Back  H) Home  E) Change examination  0) Exit\nChoice: '; IFS= read -r c || return 0; case "$c" in 0) exit 0;; B|b|H|h) return;; E|e) select_exam;; 1) require_exam && { printf 'ID: '; read -r new || return 0; printf 'Title: '; read -r value || return 0; printf 'Total marks: '; read -r total || return 0; printf 'Compilation marks: '; read -r compile || return 0; printf 'Time limit seconds: '; read -r time || return 0; printf 'Memory limit MB: '; read -r memory || return 0; question_create "$ACTIVE_EXAM" "$new" "$value" "$total" "$compile" "$time" "$memory" && ACTIVE_QUESTION="QuestionsNo-$new"; }; pause_read || true;; 2) require_exam && question_list "$ACTIVE_EXAM"; pause_read || true;; 3) ensure_context && question_view "$ACTIVE_EXAM" "$ACTIVE_QUESTION"; pause_read || true;; 4) ensure_context && { printf 'Configuration key: '; read -r key || return 0; printf 'Value (C cancels): '; read -r value || return 0; [[ "$value" == C || "$value" == c ]] || question_update_config "$EXAM_ROOT/$ACTIVE_EXAM/$ACTIVE_QUESTION" "$key" "$value"; }; pause_read || true;; 5) ensure_context && { confirm_action "Delete $ACTIVE_QUESTION?" && question_delete "$ACTIVE_EXAM" "${ACTIVE_QUESTION#QuestionsNo-}" CONFIRM && ACTIVE_QUESTION=''; }; pause_read || true;; 6) ensure_context && { printf 'Destination question ID: '; read -r new || return 0; question_duplicate "$ACTIVE_EXAM" "${ACTIVE_QUESTION#QuestionsNo-}" "$new"; }; pause_read || true;; 7) select_question; pause_read || true;; 8) testcase_menu;; 9) submission_menu;; 10) evaluation_menu;; *) ui_error 'Invalid choice.';; esac; done; }
    testcase_menu() { local c d n field value; while :; do ensure_context || return; d="$EXAM_ROOT/$ACTIVE_EXAM/$ACTIVE_QUESTION"; CURRENT_MENU='Test Case Management'; ui_header; show_marks "$d"; printf '1) Create  2) List  3) View  4) Update input  5) Update output\n6) Update marks  7) Delete  8) Import directory  9) Validate\nB) Back  H) Home  E) Change examination  Q) Change question  0) Exit\nChoice: '; IFS= read -r c || return 0; case "$c" in 0) exit 0;; B|b|H|h) return;; E|e) select_exam;; Q|q) select_question;; 1) printf 'New test-case number: '; read -r n || return 0; printf 'Input:\n'; value=$(multiline_value); printf 'Expected output:\n'; local output; output=$(multiline_value); printf 'Marks: '; read -r field || return 0; testcase_create "$d" "$n" "$value" "$output" "$field" && ui_ok "Test case count updated.";; 2) ls -1 "$d/testcases"/input*.txt 2>/dev/null | sed 's#^.*/input##;s#\.txt$##' || true;; 3) printf 'Test-case number: '; read -r n || return 0; testcase_view "$d" "$n";; 4|5) printf 'Test-case number: '; read -r n || return 0; [[ "$c" == 4 ]] && field=input || field=output; value=$(multiline_value); testcase_update "$d" "$n" "$field" "$value";; 6) ui_warn 'Enter the complete comma-separated TEST_CASE_MARKS value to preserve teacher-defined allocation.'; printf 'TEST_CASE_MARKS: '; read -r value || return 0; question_update_config "$d" TEST_CASE_MARKS "$value";; 7) printf 'Test-case number: '; read -r n || return 0; confirm_action "Delete test case $n?" && testcase_delete "$d" "$n" CONFIRM;; 8) printf 'Source directory: '; read -r value || return 0; testcase_import_dir "$d" "$value";; 9) load_question_config "$d/config.conf" && validate_question_config && validate_testcases "$d" && validate_marking_config && ui_ok 'Question is ready for evaluation.' || ui_error 'Question is not ready.';; *) ui_error 'Invalid choice.';; esac; pause_read || true; done; }
    submission_menu() { local c d src name; while :; do ensure_context || return; d="$EXAM_ROOT/$ACTIVE_EXAM/$ACTIVE_QUESTION"; CURRENT_MENU='Submission Management'; ui_header; printf '1) List  2) Import file  3) Import directory  4) View source\n5) Search student ID  6) Delete submission  7) Delete all\nB) Back  H) Home  E) Change examination  Q) Change question  0) Exit\nChoice: '; IFS= read -r c || return 0; case "$c" in 0) exit 0;; B|b|H|h) return;; E|e) select_exam;; Q|q) select_question;; 1) list_submissions "$d" || true;; 2) printf 'Source path (C cancels): '; read -r src || return 0; [[ "$src" == C || "$src" == c ]] || submission_import "$d" "$src";; 3) printf 'Directory path: '; read -r src || return 0; submission_import_dir "$d" "$src";; 4) printf 'Filename: '; read -r name || return 0; submission_view "$d" "$name";; 5) printf 'Student ID: '; read -r name || return 0; find "$d/submissions" -maxdepth 1 -type f -name "$name.*" -printf '%f\n' 2>/dev/null;; 6) printf 'Filename: '; read -r name || return 0; confirm_action "Delete $name?" && submission_delete "$d" "$name" CONFIRM;; 7) confirm_action 'Delete every submission for the active question?' && find "$d/submissions" -type f -delete;; *) ui_error 'Invalid choice.';; esac; pause_read || true; done; }
    evaluation_menu() { ensure_context || return; local d="$EXAM_ROOT/$ACTIVE_EXAM/$ACTIVE_QUESTION"; ui_header; printf 'Question: %s\n' "$ACTIVE_QUESTION"; load_question_config "$d/config.conf" && validate_question_config && validate_testcases "$d" && validate_marking_config || { ui_error 'Question is incomplete or invalid; evaluation cancelled.'; pause_read || true; return; }; scan_submissions "$d" >/dev/null 2>&1 || true; printf 'Valid submissions: %d | Rejected: %d\nStart evaluation? [y/N]: ' "${#VALID_SUBMISSIONS[@]}" "${#INVALID_SUBMISSIONS[@]}"; local answer; read -r answer || return; [[ "$answer" == y || "$answer" == Y ]] || { ui_warn 'Evaluation cancelled.'; return; }; process_question "$PROJECT_ROOT" "$ACTIVE_EXAM" "$ACTIVE_QUESTION"; ui_ok "Results: ${REPORT_FILE:-unknown}"; ui_ok "Log: ${BATCH_LOG_FILE:-unknown}"; pause_read || true; }
    results_menu() { ensure_context || return; local c file; file=$(analytics_detail_file "$ACTIVE_EXAM" "$ACTIVE_QUESTION"); while :; do ui_header; printf '1) Question results  2) Detailed results  3) Analytics\n4) Combined results  5) View combined  6) Search student\nB) Back  H) Home  E) Change examination  Q) Change question  0) Exit\nChoice: '; read -r c || return; case "$c" in 0) exit 0;; B|b|H|h) return;; E|e) select_exam;; Q|q) select_question;; 1) [[ -f "${PROJECT_ROOT}/Results/$ACTIVE_EXAM/Question-${ACTIVE_QUESTION#QuestionsNo-}.csv" ]] && sed -n '1,240p' "${PROJECT_ROOT}/Results/$ACTIVE_EXAM/Question-${ACTIVE_QUESTION#QuestionsNo-}.csv" || ui_warn 'No result report.';; 2) [[ -f "$file" ]] && sed -n '1,240p' "$file" || ui_warn 'No detailed result.';; 3) question_analytics "$file" || true;; 4) combined_results "$ACTIVE_EXAM";; 5) [[ -f "${PROJECT_ROOT}/Results/$ACTIVE_EXAM/Combined.csv" ]] && sed -n '1,240p' "${PROJECT_ROOT}/Results/$ACTIVE_EXAM/Combined.csv" || ui_warn 'No combined result.';; 6) printf 'Student ID: '; read -r c || return; question_analytics "$file" "$c" || true;; *) ui_error 'Invalid choice.';; esac; pause_read || true; done; }
    results_menu() {
        ensure_context || return
        local c file result_file combined_file qdir title
        qdir="$EXAM_ROOT/$ACTIVE_EXAM/$ACTIVE_QUESTION"
        file=$(analytics_detail_file "$ACTIVE_EXAM" "$ACTIVE_QUESTION")
        result_file="$PROJECT_ROOT/Results/$ACTIVE_EXAM/Question-${ACTIVE_QUESTION#QuestionsNo-}.csv"
        combined_file="$PROJECT_ROOT/Results/$ACTIVE_EXAM/Combined.csv"
        load_question_config "$qdir/config.conf" >/dev/null 2>&1 || true
        title=${QUESTION_CONFIG[QUESTION_TITLE]:-$ACTIVE_QUESTION}
        while :; do
            CURRENT_MENU='View Results'; ui_header
            printf 'Question: %s\nMarks: %s | Compilation: %s | Test cases: %s\n\n' "$title" "${QUESTION_CONFIG[TOTAL_MARKS]:-—}" "${QUESTION_CONFIG[COMPILE_MARKS]:-—}" "${QUESTION_CONFIG[TEST_CASES]:-—}"
            printf '1. Question Results\n2. Individual Student Details\n3. Combined Examination Results\n4. Result Statistics\n5. Previous Evaluation History\n0. Back\nChoice: '
            IFS= read -r c || return
            case "$c" in
                0) return;;
                1) display_question_results "$result_file" || true;;
                2) display_detailed_results "$file" || true;;
                3) if [[ -f "$combined_file" ]]; then display_combined_results "$combined_file"; else combined_results "$ACTIVE_EXAM" >/dev/null && display_combined_results "$combined_file"; fi;;
                4) question_analytics "$file" || true;;
                5) history_list;;
                *) ui_error 'Invalid choice.';;
            esac
        done
    }
    evaluation_menu() {
        ensure_context || return
        local d="$EXAM_ROOT/$ACTIVE_EXAM/$ACTIVE_QUESTION" answer title
        load_question_config "$d/config.conf" >/dev/null 2>&1 || true
        title=${QUESTION_CONFIG[QUESTION_TITLE]:-$ACTIVE_QUESTION}
        CURRENT_MENU='Start Evaluation'; ui_header
        printf 'Examination: %s\nQuestion: %s\nTitle: %s\nMarks: %s | Compilation: %s | Test cases: %s\n' "$ACTIVE_EXAM" "$ACTIVE_QUESTION" "$title" "${QUESTION_CONFIG[TOTAL_MARKS]:-—}" "${QUESTION_CONFIG[COMPILE_MARKS]:-—}" "${QUESTION_CONFIG[TEST_CASES]:-—}"
        load_question_config "$d/config.conf" && validate_question_config && validate_testcases "$d" && validate_marking_config || { ui_error 'Question is incomplete or invalid; evaluation cancelled.'; return; }
        scan_submissions "$d" >/dev/null 2>&1 || true
        printf 'Valid submissions: %d | Rejected: %d\nStart evaluation? [y/N]: ' "${#VALID_SUBMISSIONS[@]}" "${#INVALID_SUBMISSIONS[@]}"
        IFS= read -r answer || return
        [[ "$answer" == y || "$answer" == Y ]] || { ui_warn 'Evaluation cancelled.'; return; }
        process_question "$PROJECT_ROOT" "$ACTIVE_EXAM" "$ACTIVE_QUESTION"
        ui_ok "Results: ${REPORT_FILE:-unknown}"; ui_ok "Log: ${BATCH_LOG_FILE:-unknown}"
    }
    storage_menu() { local c; while :; do ui_header; printf '1) Usage  2) Clean temporary files  3) Old logs 4) Create archive\n5) List archives  6) Restore archive  7) Delete archive\n8) Remove source data (results preserved)\nB) Back  H) Home  0) Exit\nChoice: '; read -r c || return; case "$c" in 0) exit 0;; B|b|H|h) return;; 1) storage_usage "$PROJECT_ROOT";; 2) confirm_action 'Clean temporary files?' && storage_clean_temp "$PROJECT_ROOT";; 3) storage_clean_logs "$PROJECT_ROOT" 30;; 4) require_exam && archive_create "$ACTIVE_EXAM";; 5) archive_list;; 6) printf 'Archive filename: '; read -r c || return; archive_restore "$c";; 7) printf 'Archive filename: '; read -r c || return; confirm_action "Permanently delete $c?" && archive_delete "$c" CONFIRM;; 8) require_exam && confirm_action 'Remove submissions and test cases while preserving results?' && source_cleanup "$ACTIVE_EXAM";; *) ui_error 'Invalid choice.';; esac; pause_read || true; done; }
    history_menu() { local c; while :; do ui_header; printf '1) List runs  2) View run/log  B) Back  H) Home  0) Exit\nChoice: '; read -r c || return; case "$c" in 0) exit 0;; B|b|H|h) return;; 1) history_list;; 2) printf 'Log filename: '; read -r c || return; history_view "$c";; *) ui_error 'Invalid choice.';; esac; pause_read || true; done; }
    system_menu() { ui_header; printf 'Application version: %s\nOS: ' "$LABJUDGE_VERSION"; uname -srm; printf 'Bash: %s\nGCC: ' "$BASH_VERSION"; gcc --version 2>/dev/null | head -n1 || true; printf 'G++: '; g++ --version 2>/dev/null | head -n1 || true; printf 'Dependencies:\n'; for c in bash gcc g++ timeout awk cmp tar dpkg-deb; do command -v "$c" >/dev/null 2>&1 && printf '  [OK] %s\n' "$c" || printf '  [MISSING] %s\n' "$c"; done; printf 'Application: %s\nUser data: %s\n' "$APP_ROOT" "$PROJECT_ROOT"; storage_usage "$PROJECT_ROOT"; pause_read || true; }
    add_question_wizard() {
        local id=${1:-} title description total compile time memory languages cases marks input output i; [[ -n "$ACTIVE_EXAM" ]] || return 1
        [[ -n "$id" ]] || { printf 'Question number: '; read -r id || return 1; }
        printf 'Question title (C cancels): '; read -r title || return 1; [[ "$title" == C || "$title" == c ]] && return 1
        printf 'Optional description: '; read -r description || return 1
        printf 'Total marks: '; read -r total || return 1; printf 'Compilation marks [0]: '; read -r compile || return 1; compile=${compile:-0}
        printf 'Time limit seconds [2]: '; read -r time || return 1; time=${time:-2}; printf 'Memory limit MB [128]: '; read -r memory || return 1; memory=${memory:-128}
        printf 'Allowed languages [C,C++,Bash]: '; read -r languages || return 1; languages=${languages:-C,C++,Bash}; printf 'Number of test cases: '; read -r cases || return 1
        [[ "$cases" =~ ^[1-9][0-9]*$ ]] || { ui_error 'Test-case count must be positive.'; return 1; }
        question_create "$ACTIVE_EXAM" "$id" "$title" "$total" "$compile" "$time" "$memory" || return 1
        local qdir="$EXAM_ROOT/$ACTIVE_EXAM/QuestionsNo-$id"; question_update_config "$qdir" QUESTION_DESCRIPTION "$description"; question_update_config "$qdir" ALLOWED_LANGUAGES "$languages"; question_update_config "$qdir" TEST_CASES "$cases"
        local remainder=$((total - compile)); printf 'Test-case marks (comma-separated, or E for equal): '; read -r marks || return 1
        if [[ "$marks" == E || "$marks" == e || -z "$marks" ]]; then (( remainder % cases == 0 )) || { ui_error 'Equal distribution is not exact; enter custom marks.'; return 1; }; marks=''; for ((i=0; i<cases; i++)); do [[ -n "$marks" ]] && marks+=','; marks+=$((remainder / cases)); done; fi
        question_update_config "$qdir" TEST_CASE_MARKS "\"$marks\""
        for ((i=1; i<=cases; i++)); do printf 'Test case %d input:\n' "$i"; input=$(multiline_value); printf 'Test case %d expected output:\n' "$i"; output=$(multiline_value); testcase_create "$qdir" "$i" "$input" "$output" 0 || return 1; done
        question_update_config "$qdir" TEST_CASE_MARKS "\"$marks\""; ACTIVE_QUESTION="QuestionsNo-$id"; ui_ok "Question $ACTIVE_QUESTION created."; show_marks "$qdir" || true
    }
    create_exam_wizard() {
        local name count i total=0; printf 'New examination name (C cancels): '; read -r name || return 1; [[ "$name" == C || "$name" == c ]] && return 1; exam_create "$name" || return 1; ACTIVE_EXAM=$name; ACTIVE_QUESTION=''; printf 'Number of questions: '; read -r count || return 1; [[ "$count" =~ ^[1-9][0-9]*$ ]] || { ui_error 'Question count must be positive.'; return 1; }; for ((i=1; i<=count; i++)); do printf '\nConfiguring question %d of %d\n' "$i" "$count"; add_question_wizard "$i" || return 1; load_question_config "$EXAM_ROOT/$name/QuestionsNo-$i/config.conf"; total=$((total + ${QUESTION_CONFIG[TOTAL_MARKS]:-0})); done; printf '\nExamination ready: %s | Questions: %d | Total marks: %d\n' "$name" "$count" "$total"; }
    ensure_question_context() { require_exam || return 1; if [[ -n "$ACTIVE_QUESTION" && -d "$EXAM_ROOT/$ACTIVE_EXAM/$ACTIVE_QUESTION" ]]; then return 0; fi; local found=0 d; for d in "$EXAM_ROOT/$ACTIVE_EXAM"/QuestionsNo-*; do [[ -d "$d" && ! -L "$d" ]] && found=1; done; if (( ! found )); then ui_warn 'This examination has no questions.'; if confirm_action 'Create the first question now?'; then add_question_wizard 1 || return 1; else return 1; fi; else select_question || return 1; fi; }
    manage_existing_menu() { local c name; while :; do require_exam || return; CURRENT_MENU='Manage Existing Exams'; ui_header; printf '1. View Exam Details\n2. Add Question\n3. Manage Questions\n4. Manage Test Cases\n5. Manage Student Answers\n6. Rename Exam\n7. Duplicate Exam\n8. Delete Exam\n0. Back\nChoice: '; read -r c || return; case "$c" in 0) return;; 1) exam_details "$ACTIVE_EXAM";; 2) add_question_wizard;; 3) question_menu;; 4) testcase_menu;; 5) submission_menu;; 6) printf 'New name: '; read -r name || return; if exam_rename "$ACTIVE_EXAM" "$name"; then ACTIVE_EXAM=$name; ACTIVE_QUESTION=''; fi;; 7) printf 'Destination name: '; read -r name || return; exam_duplicate "$ACTIVE_EXAM" "$name";; 8) if confirm_action "Type $ACTIVE_EXAM to confirm deletion"; then printf 'Confirmation: '; read -r name || return; [[ "$name" == "$ACTIVE_EXAM" ]] && exam_delete "$ACTIVE_EXAM" "$name" && ACTIVE_EXAM='' && ACTIVE_QUESTION=''; fi;; *) ui_error 'Invalid choice.';; esac; done; }
    import_answers_menu() { local source; require_exam || return; ensure_question_context || return; printf 'Student answer directory (C cancels): '; read -r source || return; [[ "$source" == C || "$source" == c ]] && return; submission_import_dir "$EXAM_ROOT/$ACTIVE_EXAM/$ACTIVE_QUESTION" "$source"; if confirm_action 'Start evaluation for this question now?'; then evaluation_menu; fi; }
    evaluate_all_questions() { local d q; require_exam || return 1; for d in "$EXAM_ROOT/$ACTIVE_EXAM"/QuestionsNo-*; do [[ -d "$d" ]] || continue; q=${d##*/}; prepare_question "$d" >/dev/null 2>&1 && validate_marking_config >/dev/null 2>&1 || { ui_warn "Skipping incomplete $q"; continue; }; process_question "$PROJECT_ROOT" "$ACTIVE_EXAM" "$q" || return 1; done; }
    start_evaluation_menu() { local c; ensure_question_context || return; ui_header; printf '1. Evaluate active question\n2. Evaluate all ready questions\n0. Back\nChoice: '; read -r c || return; case "$c" in 1) evaluation_menu;; 2) if confirm_action "Start evaluation for all ready questions in $ACTIVE_EXAM?"; then evaluate_all_questions; fi;; 0) return;; *) ui_error 'Invalid choice.';; esac; }
    while :; do CURRENT_MENU='Main Menu'; ui_header; local has_exam=0 d; for d in "$EXAM_ROOT"/*; do [[ -d "$d" && ! -L "$d" ]] && has_exam=1; done; (( has_exam )) || ui_warn 'No examinations found. Choose Create New Exam to begin.'; printf '1. Create New Exam\n2. Manage Existing Exams\n3. Import Student Answers\n4. Start Evaluation\n5. View Results\n6. Storage & Settings\n0. Exit\nChoice: '; local choice; IFS= read -r choice || return 0; case "$choice" in 1) create_exam_wizard;; 2) if [[ -n "$ACTIVE_EXAM" && -d "$EXAM_ROOT/$ACTIVE_EXAM" ]]; then manage_existing_menu; else select_exam && manage_existing_menu; fi;; 3) import_answers_menu;; 4) start_evaluation_menu;; 5) results_menu;; 6) storage_menu;; 0) return 0;; *) ui_error 'Invalid choice.';; esac; done
}

action=''; exam_name=''; question_number=''; action_arg=''; action_arg2=''
if (($# == 0)); then interactive_menu; exit 0; fi
while (($#)); do
    case "$1" in
        --version) printf '%s\n' "$LABJUDGE_VERSION"; exit 0;;
        --help) usage; exit 0;;
        --workspace) (($# >= 2)) || { printf 'Error: --workspace requires a path\n' >&2; exit 2; }; shift 2;;
        --list-exams) action=list-exams; shift;;
        --list-questions) action=list-questions; shift;;
        --evaluate) action=evaluate; shift;;
        --evaluate-all) action=evaluate-all; shift;;
        --import-answers) action=import-answers; shift;;
        --from) (($# >= 2)) || { printf 'Error: --from requires a directory\n' >&2; exit 2; }; action_arg=$2; shift 2;;
        --create-exam) action=create-exam; (($# >= 2)) || exit 2; action_arg=$2; shift 2;;
        --exam-details) action=exam-details; (($# >= 2)) || exit 2; action_arg=$2; shift 2;;
        --rename-exam) action=rename-exam; (($# >= 3)) || exit 2; action_arg=$2; action_arg2=$3; shift 3;;
        --duplicate-exam) action=duplicate-exam; (($# >= 3)) || exit 2; action_arg=$2; action_arg2=$3; shift 3;;
        --delete-exam) action=delete-exam; (($# >= 3)) || exit 2; action_arg=$2; action_arg2=$3; shift 3;;
        --analytics) action=analytics; shift;;
        --combined) action=combined; shift;;
        --history) action=history; shift;;
        --storage) action=storage; shift;;
        --archive) action=archive; shift;;
        --restore) action=restore; (($# >= 2)) || exit 2; action_arg=$2; shift 2;;
        --exam) (($# >= 2)) || { printf 'Error: --exam requires a value\n' >&2; exit 2; }; exam_name=$2; shift 2;;
        --question) (($# >= 2)) || { printf 'Error: --question requires a value\n' >&2; exit 2; }; question_number=$2; shift 2;;
        *) printf 'Error: unknown option: %s\n' "$1" >&2; usage >&2; exit 2;;
    esac
done

case "$action" in
    '') interactive_menu;;
    list-exams) list_exams;;
    create-exam) exam_create "$action_arg";;
    exam-details) exam_details "$action_arg";;
    rename-exam) exam_rename "$action_arg" "$action_arg2";;
    duplicate-exam) exam_duplicate "$action_arg" "$action_arg2";;
    delete-exam) exam_delete "$action_arg" "$action_arg2";;
    analytics) [[ -n "$exam_name" && -n "$question_number" ]] || exit 2; question_analytics "$(analytics_detail_file "$exam_name" "QuestionsNo-$question_number")";;
    combined) [[ -n "$exam_name" ]] || exit 2; combined_results "$exam_name";;
    import-answers)
        [[ -n "$exam_name" && "$question_number" =~ ^[0-9]+$ && -n "$action_arg" ]] || { printf 'Error: --exam, --question, and --from are required\n' >&2; exit 2; }
        submission_import_dir "$EXAM_ROOT/$exam_name/QuestionsNo-$question_number" "$action_arg";;
    evaluate-all)
        [[ "$exam_name" =~ ^[A-Za-z0-9_.-]+$ ]] || { printf 'Error: valid --exam is required\n' >&2; exit 2; }
        for question_dir in "$EXAM_ROOT/$exam_name"/QuestionsNo-*; do [[ -d "$question_dir" ]] || continue; process_question "$PROJECT_ROOT" "$exam_name" "${question_dir##*/}" || true; done;;
    history) history_list;;
    storage) storage_usage "$PROJECT_ROOT";;
    archive) [[ -n "$exam_name" ]] || exit 2; archive_create "$exam_name";;
    restore) (($# == 0)) || true; archive_restore "$action_arg";;
    list-questions)
        [[ -n "$exam_name" ]] || { printf 'Error: --exam is required\n' >&2; exit 2; }
        list_questions "$EXAM_ROOT/$exam_name";;
    evaluate)
        [[ "$exam_name" =~ ^[A-Za-z0-9_.-]+$ && "$question_number" =~ ^[0-9]+$ ]] || { printf 'Error: valid --exam and numeric --question are required\n' >&2; exit 2; }
        printf 'Warning: local host execution is intended only for trusted, instructor-reviewed submissions.\n'
        process_question "$PROJECT_ROOT" "$exam_name" "QuestionsNo-$question_number";;
    *) usage >&2; exit 2;;
esac
