/// 시간대 주입 (B-flutter.md §5.1, spec §5.6 「앱 시간대」/「기기 시간대」).
///
/// 규칙 코드는 기기의 시간대를 직접 읽지 않고 [TimeZones] 를 받는다. 앱 시간대는 오늘·내일·알림 같은
/// 「앱이 정한 하루」에, 기기 시간대는 토요일·일요일·다음 월요일처럼 「기기의 달력」에 쓴다 (spec §5.6).
/// 기기 시간대를 실제로 읽는 구현은 플랫폼 층(`lib/platform`)이 이 인터페이스를 채운다 (이후 단계).
library;

import 'package:timezone/timezone.dart' as tz;

abstract interface class TimeZones {
  /// 앱 시간대 (사용자 설정, 00 §8.4 「사용자 기본 시간대」).
  tz.Location get appZone;

  /// 기기 시간대.
  tz.Location get deviceZone;
}

/// 이름으로 시간대를 고르는 구현. 이름은 IANA (`Asia/Seoul`). 데이터베이스를 먼저 초기화해야 한다
/// (`time_zone_database.dart`).
class NamedTimeZones implements TimeZones {
  NamedTimeZones({required String appZoneName, required String deviceZoneName})
      : appZone = tz.getLocation(appZoneName),
        deviceZone = tz.getLocation(deviceZoneName);

  @override
  final tz.Location appZone;

  @override
  final tz.Location deviceZone;
}

/// 테스트용: 앱·기기 시간대를 바꿔 끼운다.
class FakeTimeZones implements TimeZones {
  FakeTimeZones({required this.appZone, required this.deviceZone});

  @override
  tz.Location appZone;

  @override
  tz.Location deviceZone;
}
