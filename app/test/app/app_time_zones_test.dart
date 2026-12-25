import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_time_zones.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

import '../support/app_harness.dart';
import '../support/menu_steps.dart';
import '../support/sync_harness.dart';

void main() {
  // 2026-11-10 02:00 UTC: 서울은 11-10, 뉴욕은 11-09.
  FakeClock clock() => FakeClock(DateTime.utc(2026, 11, 10, 2));

  group('00 §8.4 앱 시간대 (5A 결정 ④: 기기 시간대)', () {
    test('§8.4 읽기 전에는 시계의 달력, 읽은 뒤에는 그 시간대의 날짜이고 한 번 알린다', () async {
      final zones = AppTimeZones(
        clock: clock(),
        readName: () async => 'America/New_York',
      );
      var changes = 0;
      zones.addListener(() => changes++);
      expect(zones.today, DateTime.utc(2026, 11, 10));
      await zones.refresh();
      await zones.refresh();
      expect(zones.today, DateTime.utc(2026, 11, 9));
      expect(zones.zones.appZone.name, 'America/New_York');
      expect(zones.zones.deviceZone.name, 'America/New_York');
      expect(changes, 1);
    });

    test('§8.4 다시 읽어 바뀌면 따르고, 읽지 못하면 앞의 이름을 둔다', () async {
      String? name = 'America/New_York';
      var fails = false;
      final zones = AppTimeZones(
        clock: clock(),
        readName: () async => fails ? throw StateError('x') : name,
      );
      await zones.refresh();
      name = 'Asia/Seoul';
      await zones.refresh();
      expect(zones.today, DateTime.utc(2026, 11, 10));
      expect(await zones.timeZoneForNewSchedule(), 'Asia/Seoul');
      fails = true;
      await zones.refresh();
      expect(await zones.timeZoneForNewSchedule(), 'Asia/Seoul');
    });

    test('§8.4 새 일정의 time_zone: 읽기 실패는 임시값, 모르는 이름은 없음', () async {
      Future<String?> of(Future<String?> Function()? read) =>
          AppTimeZones(clock: clock(), readName: read).timeZoneForNewSchedule();
      expect(await of(null), quickAddTimeZoneName);
      expect(await of(() async => null), quickAddTimeZoneName);
      expect(await of(() async => ' '), quickAddTimeZoneName);
      expect(await of(() => throw StateError('x')), quickAddTimeZoneName);
      expect(await of(() async => 'Mars/Olympus'), isNull);
      expect(await of(() async => 'Asia/Calcutta'), 'Asia/Kolkata');
    });

    test('§8.4 정리한 뒤에 끝난 읽기는 알리지 않는다', () async {
      final gate = Completer<String?>();
      final zones = AppTimeZones(clock: clock(), readName: () => gate.future);
      final reading = zones.refresh();
      zones.dispose();
      gate.complete('Asia/Seoul');
      await reading;
    });
  });

  group('00 §8.4 화면의 「오늘」', () {
    testWidgets('§8.4 늦게 읽은 시간대와 앞으로 온 뒤 바뀐 시간대를 목록이 따른다', (tester) async {
      final gate = Completer<String?>();
      var name = gate.future;
      final bed = await openMenuApp(
        tester,
        harness: SyncHarness.create(clock: clock()),
        readTimeZoneName: () => name,
        seed: (bed) {
          bed.harness.remote.tables['user_settings']!.add(
            settingsRow({'today': 'show'}),
          );
          bed.harness.remote.tables['tasks']!.add(
            taskIn(
              't1',
              SyncHarness.inboxId,
              title: '서울의 오늘',
              start: '2026-11-10T00:00',
            )..['is_all_day'] = true,
          );
        },
      );
      await tester.tap(menuLine('오늘'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('서울의 오늘'), findsOneWidget, reason: '읽기 전: 시계의 날짜');

      gate.complete('America/New_York');
      await settle(tester);
      expect(find.text('서울의 오늘'), findsNothing, reason: '뉴욕에서는 내일이다');

      name = Future.value('Asia/Seoul');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      expect(find.text('서울의 오늘'), findsOneWidget);
      await closeApp(tester, bed);
    });
  });
}
