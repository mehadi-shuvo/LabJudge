#!/usr/bin/env bash
set -euo pipefail

declare -g BATCH_RUN_ID=''
declare -g BATCH_LOG_FILE=''
declare -ga BATCH_RESULT_NAMES=()

batch_error() {
    printf 'Error: %s\n' "$*" >&2
}

batch_reset_state() {
    COMPILED_BINARIES=()
    COMPILE_STATUS=''
    COMPILE_ERROR=''
    COMPILED_BINARY=''
    SHELL_SUBMISSION=''
    EXECUTION_STATUS=''
    EXECUTION_STDOUT=''
    EXECUTION_STDERR=''
    EXECUTION_EXIT_CODE=''
    EXECUTION_OUTPUT_DIR=''
    TEST_CASE_STATUS=()
    TEST_CASE_ERROR=()
    TEST_CASE_DURATION_MS=()
    TEST_CASE_EXIT_STATUS=()
}

batch_log() {
    [[ -n "$BATCH_LOG_FILE" ]] || return 0
    printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "$*" >> "$BATCH_LOG_FILE"
}

batch_prepare_logging() {
    local project_root=$1

    BATCH_RUN_ID="$(date '+%Y%m%d-%H%M%S')-$$"
    mkdir -p "$project_root/logs"
    BATCH_LOG_FILE="$project_root/logs/evaluation-$BATCH_RUN_ID.log"
    batch_log "run_id=$BATCH_RUN_ID"
}

batch_snapshot_result() {
    local index=$1
    local key case_id result_name="BATCH_RESULT_$1"

    declare -gA "$result_name"
    local -n result="$result_name"
    result=()

    for key in "${!SCORING_RESULT[@]}"; do
        result["$key"]=${SCORING_RESULT[$key]}
    done

    for case_id in "${TEST_CASE_IDS[@]}"; do
        result["TEST_CASE_${case_id}_STATUS"]=${TEST_CASE_STATUS[$case_id]:-SYSTEM_ERROR}
        result["TEST_CASE_${case_id}_ERROR"]=${TEST_CASE_ERROR[$case_id]:-}
        result["TEST_CASE_${case_id}_MAX"]=${TEST_CASE_WEIGHTS[$((case_id - 1))]:-0}
        result["TEST_CASE_${case_id}_DURATION_MS"]=${TEST_CASE_DURATION_MS[$case_id]:-}
        result["TEST_CASE_${case_id}_EXIT_STATUS"]=${TEST_CASE_EXIT_STATUS[$case_id]:-}
    done

    BATCH_RESULT_NAMES+=("$result_name")
}

process_question() {
    local project_root=$1
    local exam_name=$2
    local question_name=$3
    local question_dir="$project_root/Exams/$exam_name/$question_name"
    local source_file index question_id filename student_id

    BATCH_RESULT_NAMES=()
    batch_prepare_logging "$project_root"

    [[ -d "$question_dir" ]] || {
        batch_error "question directory not found: $question_dir"
        batch_log 'system_error=missing_question'
        return 1
    }

    batch_log "exam=$exam_name question=$question_name"
    prepare_question "$question_dir" || {
        batch_error 'question preparation failed; evaluation stopped'
        batch_log 'system_error=question_preparation'
        return 1
    }

    question_id=${question_name#QuestionsNo-}
    [[ "${QUESTION_CONFIG[QUESTION_ID]}" == "$question_id" ]] || {
        batch_error 'configuration QUESTION_ID does not match selected question'
        batch_log 'system_error=question_id_mismatch'
        return 1
    }

    validate_marking_config || {
        batch_error 'marking configuration is invalid; evaluation stopped'
        batch_log 'system_error=marking_configuration'
        return 1
    }

    scan_submissions "$question_dir" >/dev/null 2>&1 || true
    for source_file in "${INVALID_SUBMISSIONS[@]}"; do
        batch_log "rejected=${source_file##*/}"
    done

    printf 'Processing %d valid submission(s); rejected %d.\n' \
        "${#VALID_SUBMISSIONS[@]}" "${#INVALID_SUBMISSIONS[@]}"

    for index in "${!VALID_SUBMISSIONS[@]}"; do
        source_file=${VALID_SUBMISSIONS[$index]}
        filename=${source_file##*/}
        student_id=${filename%%.*}
        batch_reset_state
        batch_log "student=$student_id status=STARTED"

        printf '[%d/%d] %s ... ' \
            "$((index + 1))" "${#VALID_SUBMISSIONS[@]}" "${source_file##*/}"
        [[ "${source_file##*.}" == sh ]] && COMPILE_STATUS='SUCCESS'
        evaluate_submission "$question_dir" "$source_file" >/dev/null 2>&1 || true

        [[ ${#TEST_CASE_IDS[@]} -gt 0 ]] || {
            printf 'SYSTEM_ERROR\n'
            batch_log "student=${source_file##*/} status=SYSTEM_ERROR"
            continue
        }
        calculate_submission_marks || {
            printf 'SYSTEM_ERROR\n'
            batch_log "student=${source_file##*/} status=SYSTEM_ERROR"
            continue
        }
        determine_evaluation_status
        calculate_percentage "$SCORING_TOTAL_OBTAINED" "$SCORING_TOTAL_MARKS" || {
            printf 'SYSTEM_ERROR\n'
            batch_log "student=${source_file##*/} status=SYSTEM_ERROR"
            continue
        }
        prepare_scoring_result "$student_id" "$source_file" || {
            printf 'SYSTEM_ERROR\n'
            batch_log "student=$student_id status=SYSTEM_ERROR"
            continue
        }

        batch_snapshot_result "$index"
        batch_log "student=${source_file##*/} status=${SCORING_STATUS} marks=${SCORING_TOTAL_OBTAINED}"
        printf 'Student %s (%s) — ' "$student_id" "${source_file##*.}"
        if declare -F report_status_display >/dev/null 2>&1; then
            report_status_display "$SCORING_STATUS"
        else
            printf '%s' "$SCORING_STATUS"
        fi
        printf ' (%s/%s)\n' "$SCORING_TOTAL_OBTAINED" "$SCORING_TOTAL_MARKS"
    done

    REPORT_RESULTS=("${BATCH_RESULT_NAMES[@]}")
    local result_name
    if declare -F persist_detailed_result >/dev/null 2>&1; then
        for result_name in "${BATCH_RESULT_NAMES[@]}"; do
            persist_detailed_result "$exam_name" "$question_name" "$BATCH_RUN_ID" "" "$result_name" || \
                batch_log "detail_persistence=FAILED result=$result_name"
        done
    fi

    generate_csv_report "$exam_name" "$question_name" "$project_root/Results" || {
        batch_error 'report generation failed'
        batch_log 'system_error=report_generation'
        return 1
    }
    display_evaluation_summary
    batch_log 'status=COMPLETE'
}
