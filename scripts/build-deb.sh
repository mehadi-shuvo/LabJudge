#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION=${PACKAGE_VERSION:-1.0.0}
DIST_DIR="$ROOT_DIR/dist"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/usr/lib/labjudge/modules" "$STAGE/usr/bin" "$STAGE/DEBIAN" "$DIST_DIR"
install -m 0755 "$ROOT_DIR/main.sh" "$STAGE/usr/lib/labjudge/main.sh"
install -m 0644 "$ROOT_DIR"/modules/*.sh "$STAGE/usr/lib/labjudge/modules/"
ln -s /usr/lib/labjudge/main.sh "$STAGE/usr/bin/labjudge"
install -m 0644 "$ROOT_DIR/debian/control" "$STAGE/DEBIAN/control"
sed -i "s/^Version:.*/Version: $VERSION/" "$STAGE/DEBIAN/control"
dpkg-deb --build "$STAGE" "$DIST_DIR/labjudge_${VERSION}_all.deb" >/dev/null
printf '%s\n' "$DIST_DIR/labjudge_${VERSION}_all.deb"
