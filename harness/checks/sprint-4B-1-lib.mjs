// 스프린트 4B-1 웹 공통 도우미 (평가자 작성, 계약 harness/contracts/sprint-4B-1.md 10.1 · Q101 (a)).
// 행의 `{제목} 수정` 단추 대신 「행 제목 영역 `{제목} 열기` → 상세 → `상세 제목` 칸 → 닫기」로 제목을 고친다.
// 내보내기만 있고 단독 실행하면 아무것도 하지 않고 0 으로 끝난다(run-all.sh 가 sprint-* 를 모두 실행한다, 계약 5장).
// 앱이 보장하는 것(계약 3장·2장·H-g): `{제목} 열기` 가 행마다 하나, 상세 루트 `할 일 상세` 하나, 닫으면 예약된 저장이 바로 나간다.

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function until(fn, limit = 20000, step = 150) {
  const t0 = Date.now();
  for (;;) {
    const v = await fn().catch(() => null);
    if (v) return v;
    if (Date.now() - t0 >= limit) return null;
    await sleep(step);
  }
}
const exact = (page, role, name) => page.getByRole(role, { name, exact: true });

export const detailRoot = (page) => page.getByRole('group', { name: '할 일 상세', exact: true }).or(page.locator('flt-semantics[aria-label="할 일 상세"]')).first();
export const detailOpenCount = (page) => page.locator('flt-semantics[aria-label="할 일 상세"]').count();

// 행 찾기: 「{제목} 열기」 단추(행 제목 영역). 4A-2 까지의 「{제목} 수정」 단추 대신 쓴다.
export const rowLocator = (page, title) => exact(page, 'button', `${title} 열기`);
// 화면에 보이는 행 제목 목록(위에서 아래). `{제목} 열기` 단추의 이름에서 뒤의 「 열기」를 뗀다.
export async function rowTitles(page) {
  return page.evaluate(() => {
    const out = [];
    for (const n of document.querySelectorAll('flt-semantics[role="button"]')) {
      const r = n.getBoundingClientRect();
      if (!r.width || !r.height) continue;
      const all = (n.getAttribute('aria-label') || n.innerText || '').trim();
      if (/ 열기$/.test(all) && !/^(메뉴|빠른 추가) /.test(all)) out.push({ title: all.replace(/ 열기$/, ''), y: Math.round(r.y), x: Math.round(r.x) });
    }
    return out.sort((a, b) => a.y - b.y);
  });
}

// 행을 화면 안으로 굴린 뒤(목록이 길면 Flutter 가 스크롤한다) 자리가 멈춘 것을 보고 그 가운데를 누른다.
// verify 가 true 면 열린 상세의 `상세 제목` 칸 값이 title 인지 본다(다른 행을 누른 것을 잡는다).
export async function openDetailByRow(page, title, { limit = 20000, verify = false } = {}) {
  const row = rowLocator(page, title).first();
  const ok = await until(async () => (await rowLocator(page, title).count()) > 0, limit);
  if (!ok) throw new Error(`행 「${title} 열기」 없음`);
  await row.scrollIntoViewIfNeeded().catch(() => {});
  let box = null;
  for (let k = 0; k < 10; k++) {
    await sleep(150);
    const b = await row.boundingBox().catch(() => null);
    if (b && box && Math.abs(b.y - box.y) < 1) { box = b; break; }
    box = b;
  }
  const vp = page.viewportSize();
  if (box && box.y >= 0 && box.y + box.height <= vp.height) await page.mouse.click(box.x + Math.min(40, box.width / 2), box.y + box.height / 2);
  else await row.click();
  const open = await until(async () => (await detailOpenCount(page)) > 0, 8000);
  if (!open) throw new Error(`「${title}」 상세가 열리지 않음`);
  await sleep(500);
  if (verify) {
    const f = exact(page, 'textbox', '상세 제목').first();
    await f.click();
    await until(async () => ['INPUT', 'TEXTAREA'].includes(await page.evaluate(() => document.activeElement?.tagName)), 4000, 80);
    await sleep(150);
    const v = await f.inputValue().catch(() => null);
    if (v !== title) throw new Error(`「${title} 열기」를 눌렀는데 상세 제목이 「${v}」`);
  }
}

export async function closeDetail(page) {
  const close = exact(page, 'button', '상세 닫기');
  if (await close.count()) await close.first().click();
  else await page.keyboard.press('Escape');
  const gone = await until(async () => (await detailOpenCount(page)) === 0, 8000);
  if (!gone) throw new Error('상세가 닫히지 않음');
  await sleep(300);
}

// 상세 제목 칸에 새 제목을 넣고 닫는다. 반환: 닫기를 누르기 직전 시각(ms) — 닫으면 예약된 저장이 바로 나간다(H-g).
export async function editTitleViaDetail(page, oldTitle, newTitle, { delay = 15 } = {}) {
  await openDetailByRow(page, oldTitle, { verify: true });
  const field = exact(page, 'textbox', '상세 제목');
  await field.click();
  const focused = await until(async () => (await page.evaluate(() => document.activeElement?.tagName)) === 'INPUT' || (await page.evaluate(() => document.activeElement?.tagName)) === 'TEXTAREA', 5000, 100);
  if (!focused) throw new Error('상세 제목 칸에 포커스가 가지 않음');
  await sleep(300);
  await page.keyboard.press('ControlOrMeta+A');
  await page.keyboard.press('Backspace');
  await page.keyboard.type(newTitle, { delay });
  const got = await field.inputValue().catch(() => null);
  if (got !== newTitle) throw new Error(`상세 제목 칸 값이 친 글과 다름 (길이 ${got?.length}/${newTitle.length})`);
  const t = Date.now();
  await closeDetail(page);
  return t;
}

if (process.argv[1] && process.argv[1].endsWith('sprint-4B-1-lib.mjs')) {
  console.log('SKIP LIB 4B-1 도우미 — 단독 실행은 아무것도 하지 않는다(판정 없음)');
}
