// 스프린트 4B-3 평가자 도우미: 단색 PNG 를 코드로 만든다(원본 그림 아님). 내보내기만 있고 단독 실행하면 아무것도 하지 않는다(run-all).
import { deflateSync } from 'node:zlib';
function crc32(buf) { let c, crc = 0xffffffff; for (let n = 0; n < buf.length; n++) { c = (crc ^ buf[n]) & 0xff; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crc = (crc >>> 8) ^ c; } return (crc ^ 0xffffffff) >>> 0; }
function chunk(type, data) { const len = Buffer.alloc(4); len.writeUInt32BE(data.length); const td = Buffer.concat([Buffer.from(type), data]); const c = Buffer.alloc(4); c.writeUInt32BE(crc32(td)); return Buffer.concat([len, td, c]); }
export function makePng(w = 24, h = 24, rgb = [40, 120, 200]) {
  const raw = Buffer.alloc((w * 3 + 1) * h);
  for (let y = 0; y < h; y++) { raw[y * (w * 3 + 1)] = 0; for (let x = 0; x < w; x++) raw.set(rgb, y * (w * 3 + 1) + 1 + x * 3); }
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
if (process.argv[1] && process.argv[1].endsWith('sprint-4B-3-png.mjs')) {
  if (process.argv[2]) { (await import('node:fs')).writeFileSync(process.argv[2], makePng(24, 24, [40, 120, 200])); console.log(`SKIP PNG 파일을 썼다: ${process.argv[2]}`); }
  else console.log('SKIP LIB 4B-3 PNG 도우미 — 단독 실행은 아무것도 하지 않는다(판정 없음)');
}
