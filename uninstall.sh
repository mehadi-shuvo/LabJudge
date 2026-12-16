#!/usr/bin/env bash
set -euo pipefail

PREFIX=${PREFIX:-/usr}
APP_DIR=${APP_DIR:-$PREFIX/lib/labjudge}
BIN_DIR=${BIN_DIR:-$PREFIX/bin}
if [[ "$(id -u)" -ne 0 && ! -w "$PREFIX" ]]; then
    printf 'Uninstall requires root for %s, or set PREFIX to a writable directory.\n' "$PREFIX" >&2
    exit 1
fi
rm -f "$BIN_DIR/labjudge"
rm -rf "$APP_DIR"
printf 'LabJudge application files removed. User data was preserved.\n'
