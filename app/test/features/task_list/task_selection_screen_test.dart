import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/features/task_list/task_selection_screen.dart';

ViewRow _r(String id, {int status = 0, String? date, int children = 0}) =>
    ViewRow(
      key: id,
      task: MenuTaskRow(id: id, title: id, listId: 'inbox', status: status),
      dateLabel: date,
      childCount: children,
    );

class _Fake {
  final log = <String>[];
  int exits = 0;
  bool dateApplied = true;
  bool moveApplied = false;

  String ids(List<MenuTaskRow> rows) => [for (final r in rows) r.id].join(',');
}

Future<_Fake> _pump(
  WidgetTester tester, {
  List<ViewRow>? rows,
  List<ViewRow>? completed,
  String? initialId = 'a',
  Set<String> hidden = const {},
}) async {
  tester.view.physicalSize = const Size(393, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _Fake();
  final main = rows ?? [_r('a'), _r('b'), _r('c', date: '내일', children: 2)];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: TaskSelectionScreen(
        sections: [ViewSection(header: null, rows: main, count: main.length)],
        completed: completed ?? [_r('done', status: 2)],
        today: DateTime.utc(2026, 12, 25),
        initialId: initialId,
        hiddenIds: hidden,
        onExit: () => fake.exits++,
        onDate: (r) async {
          fake.log.add('date:${fake.ids(r)}');
          return fake.dateApplied;
        },
        onMove: (r) async {
          fake.log.add('move:${fake.ids(r)}');
          return fake.moveApplied;
        },
        onDelete: (r) => fake.log.add('delete:${fake.ids(r)}'),
        onToggleStatus: (r) => fake.log.add('toggle:${fake.ids(r)}'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

Finder _named(String label) => find.bySemanticsLabel(label);

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(_named(label));
  await tester.pumpAndSettle();
}

Future<void> _more(WidgetTester tester, String item) async {
  await _tap(tester, '선택 더보기');
  await tester.tap(find.text(item).last, warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('§5.11.6 ITEM-193 길게 눌러 들어오면 「1 선택됨」, ← 와 뒤로가기로 끝난다 (`6-05`)', (
    tester,
  ) async {
    final fake = await _pump(tester);
    expect(find.text('1 선택됨'), findsOneWidget);
    expect(_named('선택 모드'), findsOneWidget);
    for (final name in ['선택 날짜', '선택 이동', '선택 삭제', '선택 더보기']) {
      expect(_named(name), findsOneWidget);
    }
    expect(
      tester
          .getSemantics(_named('a 선택'))
          .flagsCollection
          .isSelected
          .toBoolOrNull(),
      isTrue,
    );
    await _tap(tester, '선택 끝내기');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(fake.exits, 2);
  });

  testWidgets('§4.10 A92 ⋮ 「선택」으로 들어오면 「0 선택됨」이고 동작은 눌리지 않는다', (tester) async {
    final fake = await _pump(tester, initialId: null);
    expect(find.text('0 선택됨'), findsOneWidget);
    await tester.tap(_named('선택 삭제'), warnIfMissed: false);
    await tester.tap(_named('선택 날짜'), warnIfMissed: false);
    await _more(tester, '완료');
    expect(fake.log, isEmpty);
    expect(fake.exits, 0);
  });

  testWidgets('§5.11.6 A30 「모두 선택」은 보이는 줄을 모두 고르고 「모두 선택 취소」가 된다', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.text('모두 선택'));
    await tester.pumpAndSettle();
    expect(find.text('4 선택됨'), findsOneWidget);
    await tester.tap(find.text('모두 선택 취소'));
    await tester.pumpAndSettle();
    expect(find.text('0 선택됨'), findsOneWidget);
  });

  testWidgets('§5.11.6 A30 「완료」 머리의 원은 그 묶음만, 접으면 「모두 선택」에서 빠진다 (`6-05`)', (
    tester,
  ) async {
    await _pump(tester, initialId: null);
    await _tap(tester, '완료 모두 선택');
    expect(find.text('1 선택됨'), findsOneWidget);
    await _tap(tester, '완료 모두 선택');
    expect(find.text('0 선택됨'), findsOneWidget);

    await _tap(tester, '완료 접기');
    expect(find.text('done'), findsNothing);
    await tester.tap(find.text('모두 선택'));
    await tester.pumpAndSettle();
    expect(find.text('3 선택됨'), findsOneWidget);
  });

  testWidgets('§5.11.6 A31 더보기 「완료」는 고른 것을 화면 순서로 넘기고 선택 모드를 끝낸다', (
    tester,
  ) async {
    final fake = await _pump(tester, initialId: 'b');
    await tester.tap(find.text('done'));
    await tester.tap(find.text('a'));
    await tester.pumpAndSettle();
    await _more(tester, '완료');
    expect(fake.log, ['toggle:a,b,done']);
    expect(fake.exits, 1);
  });

  testWidgets('§5.11.6 완료한 것만 고르면 더보기는 「취소 완료」', (tester) async {
    final fake = await _pump(tester, initialId: 'done');
    await _tap(tester, '선택 더보기');
    expect(find.text('취소 완료'), findsOneWidget);
    await tester.tap(find.text('취소 완료'));
    await tester.pumpAndSettle();
    expect(fake.log, ['toggle:done']);
  });

  testWidgets('§5.6 결A7 「선택 날짜」는 실행하면 끝나고, 「선택 이동」을 닫으면 고른 것이 남는다', (
    tester,
  ) async {
    final fake = await _pump(tester);
    await _tap(tester, '선택 이동');
    expect(fake.log, ['move:a']);
    expect(fake.exits, 0);
    expect(find.text('1 선택됨'), findsOneWidget);
    await _tap(tester, '선택 날짜');
    expect(fake.log.last, 'date:a');
    expect(fake.exits, 1);
  });

  for (final (count, asks) in [(49, false), (50, true)]) {
    testWidgets('§5.11.7 ITEM-194 $count개 삭제는 확인 창이 ${asks ? '뜬다' : '없다'}', (
      tester,
    ) async {
      final fake = await _pump(
        tester,
        rows: [for (var i = 0; i < count; i++) _r('t$i')],
        completed: const [],
        initialId: null,
      );
      await tester.tap(find.text('모두 선택'));
      await tester.pumpAndSettle();
      await _tap(tester, '선택 삭제');
      if (!asks) {
        expect(find.byType(AlertDialog), findsNothing);
        expect(fake.log.single.split(','), hasLength(49));
        return;
      }
      expect(find.text('50개의 작업을 삭제하시겠습니까?'), findsOneWidget);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(fake.log, isEmpty);
      expect(find.text('50 선택됨'), findsOneWidget);
      await _tap(tester, '선택 삭제');
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(fake.log.single.split(','), hasLength(50));
      expect(fake.exits, 1);
    });
  }

  testWidgets('§5.11.7 00 §8.5 대기 중인 ID 는 줄도 선택도 없다', (tester) async {
    await _pump(tester, hidden: {'a'});
    expect(find.text('a'), findsNothing);
    expect(find.text('0 선택됨'), findsOneWidget);
  });

  testWidgets('§5.11.6 A93·A94 완료한 줄은 취소선 없이 옅고, 하위는 개수 없이 그림만 (`6-05`)', (
    tester,
  ) async {
    await _pump(tester);
    final done = tester.widget<Text>(find.text('done'));
    expect(done.style!.decoration, isNull);
    expect(done.style!.color, const Color(0xFF9A9CA6));
    expect(find.byIcon(Icons.subdirectory_arrow_right), findsOneWidget);
    expect(find.text('2'), findsNothing);
  });

  testWidgets('§5.11.7 6A D9 50개 확인 창이 떠 있는 동안 빠진 것은 지우지 않는다', (tester) async {
    final rows = ValueNotifier([for (var i = 0; i < 50; i++) _r('t$i')]);
    final log = <List<String>>[];
    tester.view.physicalSize = const Size(393, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: ValueListenableBuilder(
          valueListenable: rows,
          builder: (context, main, _) => TaskSelectionScreen(
            sections: [
              ViewSection(header: null, rows: main, count: main.length),
            ],
            today: DateTime.utc(2026, 12, 25),
            onExit: () {},
            onDate: (_) async => false,
            onMove: (_) async => false,
            onDelete: (r) => log.add([for (final t in r) t.id]),
            onToggleStatus: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('모두 선택'));
    await tester.pumpAndSettle();
    await _tap(tester, '선택 삭제');
    rows.value = [for (var i = 1; i < 50; i++) _r('t$i')];
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(log.single, hasLength(49));
    expect(log.single, isNot(contains('t0')));
  });

  testWidgets('§5.11.6 A30 접은 구간은 「모두 선택」에 들어가지 않는다', (tester) async {
    final log = <String>[];
    tester.view.physicalSize = const Size(393, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: TaskSelectionScreen(
          sections: [
            const ViewSection(
              header: SectionHeader.overdue(),
              rows: [],
              count: 0,
            ),
            ViewSection(
              header: const SectionHeader.noDate(),
              rows: [_r('a')],
              count: 1,
            ),
            ViewSection(
              header: SectionHeader.day(DateTime.utc(2026, 12, 26)),
              rows: [_r('b')],
              count: 1,
            ),
          ],
          today: DateTime.utc(2026, 12, 25),
          onExit: () {},
          onDate: (_) async => false,
          onMove: (_) async => false,
          onDelete: (r) => log.addAll([for (final t in r) t.id]),
          onToggleStatus: (_) {},
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel(RegExp(r' 접기$')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('모두 선택'));
    await tester.pumpAndSettle();
    await _tap(tester, '선택 삭제');
    expect(log, ['b']);
  });
}
