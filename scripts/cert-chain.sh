#!/bin/bash
# cert-chain.sh
# Combined script to generate a complete SSL/TLS certificate chain
# This script generates: Root CA -> Intermediate CA -> Server Certificate
set -e

# Color codes
RED='\033[0;31m'
YELLOW='\033[0;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m' # No Color

read -s -p "Enter passphrase for Root CA private key: " ROOT_CA_PASS
echo ""
read -s -p "Enter passphrase for Intermediate CA private key: " INTERMEDIATE_CA_PASS
echo ""
read -s -p "Enter passphrase for Server private key: " SERVER_PASS
echo ""
read -s -p "Enter passphrase for Keystore: " KEYSTORE_PASS
echo ""

export ROOT_CA_PASS INTERMEDIATE_CA_PASS SERVER_PASS KEYSTORE_PASS

mkdir -p output output/root output/intermediate output/server output/client

echo "=========================================="
echo -e "${BOLD}SSL/TLS Certificate Chain Generation Script${NC}"
echo "=========================================="
echo ""
echo -e "${RED}${BOLD}### STEP 1: Generating Root CA ###${NC}"
echo -e "${RED}>>> Generating private key for Root CA (4096-bit RSA)${NC}"
echo -e "${BLUE}    NOTE: Enter passphrase to protect Root CA private key${NC}"
echo ""

# ==================== ROOT CA GENERATION ====================
openssl genpkey \
  -algorithm EC \
  -pkeyopt ec_paramgen_curve:P-384 \
  -aes-256-cbc \
  -pass env:ROOT_CA_PASS \
  -out output/root/tls-demo-rootCA.key

echo ""
echo -e "${RED}>>> Generating self-signed X.509 certificate for Root CA${NC}"
echo -e "${BLUE}    NOTE: Re-enter passphrase for Root CA private key${NC}"
echo ""


openssl req -x509 -new \
  -sha384 \
  -days 3650 \
  -key output/root/tls-demo-rootCA.key -passin env:ROOT_CA_PASS \
  -config root.conf -extensions v3_ca \
  -out output/root/tls-demo-rootCA.crt 


echo -e "${GREEN}✓ Root CA created: tls-demo-rootCA.key and tls-demo-rootCA.crt (3650 days)${NC}"
echo ""
echo -e "${YELLOW}${BOLD}### STEP 2: Generating Intermediate CA ###${NC}"
echo -e "${YELLOW}>>> Generating private key for Intermediate CA (4096-bit RSA)${NC}"
echo -e "${BLUE}    NOTE: Enter passphrase for Intermediate CA private key${NC}"
echo ""

# ==================== INTERMEDIATE CA GENERATION ====================

openssl genpkey \
  -algorithm EC \
  -pkeyopt ec_paramgen_curve:P-384 \
  -aes-256-cbc \
  -pass env:INTERMEDIATE_CA_PASS \
  -out output/intermediate/intermediate.key

echo ""
echo -e "${YELLOW}>>> Generating Certificate Signing Request (CSR) for Intermediate CA${NC}"
echo -e "${BLUE}    NOTE: Re-enter passphrase for Intermediate CA private key${NC}"
echo ""

openssl req -new \
  -sha384 \
  -key output/intermediate/intermediate.key -passin env:INTERMEDIATE_CA_PASS \
  -config intermediate.conf \
  -out output/intermediate/intermediate.csr    

echo ""
echo -e "${YELLOW}>>> Signing Intermediate CA CSR with Root CA${NC}"
echo -e "${BLUE}    NOTE: Enter passphrase for Root CA private key${NC}"
echo -e "${BLUE}    WHY EXTENSIONS? They define CA constraints and chain length limits${NC}"
echo ""


openssl x509 -req \
  -sha384 \
  -days 1825 \
  -in output/intermediate/intermediate.csr \
  -extfile intermediate.conf -extensions v3_intermediate_ca \
  -CA output/root/tls-demo-rootCA.crt \
  -CAkey output/root/tls-demo-rootCA.key -passin env:ROOT_CA_PASS \
  -CAcreateserial \
  -out output/intermediate/intermediate.crt


echo -e "${GREEN}✓ Intermediate CA created: intermediate.crt (1825 days)${NC}"
echo ""
echo -e "${GREEN}${BOLD}### STEP 3: Generating Server Certificate for localhost ###${NC}"
echo ""
echo -e "${GREEN}>>> Generating private key for Server (2048-bit RSA)${NC}"

# ==================== SERVER CERTIFICATE GENERATION ====================

openssl genpkey \
  -algorithm EC \
  -pkeyopt ec_paramgen_curve:P-384 \
  -aes-256-cbc \
  -pass env:SERVER_PASS \
  -out output/server/server.key


echo ""
echo -e "${GREEN}>>> Generating Certificate Signing Request (CSR) for Server${NC}"

openssl req -new \
  -sha384 \
  -key output/server/server.key -passin env:SERVER_PASS \
  -config server.conf \
  -out output/server/server.csr


echo ""
echo -e "${GREEN}>>> Signing Server Certificate with Intermediate CA${NC}"
echo -e "${BLUE}    NOTE: Enter passphrase for Intermediate CA private key${NC}"
echo -e "${BLUE}    WHY EXTENSIONS? They specify key usage, authentication, and hostname validation${NC}"
echo ""

openssl x509 -req \
  -sha384 \
  -days 90 \
  -in output/server/server.csr \
  -extfile server.conf -extensions v3_server_req \
  -CA output/intermediate/intermediate.crt \
  -CAkey output/intermediate/intermediate.key -passin env:INTERMEDIATE_CA_PASS \
  -CAcreateserial \
  -out output/server/server.crt


echo -e "${GREEN}✓ Server Certificate created: server.crt (200 days)${NC}"
echo ""
echo -e "${BOLD}### STEP 4: Creating Full Certificate Chain and Converting to PKCS#12 ###${NC}"
echo ""
echo ">>> Creating certificate chain (concatenating server cert + intermediate cert)"


cat output/server/server.crt output/intermediate/intermediate.crt > output/fullchain.crt


echo ">>> Converting Server Certificate to PKCS#12 format (.p12)"
echo -e "${BLUE}    NOTE: Enter NEW passphrase for PKCS#12 file (different from private key passphrases)${NC}"
echo ""

# ==================== CERTIFICATE CHAIN CONVERSION ====================

openssl pkcs12 -export \
  -name "server" \
  -in output/fullchain.crt \
  -inkey output/server/server.key -passin env:SERVER_PASS \
  -out output/fullchain.p12 -passout env:KEYSTORE_PASS


echo -e "${GREEN}✓ Certificate chain conversion complete!${NC}"
echo ""

# ==================== IMPORTANT INSTRUCTIONS ====================

echo -e "${BOLD}==========================================${NC}"
echo -e "${BOLD}${RED}### IMPORTANT: Next Steps ###${NC}"
echo -e "${BOLD}==========================================${NC}"
echo -e "${YELLOW} CERTIFICATE FILES CREATED:${NC}"
echo -e "${RED}    • tls-demo-rootCA.key: Root CA private key (KEEP SECURE)${NC}"
echo -e "${RED}    • tls-demo-rootCA.crt: Root CA certificate (install in trust store)${NC}"
echo -e "${YELLOW}    • intermediate.key: Intermediate CA private key (KEEP SECURE)${NC}"
echo -e "${YELLOW}    • intermediate.crt: Intermediate CA certificate${NC}"
echo -e "${GREEN}    • server.key: Server private key${NC}"
echo -e "${GREEN}    • server.crt: Server certificate${NC}"
echo -e "${GREEN}    • fullchain.crt: Complete certificate chain${NC}"
echo -e "${GREEN}    • fullchain.p12: PKCS#12 bundle for applications${NC}"
echo ""
echo -e "${BOLD}==========================================${NC}"
echo -e "${GREEN}✓ Certificate chain generation completed successfully!${NC}"
echo -e "${BOLD}==========================================${NC}"
echo ""
echo -e "${BOLD}1. Copy full chain: cp output/fullchain.p12 ../src/main/resources/keys/'${NC}"
echo ""
echo -e "${BOLD}2. Update 'src/main/resources/application.yaml' property 'server.ssl.key-store-password' to your EXPORT password${NC}"
echo ""
echo -e "${BOLD}3. LOAD ROOT CERTIFICATE INTO LOCAL MACHINE:${NC}"
echo -e "${BLUE}    The tls-demo-rootCA.crt must be installed in your system's trust store${NC}"
echo -e "${BLUE}    - Windows: Import tls-demo-rootCA.crt → 'Trusted Root Certification Authorities'${NC}"
echo -e "${BLUE}    - macOS: Double-click tls-demo-rootCA.crt → 'System' keychain${NC}"
echo -e "${BLUE}    - Linux: sudo cp output/root/tls-demo-rootCA.crt /usr/local/share/ca-certificates/tls-demo-rootCA.crt && sudo update-ca-certificates${NC}"
echo ""
