#!/usr/bin/env bash
# นำสำเนาฐานข้อมูลจริงมาใส่เครื่องทดสอบ แล้วแยกข้อมูล URMS ไปฐานของตัวเอง
#   ./scripts/restore-and-split.sh backup/hrms.dump
#
# ขั้นตอน
#   1) restore ฐานเดิมลง ${PG_DB}
#   2) ย้ายตารางความเสี่ยงไป schema "urms" (ภายในฐานเดิม)
#   3) คัดลอก schema "urms" ไปฐาน ${URMS_DB} แล้วลบออกจากฐานเดิม
#   4) บอก Prisma ว่า URMS ถูกสร้างแล้ว (baseline) แล้วเปิดระบบ — migration ที่เหลือรันอัตโนมัติ
set -euo pipefail
cd "$(dirname "$0")/.."
DUMP="${1:-backup/hrms.dump}"
[ -f "$DUMP" ] || { echo "ไม่พบไฟล์ $DUMP"; exit 1; }
set -a; . ./.env; set +a
URMS_DB="${URMS_DB:-urms_db}"
PSQL() { docker compose exec -T postgres psql -U "$PG_USER" -v ON_ERROR_STOP=1 "$@"; }

docker compose up -d postgres
echo "รอ postgres พร้อม..."; until docker compose exec -T postgres pg_isready -U "$PG_USER" -d "$PG_DB" >/dev/null 2>&1; do sleep 2; done

if PSQL -d "$URMS_DB" -tAc "select 1 from information_schema.tables where table_schema='urms' and table_name='RiskReport'" 2>/dev/null | grep -q 1; then
  echo "ฐาน $URMS_DB มีข้อมูล URMS อยู่แล้ว — ข้าม (ถ้าจะเริ่มใหม่: docker compose down -v)"; exit 0
fi

echo "1/4 restore $DUMP → $PG_DB ..."
docker compose exec -T postgres pg_restore -U "$PG_USER" -d "$PG_DB" --no-owner --no-acl --clean --if-exists "/backup/$(basename "$DUMP")" || true

echo "2/4 แยกตาราง URMS → schema urms ..."
PSQL -d "$PG_DB" -f /split/001_move_risk_tables_to_urms.sql

echo "3/4 คัดลอก schema urms → ฐาน $URMS_DB ..."
PSQL -d postgres -tAc "select 1 from pg_database where datname='$URMS_DB'" | grep -q 1 || PSQL -d postgres -c "CREATE DATABASE \"$URMS_DB\""
docker compose exec -T postgres sh -c "pg_dump -U '$PG_USER' -n urms --no-owner --no-acl '$PG_DB' | psql -U '$PG_USER' -v ON_ERROR_STOP=1 -q '$URMS_DB'"
PSQL -d "$URMS_DB" -c "select count(*) as risk_reports from urms.\"RiskReport\""
PSQL -d "$PG_DB" -c "DROP SCHEMA urms CASCADE"

echo "4/4 baseline migration ของ URMS แล้วเปิดระบบ ..."
INIT=$(ls ../urms/prisma/migrations | grep '_init$' | head -1)
docker compose build urms portal
docker compose run --rm --no-deps urms npx prisma migrate resolve --applied "$INIT"
docker compose up -d
echo "เสร็จแล้ว — เปิด http://$HOST_IP/All-ONE-APP"
