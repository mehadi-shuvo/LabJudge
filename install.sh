#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX=${PREFIX:-/usr}
APP_DIR=${APP_DIR:-$PREFIX/lib/labjudge}
BIN_DIR=${BIN_DIR:-$PREFIX/bin}
if [[ "$(id -u)" -ne 0 ]]; then
    mkdir -p "$PREFIX" 2>/dev/null || { printf 'Install requires root for %s, or set PREFIX to a writable directory.\n' "$PREFIX" >&2; exit 1; }
fi
install -d "$APP_DIR/modules" "$BIN_DIR"
install -m 0755 "$ROOT_DIR/main.sh" "$APP_DIR/main.sh"
install -m 0644 "$ROOT_DIR"/modules/*.sh "$APP_DIR/modules/"
ln -sfn "$APP_DIR/main.sh" "$BIN_DIR/labjudge"
printf 'LabJudge %s installed at %s\n' '2.2.0' "$APP_DIR"
printf 'User data is created on first run under %s.\n' '${XDG_DATA_HOME:-$HOME/.local/share}/labjudge'
