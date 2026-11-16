import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/focus/focus.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

void main() {
  initZones();

  runCases('s5_14_3_end_alert.json', '§5.14.3 종료 알림 판정 (shared-testdata)', (c, zone) {
    final now = instantOf(parseWall(c.input['now'] as String), zone);
    final alert = shouldAlertEnd(
      started: c.input['started'] as bool,
      restoring: c.input['restoring'] as bool,
      now: now,
      deviceZone: zone,
      stateChanged: c.input['changed'] as bool,
      focusId: c.input['focusId'] as String,
      lastAlertedId: c.input['lastAlertedId'] as String?,
    );
    expect(alert, c.expect['alert']);
  });

  group('§5.14.3 집중 종료와 휴식 종료는 마지막으로 알린 ID 를 따로 저장한다', () {
    test('§5.14.3 같은 집중 ID 로 집중 종료를 알린 뒤에도 휴식 종료는 처음 한 번 알린다', () {
      var log = const EndAlertLog();
      log = log.recorded(AlertKind.focusEnd, 'f1');
      expect(log.last(AlertKind.focusEnd), 'f1');
      expect(log.last(AlertKind.breakEnd), isNull);
      final zone = zoneOf(seoul);
      final now = instantOf(parseWall('2026-10-21T14:00'), zone);
      bool alert(AlertKind k) => shouldAlertEnd(
          started: true, restoring: false, now: now, deviceZone: zone, stateChanged: true, focusId: 'f1', lastAlertedId: log.last(k));
      expect(alert(AlertKind.focusEnd), isFalse);
      expect(alert(AlertKind.breakEnd), isTrue);
      log = log.recorded(AlertKind.breakEnd, 'f1');
      expect(alert(AlertKind.breakEnd), isFalse);
    });
  });
}
