#!/bin/sh
# สำรองข้อมูลอัตโนมัติทุกวัน (รันใน service "backup" ของ docker compose)
#  - pg_dump ทั้ง ${PG_DB} (All-ONE-APP) และ ${URMS_DB} (URMS) แบบ custom format (-Fc)
#  - ไฟล์แนบ URMS (/data/uploads) เป็น tar.gz
#  - เก็บไว้ที่ /backups/YYYY-MM-DD_HHMM/  ลบชุดที่เก่ากว่า BACKUP_KEEP_DAYS วัน
set -eu
HOUR="${BACKUP_HOUR:-2}"          # ชั่วโมงที่สำรอง (เวลาตาม TZ)
KEEP="${BACKUP_KEEP_DAYS:-14}"
export PGPASSWORD="$PG_PASSWORD"

run_backup() {
  dir="/backups/$(date +%Y-%m-%d_%H%M)"
  mkdir -p "$dir"
  for db in "$PG_DB" "${URMS_DB:-urms_db}"; do
    pg_dump -h postgres -U "$PG_USER" -Fc -f "$dir/$db.dump" "$db"
  done
  if [ -d /data/uploads ]; then
    tar -czf "$dir/urms-uploads.tar.gz" -C /data uploads
  fi
  find /backups -mindepth 1 -maxdepth 1 -type d -mtime +"$KEEP" -exec rm -rf {} +
  echo "[backup] $(date '+%F %T') เสร็จ -> $dir ($(du -sh "$dir" | cut -f1))"
}

[ "${1:-}" = "now" ] && { run_backup; exit 0; }

echo "[backup] เริ่มทำงาน: สำรองทุกวันเวลา ${HOUR}:00, เก็บ ${KEEP} วัน"
while true; do
  now=$(date +%s)
  next=$(date -d "today ${HOUR}:00" +%s 2>/dev/null || date -D "%H:%M" -d "${HOUR}:00" +%s)
  [ "$next" -le "$now" ] && next=$((next + 86400))
  sleep $((next - now))
  run_backup || echo "[backup] ผิดพลาด $(date '+%F %T')" >&2
done
