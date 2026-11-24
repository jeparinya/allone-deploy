# ติดตั้งทดสอบบน IP ภายใน (All-ONE-APP + URMS)

ทั้งชุดรันด้วย Docker: **nginx** (พอร์ต 80) → **All-ONE-APP** (login กลาง) + **URMS** + Redis + PostgreSQL (สำเนาจากฐานจริง)

ฐานข้อมูลแยกกัน 2 ฐานใน PostgreSQL ตัวเดียว: `PG_DB` (All-ONE-APP) และ `URMS_DB` (URMS)
ทั้งสองระบบรัน `prisma migrate deploy` เองทุกครั้งที่ container เริ่ม

```
http://<IP>/              → พาไป /All-ONE-APP
http://<IP>/All-ONE-APP   → login กลาง / หน้ารวมระบบ
http://<IP>/URMS          → ระบบความเสี่ยง (login ผ่าน All-ONE-APP)
```

## ก่อนเริ่ม (สำคัญ)

1. **ลงทะเบียน Redirect URI กับ MOPH / Provider ID**: `http://<IP>/All-ONE-APP/moph/callback`
   ถ้ายังไม่ได้ลงทะเบียน หน้า Provider ID จะไม่ยอมพากลับ และ login ไม่ผ่าน
2. เครื่องทดสอบต้องมี Docker + docker compose, git และ openssl
3. วางโฟลเดอร์ทั้ง 3 ไว้ข้างกัน:
   ```
   risk/            ← git checkout cutover-urms
   urms/
   allone-deploy/   ← โฟลเดอร์นี้
   ```

## ขั้นตอน

```bash
cd allone-deploy

# 1) ตั้งค่า: แก้ PUBLIC_URL (เช่น http://192.168.1.10) ใน .env (ดู IP ด้วย: hostname -I)
#    ค่า MOPH_* เติมจาก risk/.env ไว้ให้แล้ว
nano .env

# 2) สร้างกุญแจ/รหัสลับ (SSO_PRIVATE_KEY, URMS_API_KEY, JWT_SECRET, PG_PASSWORD)
./scripts/gen-secrets.sh          # Windows: node scripts/gen-secrets.mjs

# 3) สำรองฐานจริง แล้ววางไว้ใน backup/  (รันที่เครื่องฐานข้อมูลจริง)
#    pg_dump -Fc -h <ip-ฐานจริง> -U <user> -d hrms_risk_db -f hrms.dump
cp /path/to/hrms.dump backup/hrms.dump

# 4) นำสำเนามาใส่ แยกข้อมูล URMS ไปฐาน URMS_DB แล้ว build + เปิดทั้งระบบ
#    (ครั้งแรก build นานหลายนาที)
./scripts/restore-and-split.sh backup/hrms.dump
docker compose ps

# ไม่มีสำเนาฐานจริง? เริ่มจากฐานว่างได้เลย:
#   docker compose up -d --build
#   แล้วใส่ข้อมูลตั้งต้น: docker compose exec urms npx tsx prisma/seed.ts --confirm
```

## ทดสอบ

| ทดสอบ | สิ่งที่ควรเห็น |
| --- | --- |
| เปิด `http://<IP>/URMS` | ถูกพาไปหน้าเข้าสู่ระบบ มีกล่อง “จะพากลับไปที่ URMS” |
| login ด้วย Provider ID | กลับมาที่หน้าแรก URMS (`/URMS/v2`) เอง |
| เปิด `http://<IP>/All-ONE-APP/.well-known/jwks.json` | เห็น public key 1 ตัว (kid `aoa-1`) |
| รายงานความเสี่ยง + แนบรูป | ได้รหัสเรื่อง รูปเปิดได้ |
| เปิด URL รูปในหน้าต่าง Incognito | ได้ 401 (ไม่เห็นรูป) |
| รอ 10 นาทีแล้วกดเมนูต่อ | ใช้งานต่อได้ ไม่ต้อง login ใหม่ (ต่ออายุเงียบ ๆ) |
| ออกจากระบบใน URMS แล้วเปิด All-ONE-APP | ต้อง login ใหม่ (ออกทุกระบบ) |

## คำสั่งที่ใช้บ่อย

```bash
docker compose logs -f portal urms      # ดู log
docker compose restart urms              # รีสตาร์ต
docker compose down                      # หยุด (ข้อมูลยังอยู่)
docker compose down -v                   # ลบทิ้งหมดรวมฐานข้อมูลทดสอบ แล้วเริ่มใหม่ที่ข้อ 4
```

## Production (HTTPS)

ใช้ไฟล์ซ้อน `docker-compose.prod.yml` (HTTPS ที่ nginx, จำกัดขนาด log, Let's Encrypt แบบเลือกได้)
ตั้ง `PUBLIC_URL="https://<ชื่อเครื่อง>"` ใน .env แล้วเลือก certificate หนึ่งแบบ:

```bash
# ก) cert ภายใน รพ.: วางไฟล์ nginx/certs/fullchain.pem + privkey.pem  (หรือสร้าง self-signed)
./scripts/self-signed-cert.sh risk.uttaradit.local 10.0.0.10
docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d --build

# ข) Let's Encrypt (โดเมนจริง + พอร์ต 80 เปิดจากอินเทอร์เน็ต): ตั้ง LE_DOMAIN, LE_EMAIL ใน .env
./scripts/letsencrypt-init.sh
```

ขั้นตอนเต็ม (เตรียมเครื่อง Ubuntu, firewall, สำรองข้อมูลนอกเครื่อง, อัปเดต, checklist) ดูในคู่มือติดตั้ง Production

## สำรองและกู้ข้อมูล

service `backup` สำรองทุกวันเวลา `BACKUP_HOUR` (ค่าเริ่มต้น 02:00 เวลาไทย) ไว้ที่ `./backups/<วันที่_เวลา>/`
ประกอบด้วย `<PG_DB>.dump`, `<URMS_DB>.dump` และ `urms-uploads.tar.gz` เก็บย้อนหลัง `BACKUP_KEEP_DAYS` วัน (ค่าเริ่มต้น 14)

```bash
docker compose run --rm backup now                       # สำรองทันที
docker compose logs backup                               # ดูผลการสำรอง
./scripts/restore-backup.sh backups/2026-10-27_0200      # กู้ข้อมูล (เขียนทับของเดิม)
```

ควรคัดลอกโฟลเดอร์ `backups/` ไปเก็บอีกเครื่องหรือ NAS เป็นประจำ (สำรองไว้เครื่องเดียวกันไม่พอถ้าดิสก์เสีย)
ทดสอบกู้ข้อมูลจริงอย่างน้อยเดือนละครั้ง

## หมายเหตุ

- ใช้ HTTP ธรรมดา (ทดสอบในวง LAN) — ระบบจริงต้องเปิด HTTPS ที่ nginx
- ฐานข้อมูลในเครื่องทดสอบเป็น **สำเนา** แยกจากฐานจริง ทดสอบสคริปต์แยกตารางได้ปลอดภัย
- ไฟล์แนบเก่า (`risk/public/uploads`, `risk/storage/uploads`) ถ้าต้องการให้เปิดได้ ให้คัดลอกเข้า volume:
  `docker compose cp ../risk/public/uploads/. urms:/data/uploads/`
