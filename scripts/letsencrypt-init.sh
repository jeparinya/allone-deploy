#!/usr/bin/env bash
# ขอ certificate Let's Encrypt ครั้งแรก (ต้องมีโดเมนจริงชี้มาที่เครื่องนี้ และเปิดพอร์ต 80 จากอินเทอร์เน็ต)
# ใช้ LE_DOMAIN / LE_EMAIL จาก .env   หลังจากนั้น service certbot ต่ออายุให้เอง
set -euo pipefail
cd "$(dirname "$0")/.."
set -a; . ./.env; set +a
: "${LE_DOMAIN:?ตั้ง LE_DOMAIN ใน .env}" "${LE_EMAIL:?ตั้ง LE_EMAIL ใน .env}"
DC="docker compose -f docker-compose.yml -f docker-compose.prod.yml"
mkdir -p letsencrypt certbot-www nginx/certs

$DC stop nginx 2>/dev/null || true      # standalone ต้องใช้พอร์ต 80 ชั่วคราว
$DC run --rm -p 80:80 --entrypoint certbot certbot \
  certonly --standalone -d "$LE_DOMAIN" -m "$LE_EMAIL" --agree-tos -n
$DC run --rm --entrypoint sh certbot -c \
  "cp -L /etc/letsencrypt/live/$LE_DOMAIN/fullchain.pem /certs/fullchain.pem && cp -L /etc/letsencrypt/live/$LE_DOMAIN/privkey.pem /certs/privkey.pem"
chmod 600 nginx/certs/privkey.pem
$DC --profile letsencrypt up -d
echo "ได้ certificate ของ $LE_DOMAIN แล้ว — ระบบเปิดที่ https://$LE_DOMAIN"
