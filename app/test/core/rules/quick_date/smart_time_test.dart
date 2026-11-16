import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/time_zones.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

void main() {
  initZones();

  runCases('s5_6_smart_time.json', '§5.6 스마트 시간 (shared-testdata)', (c, zone) {
    final zones = FakeTimeZones(appZone: zone, deviceZone: zone);
    final now = instantOf(parseWall(c.input['now'] as String), zone);
    switch (c.input['op']) {
      case 'pick':
        expect(pickSmartTime(now: now, zones: zones).name, c.expect['smart']);
      case 'start':
        final s =
            (c.input['settings'] as Map?)?.cast<String, dynamic>() ?? const {};
        final result = smartTimeStart(
          SmartTime.values.byName(c.input['smart'] as String),
          now: now,
          zones: zones,
          settings: SmartTimeSettings(
            morning: s['morning'] as int?,
            afternoon: s['afternoon'] as int?,
            evening: s['evening'] as int?,
            night: s['night'] as int?,
          ),
          useDefaultWhenUnset: (c.input['useDefault'] ?? true) as bool,
        );
        expect(result == null ? null : formatWall(result), c.expect['start']);
      default:
        fail('모르는 op');
    }
  });
}
