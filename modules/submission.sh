#!/usr/bin/env bash
set -euo pipefail

# Results are populated by scan_submissions and are intentionally plain paths
# so future modules can evaluate them in array order without executing them here.
declare -ga VALID_SUBMISSIONS=()
declare -ga INVALID_SUBMISSIONS=()
declare -ga DUPLICATE_STUDENT_IDS=()

submission_error() {
    printf 'Error: %s\n' "$*" >&2
}

list_submissions() {
    local question_dir=${1:-} submission_dir file filename
    local found=0
    submission_dir="$question_dir/submissions"
    [[ -d "$submission_dir" ]] || { submission_error "submission directory not found: $submission_dir"; return 1; }
    for file in "$submission_dir"/*; do
        [[ -f "$file" ]] || continue
        filename=${file##*/}
        if validate_submission "$filename"; then
            printf '%s\n' "$filename"
            found=1
        fi
    done
    (( found )) || { submission_error 'no valid submissions found'; return 1; }
}

validate_submission() {
    local filename=${1:-} extension student_id
    [[ -n "$filename" && "$filename" != */* ]] || { submission_error 'submission filename is empty or contains a path'; return 1; }
    [[ "$filename" =~ ^([0-9]{9})\.(c|cpp|sh)$ ]] || {
        submission_error "invalid submission filename: $filename"
        return 1
    }
    student_id=${BASH_REMATCH[1]}; extension=${BASH_REMATCH[2]}
    [[ "$student_id" =~ ^[0-9]{9}$ && ( "$extension" == c || "$extension" == cpp || "$extension" == sh ) ]] || {
        submission_error "unsupported submission filename: $filename"
        return 1
    }
}

scan_submissions() {
    local question_dir=${1:-} submission_dir file filename student_id
    local -a candidates=()
    local -A id_counts=()
    VALID_SUBMISSIONS=()
    INVALID_SUBMISSIONS=()
    DUPLICATE_STUDENT_IDS=()
    submission_dir="$question_dir/submissions"
    [[ -d "$submission_dir" ]] || { submission_error "submission directory not found: $submission_dir"; return 1; }

    for file in "$submission_dir"/*; do
        [[ -f "$file" ]] || continue
        candidates+=("$file")
        filename=${file##*/}
        if validate_submission "$filename" && [[ -s "$file" ]]; then
            student_id=${filename%%.*}
            id_counts["$student_id"]=$(( ${id_counts[$student_id]:-0} + 1 ))
        fi
    done

    for student_id in "${!id_counts[@]}"; do
        if (( id_counts[$student_id] > 1 )); then
            DUPLICATE_STUDENT_IDS+=("$student_id")
        fi
    done

    for file in "${candidates[@]}"; do
        filename=${file##*/}
        if ! validate_submission "$filename"; then
            INVALID_SUBMISSIONS+=("$file")
        elif [[ ! -s "$file" ]]; then
            submission_error "empty submission: $filename"
            INVALID_SUBMISSIONS+=("$file")
        else
            student_id=${filename%%.*}
            if (( id_counts[$student_id] > 1 )); then
                submission_error "duplicate student ID: $student_id"
                INVALID_SUBMISSIONS+=("$file")
            else
                VALID_SUBMISSIONS+=("$file")
            fi
        fi
    done

    ((${#VALID_SUBMISSIONS[@]} > 0)) || { submission_error 'no valid submissions available for evaluation'; return 1; }
}
