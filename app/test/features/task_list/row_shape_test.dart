import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/task_list/completed_card.dart';
import 'package:todo_app/features/task_list/task_row.dart';
import 'package:todo_app/features/task_list/task_selection_screen.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 6A 계약 A93~A95: 원본과 같은 줄 모양 (`6-03`·`62`·`04`·`05`·`08`·`13`·`15`). 시계는 2026-11-10(화), 기기 시간대는 서울.
void main() {
  const pale = Color(0xFF9A9CA6);

  Future<AppTestBed> openApp(
    WidgetTester tester,
    Map<String, Map<String, Object?>> tasks,
  ) => openMenuApp(
    tester,
    size: const Size(500, 900),
    seed: (bed) {
      bed.readTimeZoneName = () async => 'Asia/Seoul';
      bed.harness.remote.installSetTaskStatus();
      var order = 0;
      for (final entry in tasks.entries) {
        bed.harness.remote.addTask({
          ...taskIn(
            't-${entry.key}',
            SyncHarness.inboxId,
            title: entry.key,
            sortOrder: (order++).toDouble(),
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
  Map<String, Object?> completed(String date) => {
    ...day(date),
    'status': 'completed',
    'completed_at': '2026-11-10T08:00:00+00:00',
  };

  TextStyle styleOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!;

  Finder ring(String id) => find.byKey(Key('row-progress-$id'));

  double ringValue(WidgetTester tester, String id) => tester
      .widget<CircularProgressIndicator>(
        find.descendant(
          of: ring(id),
          matching: find.byType(CircularProgressIndicator),
        ),
      )
      .value!;

  testWidgets('§5.11.6 A93 완료 칸의 줄: 취소선이 없고 글자·날짜가 옅다 (반복 사본의 날짜 포함)', (
    tester,
  ) async {
    final bed = await openApp(tester, {
      '끝낸 일': completed('2026-11-08'),
      '반복 사본': {...completed('2026-11-09'), 'repeat_origin_id': 't-원본'},
    });
    expect(find.byType(CompletedCard), findsOneWidget);
    for (final title in ['끝낸 일', '반복 사본']) {
      expect(styleOf(tester, title).decoration, isNot(TextDecoration.lineThrough));
      expect(styleOf(tester, title).color, pale);
    }
    for (final date in ['11월 8일', '11월 9일']) {
      expect(styleOf(tester, date).color, pale, reason: '지난 날짜라도 빨갛지 않다');
    }
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A93 방금 완료해 잠깐 남은 줄도 취소선 없이 옅다', (tester) async {
    final bed = await openApp(tester, {'지난 일': day('2026-11-08')});
    await tester.tap(find.bySemanticsLabel('지난 일 완료'));
    await tester.pump();
    await tester.runAsync(() => pumpEventQueue());
    await tester.pump();
    expect(find.byType(TaskRowTile), findsOneWidget, reason: '150ms 동안 남는다');
    final title = find.descendant(
      of: find.byType(TaskRowTile),
      matching: find.text('지난 일'),
    );
    expect(tester.widget<Text>(title).style!.decoration, isNot(TextDecoration.lineThrough));
    expect(tester.widget<Text>(title).style!.color, pale);
    final date = find.descendant(
      of: find.byType(TaskRowTile),
      matching: find.text('11월 8일'),
    );
    expect(tester.widget<Text>(date).style!.color, pale);
    await tester.pump(const Duration(seconds: 4));
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.2 A94 하위 할 일이 있는 줄은 그림만 있고 개수 숫자가 없다, 접기 단추는 남는다', (
    tester,
  ) async {
    final bed = await openApp(tester, {
      '부모': {},
      '하위1': {'parent_id': 't-부모'},
      '하위2': {'parent_id': 't-부모'},
    });
    expect(find.byIcon(Icons.subdirectory_arrow_right), findsOneWidget);
    expect(find.text('2'), findsNothing);
    expect(find.bySemanticsLabel('부모 접기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.2 A95 체크리스트 할 일의 줄은 줄 그어진 상자, 진행률이 0 보다 크면 원', (
    tester,
  ) async {
    final bed = await openApp(tester, {
      '반쯤': {'kind': 'checklist', 'progress': 50},
      '시작 전': {'kind': 'checklist', 'progress': 0},
      '보통': {},
    });
    Finder boxOf(String title) =>
        find.byWidgetPredicate((w) => w is TaskCheckBox && w.title == title);
    expect(tester.widget<TaskCheckBox>(boxOf('반쯤')).lined, isTrue);
    expect(tester.widget<TaskCheckBox>(boxOf('시작 전')).lined, isTrue);
    expect(tester.widget<TaskCheckBox>(boxOf('보통')).lined, isFalse);
    expect(ringValue(tester, 't-반쯤'), 0.5);
    expect(ring('t-시작 전'), findsNothing);
    expect(ring('t-보통'), findsNothing);

    // 접근성 이름과 상자 누름은 그대로다.
    await tester.tap(find.bySemanticsLabel('시작 전 완료'));
    await tester.pump();
    await settle(tester, rounds: 12);
    expect(bed.harness.remote.serverTaskById('t-시작 전')!['status'], 'completed');
    await tester.pump(const Duration(seconds: 4));
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 A93·A95 선택 화면의 줄도 진행률 원이 있고 완료한 줄의 날짜가 옅다', (
    tester,
  ) async {
    final bed = await openApp(tester, {
      '반쯤': {'kind': 'checklist', 'progress': 50},
      '끝낸 일': completed('2026-11-08'),
    });
    await tester.longPress(find.text('반쯤'));
    await settle(tester);
    expect(find.byType(TaskSelectionScreen), findsOneWidget);
    expect(ringValue(tester, 't-반쯤'), 0.5);
    expect(styleOf(tester, '끝낸 일').decoration, isNot(TextDecoration.lineThrough));
    expect(styleOf(tester, '11월 8일').color, pale);
    await closeApp(tester, bed);
  });
}
