import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';
import '../../support/sync_harness.dart';

/// 빠른 추가가 저장하는 `time_zone` 과 「오늘」은 기기 시간대를 따른다 (00 §8.4, 5A 계약 1장·A2).
/// 시계는 2026-11-10 02:00 UTC: 서울은 11-10, 뉴욕은 11-09 다.
void main() {
  Future<Map<String, Object?>> addToToday(
    WidgetTester tester,
    Future<String?> Function() readName,
  ) async {
    final bed = await openMenuApp(
      tester,
      harness: SyncHarness.create(
        clock: FakeClock(DateTime.utc(2026, 11, 10, 2)),
      ),
      seed: (bed) => bed.harness.remote.tables['user_settings']!.add(
        settingsRow({'today': 'show'}),
      ),
      readTimeZoneName: readName,
    );
    await tester.tap(menuLine('오늘'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await openQuickAdd(tester);
    await typeAndSend(tester, '새 일');
    await closeQuickAddWithEsc(tester);
    await tester.pump(const Duration(seconds: 1));
    final payload = {...bed.harness.remote.insertedPayloads.last};
    expect(find.text('새 일'), findsOneWidget, reason: '「오늘」 보기에 남는다');
    await closeApp(tester, bed);
    return payload;
  }

  group('00 §8.4 빠른 추가의 시간대 (A2)', () {
    testWidgets('§8.4 기기가 뉴욕이면 time_zone 은 뉴욕이고 「오늘」은 뉴욕의 날짜다', (tester) async {
      final row = await addToToday(tester, () async => 'America/New_York');
      expect(row['time_zone'], 'America/New_York');
      expect(row['start_local'], '2026-11-09T00:00');
    });

    testWidgets('§8.4 기기가 서울이면 time_zone 은 서울이고 「오늘」은 서울의 날짜다', (tester) async {
      final row = await addToToday(tester, () async => 'Asia/Seoul');
      expect(row['time_zone'], 'Asia/Seoul');
      expect(row['start_local'], '2026-11-10T00:00');
    });

    testWidgets('§8.4 이름을 읽지 못하면 임시값을 적는다 (5A 계약 1장)', (tester) async {
      final row = await addToToday(tester, () async => null);
      expect(row['time_zone'], quickAddTimeZoneName);
      expect(row['start_local'], '2026-11-10T00:00');
    });

    testWidgets('§8.4 모르는 이름이면 다른 지역 이름을 대신 적지 않는다', (tester) async {
      final row = await addToToday(tester, () async => 'Mars/Olympus');
      expect(row['time_zone'], isNull);
      expect(row['start_local'], '2026-11-10T00:00');
    });
  });
}
