#!/usr/bin/env bash
# Build Le Kinétype (Debug) for native macOS, sign it, and launch it.
#
# Le Kinétype is a native macOS app (AppKit-backed SwiftUI, not Mac Catalyst).
# Keep DerivedData OUT of any iCloud-synced folder or `codesign` fails with
# "resource fork, Finder information, or similar detritus not allowed".
set -euo pipefail
cd "$(dirname "$0")"

DD="${KINETYPE_MAC_DD:-/tmp/le-kinetype-dd}"   # DerivedData OUTSIDE iCloud

echo "==> Generating project…"
{ ./gen.sh >/dev/null 2>&1 || xcodegen generate >/dev/null; }

echo "==> Building (Debug) + signing for macOS…"
xcodebuild -project LeKinetype.xcodeproj -scheme "LeKinetype" \
  -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath "$DD" build

APP="$DD/Build/Products/Debug/LeKinetype.app"
[[ -d "$APP" ]] || { echo "Build product not found at $APP" >&2; exit 1; }

echo "==> Launching $APP"
open "$APP" ${@:+--args "$@"}

echo
echo "==> Le Kinétype (macOS) launched."
