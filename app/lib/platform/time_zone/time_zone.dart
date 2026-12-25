/// 기기의 IANA 시간대 이름 읽기 (00 §8.4, 스프린트 5A 결정 ④: 새 패키지 없이). 플랫폼 분기는 이 폴더에서만 한다 (CLAUDE.md §3).
///
/// - 웹: `Intl.DateTimeFormat().resolvedOptions().timeZone` (`web/time_zone_web.dart`).
/// - 안드로이드(`dart:io`): `MainActivity` 의 메서드 채널 (`android/time_zone_android.dart`).
/// - 그 밖: null.
///
/// 읽지 못하면 null 이다. 이름을 시간대로 바꾸는 일과 대신 쓸 값은 `core/clock/device_time_zones.dart` 가 정한다.
library;

export 'time_zone_stub.dart'
    if (dart.library.js_interop) 'web/time_zone_web.dart'
    if (dart.library.io) 'android/time_zone_android.dart';
