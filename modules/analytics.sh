#!/usr/bin/env bash
set -euo pipefail

analytics_error() { printf 'Error: %s\n' "$*" >&2; }
analytics_separator() { printf '%s\n' '------------------------------------------------------------'; }
analytics_status_display() {
    local row_status=${1:-Unknown}
    local label=${1:-Unknown}

    case "$row_status" in
        PASS) label='Accepted' ;;
        FAIL|WRONG_ANSWER) label='Wrong Answer' ;;
        COMPILE_ERROR) label='Compilation Error' ;;
        SYNTAX_ERROR) label='Syntax Error' ;;
        RUNTIME_ERROR) label='Runtime Error' ;;
        TIMEOUT) label='Timeout' ;;
    esac

    if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
        case "$row_status" in
            PASS) printf '\033[32m%s\033[0m' "$label" ;;
            PARTIAL) printf '\033[33m%s\033[0m' "$label" ;;
            *) printf '\033[31m%s\033[0m' "$label" ;;
        esac
    else
        printf '%s' "$label"
    fi
}
display_question_results() {
    local file=${1:-}
    local student _ language obtained total row_status

    [[ -f "$file" ]] || {
        analytics_error 'result report not found'
        return 1
    }

    analytics_separator
    printf '%-18s %-10s %-12s %-12s %s\n' \
        'Student ID' 'Language' 'Obtained' 'Total' 'Status'
    analytics_separator

    while IFS=, read -r student language obtained total row_status; do
        [[ "$student" == Student_ID ]] && continue
        student=${student//\"/}
        language=${language//\"/}
        obtained=${obtained//\"/}
        total=${total//\"/}
        row_status=${row_status//\"/}
        printf '%-18s %-10s %6s       %6s       ' \
            "$student" "$language" "$obtained" "$total"
        analytics_status_display "$row_status"
        printf '\n'
    done < "$file"

    analytics_separator
}
display_detailed_results() {
    local file=${1:-} _run _timestamp _exam _qid student language _compile _cm case_id case_status obtained maximum duration exit_status _diagnostic _total _max _pct final _stale
    [[ -f "$file" ]] || { analytics_error 'detailed result report not found'; return 1; }
    analytics_separator; printf '%-16s %-8s %-8s %-12s %-10s %-10s %s\n' 'Student ID' 'Lang' 'Case' 'Case Marks' 'Duration' 'Exit' 'Status'; analytics_separator
    while IFS=, read -r _run _timestamp _exam _qid student language _compile _cm case_id case_status obtained maximum duration exit_status _diagnostic _total _max _pct final _stale; do
        [[ "$student" == Student_ID ]] && continue
        student=${student//\"/}; language=${language//\"/}; case_status=${case_status//\"/}; obtained=${obtained//\"/}; maximum=${maximum//\"/}; duration=${duration//\"/}; exit_status=${exit_status//\"/}
        printf '%-16s %-8s %4s     %s/%s       %8s ms %4s     ' "$student" "$language" "$case_id" "$obtained" "$maximum" "${duration:-—}" "${exit_status:-—}"; analytics_status_display "$case_status"; printf '\n'
    done < "$file"
    analytics_separator
}
display_combined_results() {
    local file=${1:-} header line student; [[ -f "$file" ]] || { analytics_error 'combined result report not found'; return 1; }
    analytics_separator; IFS= read -r header < "$file"; printf '%s\n' "$header" | awk -F, '{for (i=1;i<=NF;i++) printf "%-16s", $i; print ""}'; analytics_separator
    tail -n +2 "$file" | while IFS= read -r line; do printf '%s\n' "$line" | awk -F, '{for (i=1;i<=NF;i++) printf "%-16s", $i; print ""}'; done
    analytics_separator
}
detail_header() { printf 'Run_ID,Timestamp,Examination,Question_ID,Student_ID,Language,Compile_Status,Compilation_Marks,Test_Case_ID,Test_Case_Status,Obtained_Marks,Maximum_Marks,Duration_ms,Exit_Status,Diagnostic,Total_Obtained,Total_Marks,Percentage,Final_Status,Stale\n'; }
analytics_detail_file() { local e=${1:-} q=${2:-}; printf '%s/Results/%s/Question-%s.detailed.csv' "${PROJECT_ROOT:-.}" "$e" "${q#QuestionsNo-}"; }
persist_detailed_result() {
    local exam=${1:-} q=${2:-} run=${3:-} source=${4:-} file student lang i status obtained max diag duration exitcode stale='NO'; local -n r="$5"; file=$(analytics_detail_file "$exam" "$q"); mkdir -p "${file%/*}"; [[ -f "$file" ]] || detail_header > "$file"; student=${r[STUDENT_ID]:-}; lang=${r[LANGUAGE]:-}; for i in $(seq 1 "${r[TEST_CASES_TOTAL]:-0}"); do status=${r[TEST_CASE_${i}_STATUS]:-UNKNOWN}; obtained=0; max=${r[TEST_CASE_${i}_MAX]:-0}; [[ "$status" == PASS ]] && obtained=$max; diag=${r[TEST_CASE_${i}_ERROR]:-}; duration=${r[TEST_CASE_${i}_DURATION_MS]:-}; exitcode=${r[TEST_CASE_${i}_EXIT_STATUS]:-}; diag=$(printf '%s' "$diag" | sed 's/"/""/g'); printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,"%s",%s,%s,%s,%s,%s\n' "$run" "$(date -Is)" "$exam" "${q#QuestionsNo-}" "$student" "$lang" "${r[COMPILE_STATUS]:-}" "${r[COMPILE_MARKS]:-0}" "$i" "$status" "$obtained" "$max" "$duration" "$exitcode" "$diag" "${r[TOTAL_OBTAINED]:-0}" "${r[TOTAL_MARKS]:-0}" "${r[PERCENTAGE]:-0.00}" "${r[EVALUATION_STATUS]:-SYSTEM_ERROR}" "$stale" >> "$file"; done
}
mark_results_stale() { local e=${1:-} q=${2:-} f; f=$(analytics_detail_file "$e" "$q"); [[ -f "$f" ]] || return 0; awk -F, 'NR==1{print; next} {sub(/NO$/,"YES"); print}' "$f" > "$f.tmp" && mv -- "$f.tmp" "$f"; }
question_analytics_raw() {
    local file=${1:-} student_filter=${2:-} status_filter=${3:-} sort_mode=${4:-} line sid status marks total=0 accepted=0 partial=0 wrong=0 compile=0 runtime=0 timeout=0 system=0 sum=0 high=0 low=0 valid=0; [[ -f "$file" ]] || { analytics_error 'detailed result file not found'; return 1; }; while IFS=, read -r _ _ _ _ sid _ _ _ _ status _ _ _ _ _ marks _ _ _ _ _; do [[ "$sid" == Student_ID ]] && continue; [[ -n "$student_filter" && "$sid" != "$student_filter" ]] && continue; [[ -n "$status_filter" && "$status" != "$status_filter" ]] && continue; total=$((total+1)); case "$status" in PASS) accepted=$((accepted+1));; PARTIAL) partial=$((partial+1));; WRONG_ANSWER|FAIL) wrong=$((wrong+1));; COMPILE_ERROR|SYNTAX_ERROR) compile=$((compile+1));; RUNTIME_ERROR|EXECUTION_ERROR) runtime=$((runtime+1));; TIMEOUT) timeout=$((timeout+1));; SYSTEM_ERROR) system=$((system+1));; esac; [[ "$marks" =~ ^[0-9]+$ ]] || continue; sum=$((sum+marks)); if (( valid==0 || marks>high )); then high=$marks; fi; if (( valid==0 || marks<low )); then low=$marks; fi; valid=$((valid+1)); done < "$file"; local avg='0.00' rate='0.00'; (( valid )) && avg=$(awk -v s="$sum" -v n="$valid" 'BEGIN{printf "%.2f",s/n}'); (( total )) && rate=$(awk -v a="$accepted" -v n="$total" 'BEGIN{printf "%.2f",100*a/n}'); printf 'Evaluated: %d\nAccepted: %d\nPartial: %d\nWrong answer: %d\nCompilation/syntax errors: %d\nRuntime errors: %d\nTimeouts: %d\nSystem errors: %d\nHighest marks: %d\nLowest marks: %d\nAverage marks: %s\nAcceptance rate: %s%%\n' "$total" "$accepted" "$partial" "$wrong" "$compile" "$runtime" "$timeout" "$system" "$high" "$low" "$avg" "$rate"
}
question_analytics() { analytics_separator; printf '%-30s\n' 'Question Statistics'; analytics_separator; question_analytics_raw "$@"; analytics_separator; }
combined_results() {
    local exam=${1:-} out q f header student marks max total avail pct complete rank; out=${2:-}; [[ -n "$out" ]] || out="${PROJECT_ROOT:-.}/Results/$exam/Combined.csv"; mkdir -p "${out%/*}"
    local -a questions=(); declare -A students=() values=() maxima=()
    for f in "${PROJECT_ROOT:-.}/Results/$exam"/Question-*.csv; do
        [[ -f "$f" && "${f##*/}" =~ ^Question-[0-9]+\.csv$ ]] || continue
        q=${f##*/}; q=${q#Question-}; q=${q%.csv}; questions+=("$q"); max=$(awk -F, 'NR==2 {gsub(/"/,"",$4); print $4; exit}' "$f"); maxima["$q"]=${max:-0}
        while IFS=, read -r student _ marks _ _; do
            [[ "$student" == Student_ID ]] && continue
            student=${student//\"/}; marks=${marks//\"/}; students["$student"]=1; values["$student|$q"]=${marks:-0}
        done < "$f"
    done
    header='Student_ID'; for q in "${questions[@]}"; do header="$header,Question_$q"; done
    printf '%s,Total_Obtained,Total_Available,Percentage,Completeness,Rank\n' "$header" > "$out"; rank=0
    while IFS= read -r student; do
        [[ -n "$student" ]] || continue; row=''; total=0; avail=0; complete=1
        for q in "${questions[@]}"; do
            max=${maxima[$q]:-0}; avail=$((avail + max)); if [[ -v "values[$student|$q]" ]]; then marks=${values[$student|$q]}; row="$row,$marks"; total=$((total + marks)); else row="$row,"; complete=0; fi
        done
        pct='0.00'; (( avail > 0 )) && pct=$(awk -v a="$total" -v b="$avail" 'BEGIN{printf "%.2f",100*a/b}'); [[ "$complete" == 1 ]] && complete='COMPLETE' || complete='INCOMPLETE'; rank=$((rank+1)); printf '%s%s,%s,%s,%s,%s,%s\n' "$student" "$row" "$total" "$avail" "$pct" "$complete" "$rank" >> "$out"
    done < <(printf '%s\n' "${!students[@]}" | sort)
    printf '%s\n' "$out"
}
history_list() { find "${PROJECT_ROOT:-.}/logs" -maxdepth 1 -type f -name 'evaluation-*.log' -printf '%f\n' 2>/dev/null | sort; }
history_view() { local f=${1:-}; [[ "$f" != */* ]] && f="${PROJECT_ROOT:-.}/logs/$f"; [[ -f "$f" ]] || return 1; sed -n '1,240p' "$f"; }
