/// 「이 실행이 아직 켜져 있는가」 (00 §8.3, Q179, `data/sync/run_presence.dart`). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// - 웹: 페이지마다 Web Locks 를 하나 쥐고, 다른 탭의 것은 `navigator.locks.query()` 로 본다(잠금을 얻으려 하지 않으므로
///   남을 방해하지 않는다). `navigator.locks` 가 없으면 null — 엔진은 자기 실행만 켜져 있는 것으로 본다.
/// - 그 밖(안드로이드·VM): 늘 null. 대기열을 보내는 실행이 하나뿐이다(주기 작업은 당겨오기만 한다).
library;

export 'run_presence_stub.dart'
    if (dart.library.js_interop) 'web/run_presence_web.dart';
