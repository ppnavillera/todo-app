// 스프린트 4B-3 평가자 도우미 (A18): 부모 연결 화면 그림에서 선택 원·제목·목록 이름 자리를 픽셀로 잰다.
// 사용: node sprint-4B-3-measure22.mjs <원본.png> <우리.png>. 인자가 없으면 아무것도 하지 않고 0 으로 끝난다(run-all 이 단독 실행한다).
import { readFileSync } from 'node:fs';
import { chromium } from 'playwright';
const files = process.argv.slice(2);
if (files.length < 2) { console.log('SKIP MEASURE22 — 인자가 없으면 하지 않는다(판정 없음)'); process.exit(0); }
const br = await chromium.launch(); const p = await br.newPage();
for (const f of files) {
  const m = await p.evaluate(async (b64) => {
    const i = new Image(); i.src = 'data:image/png;base64,' + b64; await i.decode();
    const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const g = c.getContext('2d'); g.drawImage(i, 0, 0);
    const W = c.width, H = c.height, d = g.getImageData(0, 0, W, H).data;
    const L = (x, y) => { const k = (y * W + x) * 4; return d[k] + d[k + 1] + d[k + 2]; };
    const bands = (x0, x1, y0, y1, thr, min) => { const o = []; let s = -1; for (let y = y0; y <= y1; y++) { let hit = false; if (y < y1) for (let x = x0; x < x1; x++) if (L(x, y) < thr) { hit = true; break; } if (hit && s < 0) s = y; if (!hit && s >= 0) { if (y - s >= min) o.push([s, y - 1]); s = -1; } } return o; };
    const box = (x0, x1, y0, y1, thr) => { let l = 1e9, r = -1, t = 1e9, b = -1; for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) if (L(x, y) < thr) { l = Math.min(l, x); r = Math.max(r, x); t = Math.min(t, y); b = Math.max(b, y); } return r < 0 ? null : { l, r, t, b, w: r - l + 1, h: b - t + 1 }; };
    return bands(70, 135, 380, H, 690, 30).map(([t, b]) => { const cy = (t + b) / 2; const y0 = Math.max(0, Math.round(cy - 45)), y1 = Math.min(H, Math.round(cy + 34)); return { circle: box(60, 140, t, b + 1, 690), cy, title: box(142, 700, y0, y1, 400), list: box(700, 1000, Math.round(cy), Math.min(H, Math.round(cy + 100)), 660) }; });
  }, readFileSync(f).toString('base64'));
  console.log(f.split('/').pop(), 'gaps', m.slice(1).map((x, k) => x.cy - m[k].cy).join(','));
  for (const r of m) console.log('  ', JSON.stringify(r));
}
await br.close();
