#!/bin/bash
# สร้างฐานข้อมูลของ URMS ตอนเริ่ม postgres ครั้งแรก (volume ว่าง)
set -e
psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "CREATE DATABASE \"${URMS_DB:-urms_db}\""
