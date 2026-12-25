import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/device_time_zones.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../support/zones.dart';

void main() {
  setUpAll(initZones);

  const nineHours = Duration(hours: 9);

  test('00 §8.4 읽은 이름이 있으면 그 시간대가 앱·기기 시간대다', () {
    for (final name in testZones) {
      final zones = deviceTimeZones(name, offsetNow: nineHours);
      expect(zones.appZone.name, name);
      expect(zones.deviceZone.name, name);
      expect(zones.storableName, name);
    }
  });

  test('00 §8.4 옛 IANA 이름은 지금 이름으로 읽는다 (브라우저가 돌려주는 Asia/Calcutta 등)', () {
    expect(knownTimeZoneName('Asia/Calcutta'), 'Asia/Kolkata');
    expect(knownTimeZoneName('Asia/Saigon'), 'Asia/Ho_Chi_Minh');
    expect(knownTimeZoneName('UTC'), 'Etc/UTC');
  });

  test('00 §8.4 다른 지역에 합쳐진 이름·옛 이름도 서울로 바꾸지 않는다', () {
    for (final name in const [
      'Europe/Amsterdam',
      'Europe/Stockholm',
      'Europe/Oslo',
      'Europe/Copenhagen',
      'Europe/Luxembourg',
      'Europe/Monaco',
      'Asia/Kuala_Lumpur',
      'Asia/Kuwait',
      'Asia/Bahrain',
      'Asia/Muscat',
      'Asia/Phnom_Penh',
      'Asia/Vientiane',
      'Africa/Accra',
      'Africa/Addis_Ababa',
      'America/Aruba',
      'America/Nassau',
      'Indian/Reunion',
      'Pacific/Chuuk',
      'US/Pacific',
      'US/Eastern',
      'Asia/Calcutta',
      'Europe/Kiev',
    ]) {
      expect(knownTimeZoneName(name), isNotNull, reason: name);
    }
  });

  test('00 §8.4 정말 모르는 이름이어도 서울 시간으로 바꾸지 않고 기기의 지금 시차를 쓴다', () {
    for (final raw in [null, '', '  ', 'GMT+09:00', 'Mars/Olympus']) {
      expect(knownTimeZoneName(raw), isNull, reason: '$raw');
      for (final offset in const [
        Duration(hours: -4),
        Duration(hours: 5, minutes: 45),
        Duration.zero,
      ]) {
        final zones = deviceTimeZones(raw, offsetNow: offset);
        final at = DateTime.utc(2027, 6, 10, 12);
        expect(
          wallOf(at, zones.appZone),
          at.add(offset),
          reason: '$raw $offset',
        );
        expect(zones.storableName, isNull);
        expect(zones.deviceZone, same(zones.appZone));
      }
    }
  });

  test('00 §8.4 고정 시차 시간대의 이름은 시차다', () {
    expect(fixedOffsetZone(const Duration(hours: -3, minutes: -30)).name, '-03:30');
  });

  test('00 §8.4 별칭의 대상은 모두 앱의 시간대 데이터베이스에 있다', () {
    final missing = [
      for (final target in timeZoneAliases.values)
        if (!tz.timeZoneDatabase.locations.containsKey(target)) target,
    ];
    expect(missing, isEmpty);
  });

}
