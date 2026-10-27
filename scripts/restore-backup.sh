#!/bin/sh
# กู้ข้อมูลจากชุดสำรองใน ./backups/<โฟลเดอร์>
# ใช้:  ./scripts/restore-backup.sh backups/2026-10-27_0200
# คำเตือน: เขียนทับข้อมูลปัจจุบันของทั้งสองฐานและไฟล์แนบ — หยุด portal/urms ก่อน
set -eu
SET="${1:?ระบุโฟลเดอร์ชุดสำรอง เช่น backups/2026-10-27_0200}"
. ./.env
URMS_DB="${URMS_DB:-urms_db}"
printf 'จะกู้ %s ทับข้อมูลปัจจุบัน พิมพ์ YES เพื่อยืนยัน: ' "$SET"; read ans; [ "$ans" = "YES" ] || exit 1

docker compose stop portal urms
for db in "$PG_DB" "$URMS_DB"; do
  docker compose exec -T -e PGPASSWORD="$PG_PASSWORD" postgres \
    pg_restore -U "$PG_USER" -d "$db" --clean --if-exists --no-owner < "$SET/$db.dump"
done
if [ -f "$SET/urms-uploads.tar.gz" ]; then
  docker compose run --rm -T --entrypoint sh backup -c "rm -rf /data/uploads/* && tar -xzf - -C /data" < "$SET/urms-uploads.tar.gz"
fi
docker compose start portal urms
echo "กู้ข้อมูลเสร็จ"
