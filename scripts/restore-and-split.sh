#!/usr/bin/env bash
# นำสำเนาฐานข้อมูลจริงมาใส่เครื่องทดสอบ แล้วแยกตาราง URMS ไป schema "urms"
#   ./scripts/restore-and-split.sh backup/hrms.dump
set -euo pipefail
cd "$(dirname "$0")/.."
DUMP="${1:-backup/hrms.dump}"
[ -f "$DUMP" ] || { echo "ไม่พบไฟล์ $DUMP"; exit 1; }
set -a; . ./.env; set +a

docker compose up -d postgres
echo "รอ postgres พร้อม..."; until docker compose exec -T postgres pg_isready -U "$PG_USER" -d "$PG_DB" >/dev/null 2>&1; do sleep 2; done

if docker compose exec -T postgres psql -U "$PG_USER" -d "$PG_DB" -tAc "select 1 from information_schema.schemata where schema_name='urms'" | grep -q 1; then
  echo "มี schema urms อยู่แล้ว — ข้ามขั้นนี้ (ถ้าจะเริ่มใหม่: docker compose down -v)"; exit 0
fi

echo "1/2 restore $DUMP ..."
docker compose exec -T postgres pg_restore -U "$PG_USER" -d "$PG_DB" --no-owner --no-acl --clean --if-exists "/backup/$(basename "$DUMP")" || true

echo "2/2 แยกตาราง URMS → schema urms ..."
docker compose exec -T postgres psql -U "$PG_USER" -d "$PG_DB" -v ON_ERROR_STOP=1 -f /split/001_move_risk_tables_to_urms.sql
docker compose exec -T postgres psql -U "$PG_USER" -d "$PG_DB" -c "select table_schema, count(*) as tables from information_schema.tables where table_schema in ('public','urms') group by 1"
echo "เสร็จแล้ว"
