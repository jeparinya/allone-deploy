#!/usr/bin/env bash
# สร้างค่าลับทั้งหมดลงใน .env (รันครั้งเดียว) — ต้องมี openssl
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f .env ] || cp .env.example .env
key=$(openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 2>/dev/null | awk '{printf "%s\\n", $0}')
setv() { # setv NAME VALUE  (แทนที่ถ้ามีอยู่แล้ว)
  grep -v "^$1=" .env > .env.tmp || true
  printf '%s="%s"\n' "$1" "$2" >> .env.tmp && mv .env.tmp .env
}
setv SSO_PRIVATE_KEY "$key"
setv URMS_API_KEY "$(openssl rand -hex 32)"
setv JWT_SECRET "$(openssl rand -hex 32)"
grep -q '^PG_PASSWORD="change-me"' .env && setv PG_PASSWORD "$(openssl rand -hex 16)"
chmod 600 .env
echo "สร้าง SSO_PRIVATE_KEY, URMS_API_KEY, JWT_SECRET (และ PG_PASSWORD ถ้ายังเป็นค่าเริ่มต้น) ใน .env แล้ว"
