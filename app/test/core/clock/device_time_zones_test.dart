import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/device_time_zones.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

import '../../support/zones.dart';

void main() {
  setUpAll(initZones);

  test('00 §8.4 읽은 이름이 있으면 그 시간대가 앱·기기 시간대다', () {
    for (final name in testZones) {
      final zones = deviceTimeZones(name);
      expect(zones.appZone.name, name);
      expect(zones.deviceZone.name, name);
    }
  });

  test('00 §8.4 옛 IANA 이름은 지금 이름으로 읽는다 (브라우저가 돌려주는 Asia/Calcutta 등)', () {
    expect(resolveTimeZoneName('Asia/Calcutta'), 'Asia/Kolkata');
    expect(resolveTimeZoneName('Asia/Saigon'), 'Asia/Ho_Chi_Minh');
    expect(resolveTimeZoneName('UTC'), 'Etc/UTC');
  });

  test('00 §8.4 별칭의 대상은 모두 앱의 시간대 데이터베이스에 있다', () {
    final missing = [
      for (final target in timeZoneAliases.values)
        if (!tz.timeZoneDatabase.locations.containsKey(target)) target,
    ];
    expect(missing, isEmpty);
  });

  test('00 §8.4 읽지 못했거나 모르는 이름이면 임시값을 쓴다 (Q126)', () {
    for (final raw in [null, '', '  ', 'GMT+09:00', 'Mars/Olympus']) {
      expect(resolveTimeZoneName(raw), quickAddTimeZoneName, reason: '$raw');
    }
  });
}
