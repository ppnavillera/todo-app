// init.sh 가 부른다. 새 서버의 첫 탭을 대신 열어 화면이 실제로 뜨는지 확인한다.
// 컴파일 실패를 잡고, 이후 검사가 멈춘 첫 탭을 만나지 않게 한다 (README "헤드리스 스크린샷").
import { chromium } from 'playwright';
import { openFlutter } from './flutter-page.mjs';

const url = process.env.APP_URL ?? 'http://localhost:8080/';
const limitMs = Number(process.env.APP_WARMUP_LIMIT_MS ?? 180000);

const browser = await chromium.launch();
try {
  const page = await browser.newPage();
  await openFlutter(page, url, { limitMs });
} catch (e) {
  console.error(String(e.message).split('\n')[0]);
  process.exitCode = 1;
} finally {
  await browser.close();
}
