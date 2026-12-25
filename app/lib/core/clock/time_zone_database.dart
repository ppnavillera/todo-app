/// timezone 데이터베이스 한 번 초기화 (웹에서도 파일 입출력 없이 동작한다).
///
/// 옛 이름과 다른 지역에 합쳐진 이름(`Europe/Amsterdam`·`Asia/Kuala_Lumpur` 등)까지 든 `latest_all.dart` 를 쓴다. `latest.dart` 는
/// 그 이름들이 없어 기기 시간대를 모르게 된다.
///
/// `lib/core/rules/` 가 아니라 여기에 둔다. 스프린트 5A 부터 앱(`AppTimeZones`)이 가져오므로 웹 번들에 들어간다.
library;

import 'package:timezone/data/latest_all.dart' as tzdata;

var _initialized = false;

/// 여러 번 불러도 한 번만 초기화한다.
void ensureTimeZoneDatabase() {
  if (_initialized) {
    return;
  }
  tzdata.initializeTimeZones();
  _initialized = true;
}
