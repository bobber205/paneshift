#!/bin/bash
# Creates a self-signed code-signing identity in the login keychain so rebuilds
# keep the same signature and macOS keeps the Accessibility grant.
# Uses the system LibreSSL: its PKCS#12 output is what `security import` reads.
set -euo pipefail
NAME="PaneShift Local Signing"
if security find-identity -p codesigning | grep -q "$NAME"; then
  echo "Identity already exists: $NAME"
  exit 0
fi
WORK="$(mktemp -d)"
trap 'rm -r "$WORK"' EXIT
cat > "$WORK/cert.conf" <<CONF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CONF
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
  -keyout "$WORK/key.pem" -out "$WORK/cert.pem" -config "$WORK/cert.conf" 2>/dev/null
PASS="$(uuidgen)"
/usr/bin/openssl pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
  -name "$NAME" -out "$WORK/identity.p12" -passout "pass:$PASS"
security import "$WORK/identity.p12" -k "$HOME/Library/Keychains/login.keychain-db" \
  -P "$PASS" -T /usr/bin/codesign
echo "Created identity: $NAME"
