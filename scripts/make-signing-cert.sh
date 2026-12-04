#!/bin/bash
# Creates a self-signed code-signing certificate for local ErgoKeys builds.
#
# macOS ties Input Monitoring and Accessibility permissions to the app's
# signature. Ad-hoc signatures change with every build, so permissions are lost
# after each rebuild. Signing with this certificate keeps them.
#
# The certificate lives in its own keychain file with an empty password, apart
# from your login keychain. It's only good for signing apps on this Mac.
set -euo pipefail

NAME="ErgoKeys Local Signing"
KEYCHAIN="$HOME/Library/Keychains/ergokeys-signing.keychain-db"

if [[ -f "$KEYCHAIN" ]]; then
    echo "Already exists: $KEYCHAIN"
    exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

cat > "$WORK/cert.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
CNF

openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$WORK/cert.cnf" -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null
openssl pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
    -name "$NAME" -passout pass:ergokeys -out "$WORK/cert.p12"

security create-keychain -p "" "$KEYCHAIN"
security set-keychain-settings "$KEYCHAIN"   # never auto-lock
security unlock-keychain -p "" "$KEYCHAIN"
security import "$WORK/cert.p12" -k "$KEYCHAIN" -P ergokeys -T /usr/bin/codesign >/dev/null
security set-key-partition-list -S apple-tool:,apple: -s -k "" "$KEYCHAIN" >/dev/null

echo "Created \"$NAME\" in $KEYCHAIN"
