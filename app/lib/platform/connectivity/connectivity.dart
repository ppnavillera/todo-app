/// 네트워크 복구 알림 (00 §8.1 당겨오는 때 「네트워크 복구」). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// - 웹: 브라우저 `online` 이벤트 (`web/connectivity_web.dart`, `dart:js_interop`, 새 패키지 없음).
/// - 안드로이드(`dart:io`): `connectivity_plus` 의 연결 상태를 「연결 없음 → 연결됨」 전환으로 바꾼다
///   (`android/connectivity_android.dart`, 판정은 순수 변환 `recovery_events.dart`, Q31·Q68).
/// - 그 밖: 비어 있는 스트림(재시도 타이머만 쓴다).
library;

export 'connectivity_stub.dart'
    if (dart.library.js_interop) 'web/connectivity_web.dart'
    if (dart.library.io) 'android/connectivity_android.dart';
