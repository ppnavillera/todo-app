/// 네트워크 복구 알림 (00 §8.1 당겨오는 때 「네트워크 복구」). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// 웹: 브라우저 `online` 이벤트 (`dart:js_interop`, 새 패키지 없음). 웹이 아니면 비어 있는 스트림이다 —
/// 안드로이드 연결 상태 감지는 플러그인이 필요해 3단계 계약에서 사람에게 묻는다 (Q31). 그동안은 재시도 타이머만 쓴다.
library;

export 'connectivity_stub.dart' if (dart.library.js_interop) 'web/connectivity_web.dart';
