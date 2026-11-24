// สร้างค่าลับทั้งหมดลงใน .env — ใช้ได้ทั้ง Windows / macOS / Linux (ต้องมี Node.js)
//   node scripts/gen-secrets.mjs
// ทำแบบเดียวกับ gen-secrets.sh: SSO_PRIVATE_KEY, URMS_API_KEY, JWT_SECRET
// และ PG_PASSWORD (เฉพาะถ้ายังเป็น "change-me")  ค่าอื่นใน .env ไม่ถูกแตะ
import { generateKeyPairSync, randomBytes } from "node:crypto";
import { existsSync, readFileSync, writeFileSync, copyFileSync, chmodSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const envPath = join(root, ".env");
if (!existsSync(envPath)) copyFileSync(join(root, ".env.example"), envPath);

const { privateKey } = generateKeyPairSync("rsa", {
  modulusLength: 2048,
  privateKeyEncoding: { type: "pkcs8", format: "pem" },
  publicKeyEncoding: { type: "spki", format: "pem" },
});
const hex = (n) => randomBytes(n).toString("hex");

let text = readFileSync(envPath, "utf8").replace(/\r\n/g, "\n");
const lines = text.split("\n");
const set = (name, value) => {
  const line = `${name}="${value}"`;
  const i = lines.findIndex((l) => l.startsWith(`${name}=`));
  if (i >= 0) lines[i] = line; else lines.push(line);
};

set("SSO_PRIVATE_KEY", privateKey.trim().replace(/\n/g, "\\n")); // เก็บเป็นบรรทัดเดียว (\n)
set("URMS_API_KEY", hex(32));
set("JWT_SECRET", hex(32));
const pg = lines.find((l) => l.startsWith("PG_PASSWORD="));
if (!pg || /^PG_PASSWORD="?change-me"?/.test(pg)) set("PG_PASSWORD", hex(16));

writeFileSync(envPath, lines.join("\n").replace(/\n*$/, "\n"));
try { chmodSync(envPath, 0o600); } catch { /* Windows ไม่มี chmod */ }
console.log("สร้าง SSO_PRIVATE_KEY, URMS_API_KEY, JWT_SECRET (และ PG_PASSWORD ถ้ายังเป็นค่าเริ่มต้น) ใน .env แล้ว");
console.log("อย่าแชร์หรือ commit ไฟล์ .env");
