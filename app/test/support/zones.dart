/// 날짜 테스트를 두 시간대(`Asia/Seoul`, 서머타임이 있는 `America/New_York`)로 두 번 돌리는 보조 (CLAUDE.md §4).
///
/// 기대값을 기기 시간대에서 계산하지 않는다 — `TZ=America/New_York flutter test test/core` 도 같은 수가 통과해야 한다.
/// 이 파일은 Chrome 에서도 돌아야 하므로 `dart:io` 를 가져오지 않는다.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zone_database.dart';

const String seoul = 'Asia/Seoul';
const String newYork = 'America/New_York';
const List<String> testZones = [seoul, newYork];

/// 시간대 데이터베이스를 한 번 초기화한다.
void initZones() => ensureTimeZoneDatabase();

/// [name] 그룹을 시간대마다 한 번씩 만든다. 이름 앞에 `[Asia/Seoul]`·`[America/New_York]` 가 붙어 § 번호가 이름에 남는다.
/// [body] 는 그 시간대의 `tz.Location` 을 받는다.
void forEachZone(String name, void Function(tz.Location zone, String zoneName) body, {List<String> zones = testZones}) {
  ensureTimeZoneDatabase();
  for (final zoneName in zones) {
    group('[$zoneName] $name', () => body(tz.getLocation(zoneName), zoneName));
  }
}

tz.Location zoneOf(String name) {
  ensureTimeZoneDatabase();
  return tz.getLocation(name);
}
