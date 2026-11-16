import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/time_zones.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/zones.dart';

void main() {
  initZones();

  test('§5.6 Q38 벽시계 값은 UTC 플래그가 켜진 DateTime 이고 문자열로 왕복한다', () {
    final w = parseWall('2026-10-21T09:00');
    expect(w.isUtc, isTrue);
    expect(formatWall(w), '2026-10-21T09:00');
    expect(formatWall(parseWall('2026-10-21T09:00:40')), '2026-10-21T09:00:40');
    expect(formatWall(parseWall('2026-10-21')), '2026-10-21T00:00');
    expect(() => parseWall('2026-10-21T09:00Z'), throwsFormatException);
  });

  test('§5.10.3 달력 더하기: 3월 31일의 1개월 전은 2월 28일, 2월 29일에 1년 더하면 2월 28일', () {
    expect(formatWall(addMonths(parseWall('2026-03-31T09:00'), -1)), '2026-02-28T09:00');
    expect(formatWall(addYears(parseWall('2028-02-29T09:00'), 1)), '2029-02-28T09:00');
    expect(formatWall(addDays(parseWall('2026-10-31T09:00'), 1)), '2026-11-01T09:00');
  });

  forEachZone('§5.6 Q38 벽시계 ↔ 시점 변환은 주입한 시간대로만 한다', (zone, name) {
    test('§5.6 같은 시점을 벽시계로 바꿨다 되돌리면 같다 (서머타임 없는 날)', () {
      final instant = DateTime.utc(2026, 10, 21, 0, 0); // 2026-10-21T00:00Z
      final wall = wallOf(instant, zone);
      expect(instantOf(wall, zone).toUtc(), instant);
      expect(formatWall(wall), name == seoul ? '2026-10-21T09:00' : '2026-10-20T20:00');
    });
  });

  test('§5.6 Q38 FakeTimeZones 는 앱·기기 시간대를 따로 돌려준다', () {
    final tzs = FakeTimeZones(appZone: zoneOf(seoul), deviceZone: zoneOf(newYork));
    expect(tzs.appZone.name, seoul);
    expect(tzs.deviceZone.name, newYork);
  });

  test('§5.10.3 Q38 서머타임 날(2026-03-08 봄, 2026-11-01 가을)의 하루 길이를 시점으로 확인한다', () {
    final ny = zoneOf(newYork);
    int hours(String day, String next) =>
        instantOf(parseWall(next), ny).difference(instantOf(parseWall(day), ny)).inHours;
    expect(hours('2026-03-08', '2026-03-09'), 23);
    expect(hours('2026-11-01', '2026-11-02'), 25);
  });
}
