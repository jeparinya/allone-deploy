#!/usr/bin/env bash
# สร้าง certificate ใช้ภายใน (self-signed) อายุ 825 วัน → nginx/certs/
#   ./scripts/self-signed-cert.sh risk.uttaradit.local [10.0.0.10]
# เบราว์เซอร์จะเตือนจนกว่าจะติดตั้ง nginx/certs/fullchain.pem เป็น Trusted Root ในเครื่องลูกข่าย
# (ถ้า รพ. มี CA ภายในอยู่แล้ว ให้ขอ cert จาก CA แทน แล้ววางเป็น fullchain.pem / privkey.pem)
set -euo pipefail
cd "$(dirname "$0")/.."
NAME="${1:?ระบุชื่อเครื่อง เช่น risk.uttaradit.local}"
IP="${2:-}"
SAN="DNS:${NAME}"; [ -n "$IP" ] && SAN="${SAN},IP:${IP}"
mkdir -p nginx/certs
openssl req -x509 -newkey rsa:2048 -nodes -days 825 \
  -keyout nginx/certs/privkey.pem -out nginx/certs/fullchain.pem \
  -subj "/CN=${NAME}" -addext "subjectAltName=${SAN}"
chmod 600 nginx/certs/privkey.pem
echo "สร้าง nginx/certs/fullchain.pem และ privkey.pem แล้ว (${SAN})"
