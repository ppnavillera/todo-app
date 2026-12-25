import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/core/rules/list_rules/menu_model.dart';
import 'package:todo_app/core/rules/trash/restore_plan.dart';
import 'package:todo_app/core/rules/trash/trash_list.dart';
import 'package:todo_app/features/trash/trash_row.dart';
import 'package:todo_app/features/trash/trash_screen.dart';

const _lists = [
  MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true),
  MenuListRow(id: 'family', name: '가족'),
  MenuListRow(id: 'work', name: '회사'),
  MenuListRow(id: 'closed', name: '보관', isClosed: true),
];

MenuTaskRow _t(
  String id, {
  String list = 'inbox',
  bool note = false,
  int minute = 0,
}) => MenuTaskRow(
  id: id,
  title: id,
  listId: list,
  isNote: note,
  modifiedAt: DateTime.utc(2026, 12, 1, 0, minute).toIso8601String(),
  deletedAt: DateTime.utc(2026, 12, 1),
);

/// 화면과, 화면이 부른 동작의 기록. 복원·삭제하면 데이터에서 빠진다.
class _Fake {
  _Fake(List<MenuTaskRow> tasks) : tasks = ValueNotifier(tasks);

  final ValueNotifier<List<MenuTaskRow>> tasks;
  final restored = <RestorePlan>[];
  final purged = <Set<String>>[];
  final opened = <String>[];

  void remove(Set<String> ids) =>
      tasks.value = [...tasks.value.where((t) => !ids.contains(t.id))];
}

Future<_Fake> _pump(
  WidgetTester tester,
  List<MenuTaskRow> tasks, {
  Set<String> hidden = const {},
}) async {
  tester.view.physicalSize = const Size(393, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _Fake(tasks);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: ValueListenableBuilder(
        valueListenable: fake.tasks,
        builder: (context, rows, _) => TrashScreen(
          tasks: rows,
          lists: _lists,
          hiddenIds: hidden,
          onRestore: (plan) {
            fake.restored.add(plan);
            fake.remove(plan.restoreIds);
          },
          onPurge: (ids) {
            fake.purged.add(ids);
            fake.remove(ids);
          },
          onOpenList: fake.opened.add,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

Future<void> _menu(WidgetTester tester, String item) async {
  await tester.tap(find.bySemanticsLabel('목록 옵션'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

Future<void> _more(WidgetTester tester, String item) async {
  await tester.tap(find.bySemanticsLabel('선택 더보기'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item), warnIfMissed: false);
  await tester.pumpAndSettle();
}

Future<void> _swipe(WidgetTester tester, String title, double dx) async {
  await tester.timedDrag(
    find.text(title),
    Offset(dx, 0),
    const Duration(milliseconds: 600),
  );
  await tester.pumpAndSettle();
}

/// 안내를 지우는 타이머를 마저 흘린다.
Future<void> _expire(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
}

void main() {
  testWidgets('§5.11.8 6B A52 늦게 고친 것이 위, 처음 50개만 만들고 내리면 나머지, 정렬 메뉴 없음', (
    tester,
  ) async {
    await _pump(tester, [
      for (var i = 0; i < 60; i++)
        _t('t${i.toString().padLeft(2, '0')}', minute: i),
    ]);
    expect(
      tester.getTopLeft(find.text('t59')).dy,
      lessThan(tester.getTopLeft(find.text('t58')).dy),
    );
    await tester.scrollUntilVisible(find.text('t00'), 400);
    expect(find.text('t00'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('목록 옵션'));
    await tester.pumpAndSettle();
    expect(find.text('선택'), findsOneWidget);
    expect(find.text('휴지통 비우기'), findsOneWidget);
    expect(find.text('그룹 및 정렬'), findsNothing);
  });

  testWidgets('§5.11.7 6B A53 되돌리기 대기 중인 것은 보이지 않는다', (tester) async {
    await _pump(tester, [_t('a'), _t('b')], hidden: {'b'});
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsNothing);
  });

  testWidgets('§5.11.8 `6-18` 빈 휴지통의 글, ⋮ 의 줄은 흐림', (tester) async {
    await _pump(tester, const []);
    expect(find.text('휴지통이 정돈되어 있어요'), findsOneWidget);
    expect(find.text('아직 삭제된 작업이 없습니다'), findsOneWidget);
    await _menu(tester, '휴지통 비우기');
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('§5.1 6B A54 체크 상자를 누르면 안내만, 노트는 노트의 글', (tester) async {
    final fake = await _pump(tester, [_t('a'), _t('n', note: true)]);
    await tester.tap(find.bySemanticsLabel('a 완료'));
    await tester.pump();
    expect(find.text('휴지통의 작업은 편집할 수 없습니다.'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.sticky_note_2_outlined));
    await tester.pump();
    expect(find.text('휴지통의 노트는 편집할 수 없습니다.'), findsOneWidget);
    expect(fake.restored, isEmpty);
    expect(fake.purged, isEmpty);
    await _expire(tester);
    expect(find.text('휴지통의 노트는 편집할 수 없습니다.'), findsNothing);
  });

  testWidgets('§5.11.8 6B A55 줄을 누르거나 길게 눌러도 아무 일 없다', (tester) async {
    final fake = await _pump(tester, [_t('a')]);
    await tester.tap(find.text('a'));
    await tester.longPress(find.text('a'));
    await tester.pumpAndSettle();
    expect(find.text('휴지통'), findsOneWidget);
    expect(find.textContaining('선택됨'), findsNothing);
    expect(fake.restored, isEmpty);
  });

  testWidgets('§5.11.8 6B A58 오른쪽 밀기 = 복원, 흰 카드 안내를 누르면 그 목록', (tester) async {
    final fake = await _pump(tester, [_t('a', list: 'family')]);
    await _swipe(tester, 'a', 250);
    expect(fake.restored.single.restoreIds, {'a'});
    expect(find.text('가족으로 복원되었습니다.'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    await tester.tap(find.text('가족으로 복원되었습니다.'));
    expect(fake.opened, ['family']);
    // 비어도 안내는 남는다 (`6-18`).
    expect(find.text('휴지통이 정돈되어 있어요'), findsOneWidget);
    await _expire(tester);
    expect(find.text('가족으로 복원되었습니다.'), findsNothing);
  });

  testWidgets('§5.11.8 6B A58 받침 없는 이름도 「{목록}으로」, 받은편지함은 「기본함」', (
    tester,
  ) async {
    await _pump(tester, [_t('a', list: 'work'), _t('b')]);
    await _swipe(tester, 'a', 250);
    expect(find.text('회사으로 복원되었습니다.'), findsOneWidget);
    await _swipe(tester, 'b', 250);
    expect(find.text('기본함으로 복원되었습니다.'), findsOneWidget);
    await _expire(tester);
  });

  testWidgets('§5.11.8 6B A135 짧게 밀어 놓아도 복원, 최소 거리 아래는 아무 일 없음', (
    tester,
  ) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    await _swipe(tester, 'a', 45);
    await _swipe(tester, 'a', -45);
    expect(fake.restored, isEmpty);
    expect(find.byType(AlertDialog), findsNothing);
    await _swipe(tester, 'a', 90);
    expect(fake.restored.single.restoreIds, {'a'});
    await _swipe(tester, 'b', -90);
    expect(find.text('영구 삭제'), findsOneWidget);
    await _expire(tester);
  });

  testWidgets('§5.11.8 6B A62 왼쪽 밀기 → 확인 창과 빨간 알약, 취소면 그대로, 「삭제」면 그 ID', (
    tester,
  ) async {
    final fake = await _pump(tester, [_t('a')]);
    await _swipe(tester, 'a', -150);
    expect(find.text('해당 할 일은 영원히 삭제됩니다. 정말 이 할 일을 삭제하시겠습니까?'), findsOneWidget);
    expect(find.bySemanticsLabel('a 영구 삭제'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '취소'));
    await tester.pumpAndSettle();
    expect(fake.purged, isEmpty);
    expect(find.text('a'), findsOneWidget);
    await _swipe(tester, 'a', -150);
    await tester.tap(find.widgetWithText(TextButton, '삭제'));
    await tester.pumpAndSettle();
    expect(fake.purged.single, {'a'});
  });

  testWidgets('§5.11.8 6B 마우스 올림의 `{제목} 복원`·`{제목} 영구 삭제`', (tester) async {
    final fake = await _pump(tester, [_t('a')]);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('a')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('a 영구 삭제'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('a 복원'));
    await tester.pumpAndSettle();
    expect(fake.restored.single.restoreIds, {'a'});
    await _expire(tester);
  });

  testWidgets('§5.11.8 6B A59 ⋮ 「선택」으로 두 목록을 골라 복원 → 「원래 목록」, 선택 끝', (
    tester,
  ) async {
    final fake = await _pump(tester, [
      _t('a', list: 'family'),
      _t('b', list: 'work'),
    ]);
    await _menu(tester, '선택');
    expect(find.text('0 선택됨'), findsOneWidget);
    expect(find.bySemanticsLabel('선택 모드'), findsOneWidget);
    expect(find.bySemanticsLabel('선택 삭제'), findsNothing);
    await tester.tap(find.bySemanticsLabel('a 선택'));
    await tester.tap(find.text('b'));
    await tester.pump();
    expect(find.text('2 선택됨'), findsOneWidget);
    expect(find.text('모두 선택 취소'), findsOneWidget);
    await _more(tester, '복원');
    expect(fake.restored.single.restoreIds, {'a', 'b'});
    expect(find.text('원래 목록으로 복원되었습니다.'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(find.textContaining('선택됨'), findsNothing);
    await _expire(tester);
  });

  testWidgets('§5.11.8 6B A65 0개면 더보기 줄은 눌러도 아무 일 없다, ← 로 끝', (tester) async {
    final fake = await _pump(tester, [_t('a')]);
    await _menu(tester, '선택');
    await _more(tester, '영원히 삭제');
    expect(find.byType(AlertDialog), findsNothing);
    expect(fake.purged, isEmpty);
    await tester.tapAt(const Offset(5, 300));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('선택 끝내기'));
    await tester.pumpAndSettle();
    expect(find.text('휴지통'), findsOneWidget);
  });

  testWidgets('§5.11.8 6B A63 「모두 선택」 뒤 「영원히 삭제」는 개수 글', (tester) async {
    final fake = await _pump(tester, [_t('a'), _t('b'), _t('c')]);
    await _menu(tester, '선택');
    await tester.tap(find.text('모두 선택'));
    await tester.pump();
    await _more(tester, '영원히 삭제');
    expect(find.text('3개의 작업을 삭제하시겠습니까?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '삭제'));
    await tester.pumpAndSettle();
    expect(fake.purged.single, {'a', 'b', 'c'});
  });

  testWidgets('§5.11.8 6B A64 비우기는 안 읽은 51번째 이후까지, 대기 중은 빼고', (tester) async {
    final fake = await _pump(
      tester,
      [for (var i = 0; i < 61; i++) _t('t$i', minute: i % 60)],
      hidden: {'t0'},
    );
    await _menu(tester, '휴지통 비우기');
    await tester.tap(find.widgetWithText(TextButton, '확인'));
    await tester.pumpAndSettle();
    expect(fake.purged.single.length, 60);
    expect(fake.purged.single, isNot(contains('t0')));
  });

  testWidgets('§5.11.12 6B A133 보관 목록의 것은 복원하지 않고 휴지통에 둔 채 까닭을 알린다', (
    tester,
  ) async {
    final fake = await _pump(tester, [
      _t('a', list: 'closed'),
      _t('n', list: 'closed', note: true),
    ]);
    await _swipe(tester, 'a', 250);
    expect(find.text('보관된 목록의 작업은 편집할 수 없습니다. 휴지통에 그대로 있습니다.'), findsOneWidget);
    await _swipe(tester, 'n', 250);
    expect(find.text('보관된 목록의 메모는 편집할 수 없습니다. 휴지통에 그대로 있습니다.'), findsOneWidget);
    expect(fake.restored, isEmpty);
    expect(find.text('a'), findsOneWidget);
    await _expire(tester);
  });

  testWidgets('§5.11.6 6A D15 가장자리에서 시작한 끌기는 휴지통 밀기가 아니다', (tester) async {
    final fake = await _pump(tester, [_t('a')]);
    final y = tester.getCenter(find.text('a')).dy;
    await tester.timedDragFrom(
      Offset(23, y),
      const Offset(200, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(fake.restored, isEmpty);

    await tester.timedDragFrom(
      Offset(26, y),
      const Offset(200, 0),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(fake.restored, hasLength(1));
    await tester.pump(const Duration(seconds: 4));
  });

  group('§5.11.8 되돌릴 수 없는 삭제는 확인한 순간의 휴지통만 (6B D2·결B6)', () {
    testWidgets('§5.11.8 D2 영구 삭제 확인 창이 떠 있는 동안 빠진 것은 보내지 않는다', (tester) async {
      final fake = await _pump(tester, [_t('a'), _t('b'), _t('c')]);
      await _menu(tester, '선택');
      await tester.tap(find.text('모두 선택'));
      await tester.pump();
      await _more(tester, '영원히 삭제');
      fake.remove({'a'});
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '삭제'));
      await tester.pumpAndSettle();
      expect(fake.purged.single, {'b', 'c'});
    });

    testWidgets('§5.11.8 결B6 비우기는 「확인」을 누른 순간의 휴지통이다', (tester) async {
      final fake = await _pump(tester, [_t('a'), _t('b')]);
      await _menu(tester, '휴지통 비우기');
      fake.tasks.value = [_t('b'), _t('new')];
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '확인'));
      await tester.pumpAndSettle();
      expect(fake.purged.single, {'b', 'new'});
    });

    testWidgets('§5.11.8 6B A52 「모두 선택」은 읽어 온 줄만 고른다', (tester) async {
      final fake = await _pump(tester, [
        for (var i = 0; i < 60; i++) _t('t$i', minute: i),
      ]);
      await _menu(tester, '선택');
      await tester.tap(find.text('모두 선택'));
      await tester.pump();
      expect(find.text('$trashPageSize 선택됨'), findsOneWidget);
      await _more(tester, '영원히 삭제');
      await tester.tap(find.widgetWithText(TextButton, '삭제'));
      await tester.pumpAndSettle();
      expect(fake.purged.single, hasLength(trashPageSize));
      expect(fake.purged.single, isNot(contains('t0')));
    });

    testWidgets('§5.11.8 6B A134 휴지통에서 빠진 것은 선택과 개수에서도 빠진다', (tester) async {
      final fake = await _pump(tester, [_t('a'), _t('b')]);
      await _menu(tester, '선택');
      await tester.tap(find.text('모두 선택'));
      await tester.pump();
      expect(find.text('2 선택됨'), findsOneWidget);
      fake.remove({'a'});
      await tester.pumpAndSettle();
      expect(find.text('1 선택됨'), findsOneWidget);
    });

    testWidgets('§5.11.8 6B A62 「삭제」 단추를 잇달아 눌러도 확인은 한 번만 묻는다', (tester) async {
      var asked = 0;
      final answer = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TrashRow(
              title: 'a',
              isNote: false,
              selecting: false,
              selected: false,
              onToggleSelect: () {},
              onCheck: () {},
              onRestore: () {},
              onPurge: () {
                asked++;
                return answer.future;
              },
            ),
          ),
        ),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(find.text('a')));
      await tester.pumpAndSettle();
      // 다시 그리기 전에 두 번 누른다.
      final button = tester.getCenter(find.bySemanticsLabel('a 영구 삭제'));
      await tester.tapAt(button);
      await tester.tapAt(button);
      expect(asked, 1);
      answer.complete();
      await tester.pumpAndSettle();
    });
  });

  testWidgets('§5.1 6B A54 노트 아이콘에 접근성 이름이 있고 누르면 노트 안내', (tester) async {
    await _pump(tester, [_t('n', note: true)]);
    final node = tester.getSemantics(find.bySemanticsLabel('n 노트'));
    expect(node.flagsCollection.isButton, isTrue);
    await tester.tap(find.bySemanticsLabel('n 노트'));
    await tester.pump();
    expect(find.text('휴지통의 노트는 편집할 수 없습니다.'), findsOneWidget);
    await _expire(tester);
  });

  testWidgets('§5.11.8 `6-12d` 0개를 골라도 「복원」·「영원히 삭제」는 진한 글자이고 눌러도 아무 일 없다', (
    tester,
  ) async {
    final fake = await _pump(tester, [_t('a')]);
    Color? colorOf(String text) =>
        tester.renderObject<RenderParagraph>(find.text(text)).text.style?.color;
    await _menu(tester, '선택');
    await tester.tap(find.bySemanticsLabel('선택 더보기'));
    await tester.pumpAndSettle();
    for (final text in ['복원', '영원히 삭제']) {
      expect(colorOf(text), popupTextColor, reason: text);
      await tester.tap(find.text(text), warnIfMissed: false);
      await tester.pumpAndSettle();
    }
    for (final icon in tester.widgetList<Icon>(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is PopupMenuItem),
        matching: find.byType(Icon),
      ),
    )) {
      expect(icon.color, popupTextColor);
    }
    expect(find.byType(AlertDialog), findsNothing);
    expect(fake.restored, isEmpty);
    expect(fake.purged, isEmpty);
    expect(find.text('0 선택됨'), findsOneWidget);
    expect(find.text('a'), findsOneWidget);
  });

  testWidgets('§5.11.8 `6-12c`·`6-12d` 휴지통 선택의 ⋮ 는 회색', (tester) async {
    await _pump(tester, [_t('a')]);
    await _menu(tester, '선택');
    final button = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.more_vert),
    );
    expect(button.color, const Color(0xFF838383));
  });
}
