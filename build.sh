#!/bin/bash
# Builds ErgoKeys.app into ./build. Run "./build.sh install" to also copy it to
# ~/Applications and start it.
#
# Signing: ad-hoc by default. macOS ties the Input Monitoring permission to the
# signature, so with ad-hoc signing you have to re-grant it after each rebuild.
# Set SIGN_IDENTITY to a code-signing certificate name to avoid that.
set -euo pipefail
cd "$(dirname "$0")"

APP=build/ErgoKeys.app
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/ErgoKeys"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ErgoKeys"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --options runtime --sign "$SIGN_IDENTITY" "$APP"
echo "Built $APP"

if [[ "${1:-}" == "install" ]]; then
    DEST="$HOME/Applications/ErgoKeys.app"
    pkill -x ErgoKeys 2>/dev/null || true
    mkdir -p "$HOME/Applications"
    rm -rf "$DEST"
    cp -R "$APP" "$DEST"
    open "$DEST"
    echo "Installed and started $DEST"
fi
