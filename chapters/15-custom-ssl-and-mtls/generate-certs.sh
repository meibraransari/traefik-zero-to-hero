#!/usr/bin/env bash
# Generate self-signed CA, Server certificate, and Client certificate for testing mTLS.
# Automatically reads MY_DOMAIN from .env (or pass a domain: ./generate-certs.sh mydomain.com).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

if [[ -f ".env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source ".env"
  set +a
fi

DOMAIN="${1:-${MY_DOMAIN:-example.com}}"
echo "Generating Root CA, Server (*.${DOMAIN}), and Client mTLS certificates in ./certs ..."

mkdir -p certs
cd certs

# 1. Generate Internal Root CA
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout client-ca.key -out client-ca.crt \
  -subj "/CN=Traefik-Lab-Internal-Root-CA"

# 2. Generate Server Certificate (with SANs for *.DOMAIN, DOMAIN, and mtls.DOMAIN)
cat > server-ext.cnf <<EOF
subjectAltName=DNS:*.${DOMAIN},DNS:${DOMAIN},DNS:mtls.${DOMAIN}
extendedKeyUsage=serverAuth
EOF

openssl req -nodes -newkey rsa:2048 \
  -keyout server.key -out server.csr \
  -subj "/CN=*.${DOMAIN}"

openssl x509 -req -days 365 -in server.csr \
  -CA client-ca.crt -CAkey client-ca.key -CAcreateserial \
  -extfile server-ext.cnf -out server.crt

# 3. Generate Client Certificate (for curl and browser .p12 import)
cat > client-ext.cnf <<EOF
extendedKeyUsage=clientAuth
EOF

openssl req -nodes -newkey rsa:2048 \
  -keyout client.key -out client.csr \
  -subj "/CN=AuthorizedUser"

openssl x509 -req -days 365 -in client.csr \
  -CA client-ca.crt -CAkey client-ca.key -CAcreateserial \
  -extfile client-ext.cnf -out client.crt

# Optional PKCS#12 bundle for importing into Chrome / Firefox / Edge (empty password)
openssl pkcs12 -export -out client.p12 \
  -inkey client.key -in client.crt -certfile client-ca.crt \
  -passout pass:

rm -f server.csr client.csr server-ext.cnf client-ext.cnf client-ca.srl

echo "Done! Generated for domain '${DOMAIN}':"
echo "  - certs/client-ca.crt    (Internal Root CA)"
echo "  - certs/server.crt/.key  (HTTPS server cert matching *.${DOMAIN})"
echo "  - certs/client.crt/.key  (Client badge for curl)"
echo "  - certs/client.p12       (Browser import bundle, empty password)"
