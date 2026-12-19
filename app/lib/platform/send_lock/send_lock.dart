/// 쓰기 대기열 보내기 권한의 플랫폼 구현 (Q33 결정, Q63). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// 웹: 브라우저 Web Locks (`navigator.locks`, 배타, 이름 `todo-send-queue:<사용자 ID>`)로 보내기를 한 탭만 한다.
/// 웹이 아니거나 `navigator.locks` 가 없는 환경은 늘 권한 있음이다 (Q63 (2)).
library;

export 'send_lock_stub.dart'
    if (dart.library.js_interop) 'web/send_lock_web.dart';
