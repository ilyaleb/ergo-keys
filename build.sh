#!/bin/bash
# Builds ErgoKeys.app into ./build. Run "./build.sh install" to also copy it to
# ~/Applications and start it, or "./build.sh dmg" to also make build/ErgoKeys.dmg
# for sharing.
#
# Signing: macOS ties the Input Monitoring and Accessibility permissions to the
# signature. If you ran scripts/make-signing-cert.sh, builds are signed with that
# certificate and keep their permissions across rebuilds. Otherwise they're
# ad-hoc signed, and you have to re-grant the permissions after each rebuild.
# SIGN_IDENTITY overrides the choice with another certificate name.
set -euo pipefail
cd "$(dirname "$0")"

APP=build/ErgoKeys.app
LOCAL_KEYCHAIN="$HOME/Library/Keychains/ergokeys-signing.keychain-db"
KEYCHAIN_ARGS=()
if [[ -z "${SIGN_IDENTITY:-}" && -f "$LOCAL_KEYCHAIN" ]]; then
    SIGN_IDENTITY="ErgoKeys Local Signing"
    security unlock-keychain -p "" "$LOCAL_KEYCHAIN"
    KEYCHAIN_ARGS=(--keychain "$LOCAL_KEYCHAIN")
fi
SIGN_IDENTITY="${SIGN_IDENTITY:--}"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/ErgoKeys"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ErgoKeys"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --options runtime ${KEYCHAIN_ARGS[@]+"${KEYCHAIN_ARGS[@]}"} --sign "$SIGN_IDENTITY" "$APP"
echo "Built $APP (signed with: $SIGN_IDENTITY)"

if [[ "${1:-}" == "dmg" ]]; then
    STAGE="$(mktemp -d)"
    cp -R "$APP" "$STAGE/"
    ln -s /Applications "$STAGE/Applications"
    rm -f build/ErgoKeys.dmg
    hdiutil create -volname ErgoKeys -srcfolder "$STAGE" -ov -format UDZO build/ErgoKeys.dmg
    codesign --force ${KEYCHAIN_ARGS[@]+"${KEYCHAIN_ARGS[@]}"} --sign "$SIGN_IDENTITY" build/ErgoKeys.dmg
    rm -rf "$STAGE"
    echo "Built build/ErgoKeys.dmg"
fi

if [[ "${1:-}" == "install" ]]; then
    DEST="$HOME/Applications/ErgoKeys.app"
    pkill -x ErgoKeys 2>/dev/null || true
    mkdir -p "$HOME/Applications"
    rm -rf "$DEST"
    cp -R "$APP" "$DEST"
    open "$DEST"
    echo "Installed and started $DEST"
fi
