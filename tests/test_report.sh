#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/modules/report.sh"
WORK_DIR="$ROOT_DIR/temp/report-tests-$$"; trap 'rm -rf "$WORK_DIR"' EXIT
fail() { printf 'Test failure: %s\n' "$*" >&2; exit 1; }
mkdir -p "$WORK_DIR"
initialize_results_directory Exam "$WORK_DIR/Results" || fail 'results directory initialization failed'
[[ -d "$WORK_DIR/Results/Exam" ]] || fail 'results directory missing'
write_csv_header "$WORK_DIR/Results/Exam/Question-1.csv" || fail 'header write failed'
[[ "$(<"$WORK_DIR/Results/Exam/Question-1.csv")" == 'Student_ID,Language,Obtained_Marks,Total_Marks,Status' ]] || fail 'header incorrect'

declare -gA RESULT_ONE=([STUDENT_ID]=221002001 [SOURCE_FILE]=student.c [LANGUAGE]=C [TOTAL_OBTAINED]=20 [TOTAL_MARKS]=20 [EVALUATION_STATUS]=PASSED)
append_student_result "$WORK_DIR/Results/Exam/Question-1.csv" RESULT_ONE || fail 'single result append failed'
[[ $(wc -l < "$WORK_DIR/Results/Exam/Question-1.csv") -eq 2 ]] || fail 'single result row missing'

declare -gA RESULT_CPP=([STUDENT_ID]=221002002 [SOURCE_FILE]=student.cpp [LANGUAGE]=C++ [TOTAL_OBTAINED]=10 [TOTAL_MARKS]=20 [EVALUATION_STATUS]=PARTIAL)
declare -gA RESULT_SH=([STUDENT_ID]=221002003 [SOURCE_FILE]=student.sh [LANGUAGE]=Shell [TOTAL_OBTAINED]=0 [TOTAL_MARKS]=20 [EVALUATION_STATUS]=FAILED)
declare -gA RESULT_COMPILE=([STUDENT_ID]=221002004 [SOURCE_FILE]=bad.c [LANGUAGE]=C [TOTAL_OBTAINED]=0 [TOTAL_MARKS]=20 [EVALUATION_STATUS]=COMPILE_ERROR)
declare -gA RESULT_SYNTAX=([STUDENT_ID]=221002005 [SOURCE_FILE]=bad.sh [LANGUAGE]=SH [TOTAL_OBTAINED]=0 [TOTAL_MARKS]=20 [EVALUATION_STATUS]=SYNTAX_ERROR)
declare -gA RESULT_RUNTIME=([STUDENT_ID]=221002006 [SOURCE_FILE]=run.cpp [LANGUAGE]=CPP [TOTAL_OBTAINED]=2 [TOTAL_MARKS]=20 [EVALUATION_STATUS]=RUNTIME_ERROR)
REPORT_RESULTS=(RESULT_ONE RESULT_CPP RESULT_SH RESULT_COMPILE RESULT_SYNTAX RESULT_RUNTIME)
generate_csv_report Exam QuestionsNo-1 "$WORK_DIR/Results" || fail 'report generation failed'
report_file="$WORK_DIR/Results/Exam/Question-1.csv"
[[ $(wc -l < "$report_file") -eq 7 ]] || fail 'wrong report row count'
[[ $(head -n1 "$report_file") == 'Student_ID,Language,Obtained_Marks,Total_Marks,Status' ]] || fail 'duplicate or malformed header'
grep -q '"221002002","CPP","10","20","Partial"' "$report_file" || fail 'CPP mapping/status incorrect'
grep -q '"221002003","SH","0","20","Failed"' "$report_file" || fail 'SH mapping/status incorrect'
grep -q 'Compilation_Error' "$report_file" || fail 'compile status mapping missing'
grep -q 'Syntax_Error' "$report_file" || fail 'syntax status mapping missing'
grep -q 'Runtime_Error' "$report_file" || fail 'runtime status mapping missing'

declare -gA RESULT_SPECIAL=([STUDENT_ID]='id,"quoted' [SOURCE_FILE]=special.sh [LANGUAGE]=SH [TOTAL_OBTAINED]=1 [TOTAL_MARKS]=2 [EVALUATION_STATUS]=PASSED)
write_csv_header "$WORK_DIR/special.csv"
append_student_result "$WORK_DIR/special.csv" RESULT_SPECIAL || fail 'special field append failed'
grep -q '"id,""quoted","SH","1","2","Accepted"' "$WORK_DIR/special.csv" || fail 'CSV escaping incorrect'

REPORT_RESULTS=(); generate_csv_report Empty QuestionsNo-2 "$WORK_DIR/Results" || fail 'empty report generation failed'
[[ $(wc -l < "$WORK_DIR/Results/Empty/Question-2.csv") -eq 1 ]] || fail 'empty report has unexpected rows'
printf 'old\n' > "$WORK_DIR/Results/Empty/Question-2.csv"
generate_csv_report Empty QuestionsNo-2 "$WORK_DIR/Results" || fail 'existing report replacement failed'
[[ $(wc -l < "$WORK_DIR/Results/Empty/Question-2.csv") -eq 1 ]] || fail 'existing report was not replaced atomically'

REPORT_RESULTS=(RESULT_ONE RESULT_CPP RESULT_SH RESULT_COMPILE RESULT_SYNTAX RESULT_RUNTIME)
summary=$(display_evaluation_summary)
[[ "$summary" == *'Total submissions: 6'* && "$summary" == *'Accepted submissions: 1'* && "$summary" == *'Partial submissions: 1'* && "$summary" == *'Compilation errors: 2'* ]] || fail 'summary statistics incorrect'
if append_student_result "$WORK_DIR/special.csv" MISSING_RESULT >/dev/null 2>&1; then fail 'missing result was accepted'; fi
if initialize_results_directory 'bad/name' "$WORK_DIR/Results" >/dev/null 2>&1; then fail 'invalid results directory name accepted'; fi
printf 'Report manager tests passed.\n'
