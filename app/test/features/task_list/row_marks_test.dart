import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 목록 줄의 날짜 색·오늘의 시각·반복 그림 (차1·차2, spec §5.11.2, 캡처 `46`·`62`).
/// 시계는 2026-11-10(화), 기기 시간대는 서울.
void main() {
  const overdueRed = Color(0xFFE13E39);

  Future<AppTestBed> openApp(
    WidgetTester tester,
    Map<String, Map<String, Object?>> tasks,
  ) => openMenuApp(
    tester,
    size: const Size(500, 900),
    seed: (bed) {
      bed.readTimeZoneName = () async => 'Asia/Seoul';
      var order = 0;
      for (final entry in tasks.entries) {
        bed.harness.remote.addTask({
          ...taskIn(
            't${order++}',
            SyncHarness.inboxId,
            title: entry.key,
            sortOrder: order.toDouble(),
          ),
          ...entry.value,
        });
      }
    },
  );

  Map<String, Object?> day(String date) => {
    'start_local': '${date}T00:00:00',
    'is_all_day': true,
    'time_zone': 'Asia/Seoul',
  };
  Map<String, Object?> at(String local, {String? due}) => {
    'start_local': local,
    'due_local': due,
    'is_all_day': false,
    'time_zone': 'Asia/Seoul',
  };

  Color? colorOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style?.color;

  testWidgets('§5.11.2 차1 지난 날짜는 빨강, 오늘·내일·앞으로의 날짜는 파랑이다', (tester) async {
    final bed = await openApp(tester, {
      '지난': day('2026-11-08'),
      '오늘 일': day('2026-11-10'),
      '내일 일': day('2026-11-11'),
      '앞날': day('2026-11-27'),
    });
    expect(colorOf(tester, '11월 8일'), overdueRed);
    expect(colorOf(tester, '오늘'), appPrimaryColor);
    expect(colorOf(tester, '내일'), appPrimaryColor);
    expect(colorOf(tester, '11월 27일'), appPrimaryColor);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.2 차2 오늘의 시각 있는 할 일은 「오늘」 대신 시각이다. 다른 날은 날짜다', (
    tester,
  ) async {
    final bed = await openApp(tester, {
      '오늘 오후': at('2026-11-10T16:00:00'),
      '오늘 오전 지남': at('2026-11-10T09:05:00'),
      '내일 시각': at('2026-11-11T16:00:00'),
      '지난 시각': at('2026-11-09T16:00:00'),
    });
    expect(find.text('오후 4:00'), findsOneWidget);
    expect(colorOf(tester, '오후 4:00'), appPrimaryColor);
    expect(find.text('오전 9:05'), findsOneWidget, reason: '지난 시각도 오늘이면 파랑');
    expect(colorOf(tester, '오전 9:05'), appPrimaryColor);
    expect(find.text('오늘'), findsNothing);
    expect(find.text('내일'), findsOneWidget);
    expect(find.text('11월 9일'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.2 차2 마감이 있으면 행 날짜와 같은 마감의 시각이다', (tester) async {
    final bed = await openApp(tester, {
      '기간': at('2026-11-10T09:00:00', due: '2026-11-10T11:30:00'),
    });
    expect(find.text('오전 11:30'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.9.3 반복 할 일의 줄에는 반복 그림이 있고, 남은 횟수가 1이면 없다 (캡처 62)', (
    tester,
  ) async {
    final bed = await openApp(tester, {
      '매일': {...day('2026-11-12'), 'repeat_rule': 'FREQ=DAILY;COUNT=5'},
      '끝없음': {...day('2026-11-12'), 'repeat_rule': 'FREQ=DAILY'},
      '마지막': {...day('2026-11-12'), 'repeat_rule': 'FREQ=DAILY;COUNT=1'},
      '한 번': day('2026-11-12'),
    });
    Finder mark(String id) => find.byKey(Key('row-repeat-$id'));
    expect(mark('t0'), findsOneWidget);
    expect(mark('t1'), findsOneWidget);
    expect(mark('t2'), findsNothing);
    expect(mark('t3'), findsNothing);
    await closeApp(tester, bed);
  });
}
