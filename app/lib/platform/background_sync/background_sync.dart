/// 안드로이드 주기 동기화(백그라운드). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// - 안드로이드(`dart:io`): `workmanager` 로 주기 작업을 등록하고, 앱 본체의 세션 응답 포트를 올린다
///   (`android/background_sync_android.dart`, 규칙은 순수 파일 `periodic_registration.dart`·`lib/data/sync/session_link.dart`).
/// - 웹: 아무것도 하지 않는다 (`background_sync_stub.dart`).
library;

export 'background_sync_api.dart';
export 'background_sync_stub.dart'
    if (dart.library.io) 'android/background_sync_android.dart';
