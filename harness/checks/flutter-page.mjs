// Flutter 웹 페이지를 열고 화면이 나타날 때까지 기다린다. 이유는 harness/checks/README.md "헤드리스 스크린샷".
//
// `flutter run -d web-server`(디버그)를 새로 띄운 뒤 첫 탭은 main 이 시작되지 않고 멈춘다.
// 같은 탭을 새로고침하면 바로 뜨므로, 제한 시간 안에 화면이 없으면 새로고침한다.

const VIEW = 'flutter-view, flt-glass-pane';

export async function openFlutter(page, url, { limitMs = 60000, retryMs = 15000 } = {}) {
  const deadline = Date.now() + limitMs;
  await page.goto(url);
  for (;;) {
    const left = deadline - Date.now();
    if (left <= 0) throw new Error(`${limitMs}ms 안에 Flutter 화면이 나타나지 않음: ${url}`);
    try {
      await page.waitForSelector(VIEW, { state: 'attached', timeout: Math.min(retryMs, left) });
      return;
    } catch {
      if (deadline - Date.now() > 0) await page.reload();
    }
  }
}
