#!/usr/bin/env bash
set -euo pipefail

storage_error() {
    printf 'Error: %s\n' "$*" >&2
}

storage_usage() {
    local root=${1:-${PROJECT_ROOT:-.}}
    du -sh "$root/Exams" "$root/Results" "$root/logs" "$root/temp" 2>/dev/null || true
    du -sh "$root" 2>/dev/null
}

storage_clean_temp() {
    local root=${1:-${PROJECT_ROOT:-.}}
    [[ "$root" == "${PROJECT_ROOT:-.}" ]] || return 1
    find "$root/temp" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} + 2>/dev/null || true
}

storage_clean_logs() {
    local root=${1:-${PROJECT_ROOT:-.}} days=${2:-30}
    [[ "$days" =~ ^[0-9]+$ ]] || return 1
    find "$root/logs" -type f -name 'evaluation-*.log' -mtime "+$days" -print
}

archive_create() {
    local exam=${1:-} root archive_dir archive
    root=${PROJECT_ROOT:-.}
    archive_dir="$root/Archives"
    managed_name "$exam" || return 1
    [[ -d "$root/Exams/$exam" && ! -L "$root/Exams/$exam" ]] || return 1
    mkdir -p "$archive_dir"
    archive="$archive_dir/$exam-$(date +%Y%m%d-%H%M%S).tar.gz"
    [[ ! -e "$archive" ]] || return 1
    tar -czf "$archive" -C "$root/Exams" -- "$exam"
    tar -tzf "$archive" >/dev/null
    printf '%s\n' "$archive"
}

archive_list() {
    find "${PROJECT_ROOT:-.}/Archives" -maxdepth 1 -type f -name '*.tar.gz' \
        -printf '%f\n' 2>/dev/null | sort
}

archive_restore() {
    local archive=${1:-} root=${PROJECT_ROOT:-.} stage name
    [[ "$archive" != */* ]] && archive="$root/Archives/$archive"
    [[ -f "$archive" && "$archive" == "$root/Archives/"* ]] || return 1
    tar -tzf "$archive" | awk -F/ \
        'NF && ($1=="" || $1 ~ /^[A-Za-z0-9_.-]+$/) && $0 !~ /(^|\/)\.\.($|\/)/ && $0 !~ /(^|\/)\// {next} {exit 1}' || {
        storage_error 'unsafe archive contents'
        return 1
    }
    name=$(tar -tzf "$archive" | awk -F/ 'NF{print $1; exit}')
    managed_name "$name" || return 1
    [[ ! -e "$root/Exams/$name" ]] || return 1
    stage=$(mktemp -d "$root/.restore.XXXXXX")
    tar -xzf "$archive" -C "$stage"
    [[ -d "$stage/$name" && ! -L "$stage/$name" ]] || {
        rm -rf "$stage"
        return 1
    }
    mv -- "$stage/$name" "$root/Exams/$name"
    rmdir "$stage"
}

archive_delete() {
    local archive=${1:-} root=${PROJECT_ROOT:-.}
    [[ "$archive" != */* ]] && archive="$root/Archives/$archive"
    [[ "$archive" == "$root/Archives/"* && -f "$archive" ]] || return 1
    [[ "${2:-}" == CONFIRM ]] || return 1
    rm -f -- "$archive"
}

source_cleanup() {
    local exam=${1:-} root=${PROJECT_ROOT:-.}
    managed_name "$exam" || return 1
    [[ -d "$root/Exams/$exam" && ! -L "$root/Exams/$exam" ]] || return 1
    find "$root/Exams/$exam" -type f \
        \( -path '*/submissions/*' -o -path '*/testcases/*' \) \
        -print -delete
}
