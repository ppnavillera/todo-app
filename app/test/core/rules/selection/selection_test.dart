import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/selection/selection.dart';
import 'package:todo_app/core/rules/undo/undo_queue.dart';

void main() {
  group('§5.11.6 선택 모드 상태', () {
    test('§5.11.6 6A A28 A92 길게 눌러 들어가면 1개, ⋮ 「선택」이면 0개', () {
      final off = const Selection.off();
      expect(off.active, isFalse);
      expect(off.enter('a').ids, {'a'});
      expect(off.enter().active, isTrue);
      expect(off.enter().count, 0);
    });

    test('§5.11.6 고르기를 뒤집고, 마지막 하나를 빼도 선택 모드는 남는다. 나가면 비운다', () {
      var s = const Selection.off().enter('a').toggle('b');
      expect(s.ids, {'a', 'b'});
      s = s.toggle('a').toggle('b');
      expect(s.active, isTrue);
      expect(s.count, 0);
      s = s.toggle('a').exit();
      expect(s.active, isFalse);
      expect(s.ids, isEmpty);
      expect(s.toggle('a').ids, isEmpty, reason: '꺼져 있으면 고르지 않는다');
    });

    test('§5.11.6 6A A30 「모두 선택」은 보이는 것을 모두 고르고, 다 골랐으면 「모두 선택 취소」', () {
      var s = const Selection.off().enter('a');
      expect(s.allSelected(['a', 'b']), isFalse);
      s = s.toggleAll(['a', 'b']);
      expect(s.ids, {'a', 'b'});
      expect(s.allSelected(['a', 'b']), isTrue);
      s = s.toggleAll(['a', 'b']);
      expect(s.count, 0);
      expect(s.active, isTrue);
      expect(s.allSelected(const []), isFalse);
    });

    test('§5.11.6 6A A30 묶음 머리의 원은 그 묶음만 고르고 뺀다', () {
      var s = const Selection.off().enter('a').toggleGroup(['x', 'y']);
      expect(s.ids, {'a', 'x', 'y'});
      s = s.toggleGroup(['x', 'y']);
      expect(s.ids, {'a'});
      s = s.toggle('x').toggleGroup(['x', 'y']);
      expect(s.ids, {'a', 'x', 'y'}, reason: '일부만 골랐으면 모두 고른다');
    });

    test('§5.11.3 6B A134 목록에서 빠진 것은 선택에서도 빠진다', () {
      final s = const Selection.off().enter('a').toggle('b').retain({'b', 'c'});
      expect(s.ids, {'b'});
      expect(const Selection.off().retain({'b'}).active, isFalse);
    });

    test('§5.11.8 `6-12c` 휴지통은 길게 눌러 들어가지 않는다', () {
      expect(longPressEntersSelection(SelectionContext.list), isTrue);
      expect(longPressEntersSelection(SelectionContext.completed), isTrue);
      expect(longPressEntersSelection(SelectionContext.trash), isFalse);
    });

    test('§4.10 6A A29 길게 누르고 움직이면 끌기, 그대로 떼면 선택', () {
      expect(judgeLongPress(0), LongPressRelease.select);
      expect(judgeLongPress(longPressDragSlop), LongPressRelease.select);
      expect(judgeLongPress(longPressDragSlop + 1), LongPressRelease.drag);
    });
  });

  group('§5.11.3 §5.11.8 선택 동작', () {
    test(
      '§5.11.3 화면마다의 아래 줄: 목록은 넷, 완료는 「날짜」 없음, 휴지통은 더보기만 (`6-05`·`6-10`·`6-12d`)',
      () {
        expect(selectionActions(SelectionContext.list), SelectionAction.values);
        expect(selectionActions(SelectionContext.completed), [
          SelectionAction.move,
          SelectionAction.delete,
          SelectionAction.more,
        ]);
        expect(selectionActions(SelectionContext.trash), [
          SelectionAction.more,
        ]);
      },
    );

    test('§5.11.3 F13 3 더보기 줄: 완료 목록과 휴지통', () {
      expect(selectionMoreItems(SelectionContext.completed), [
        SelectionMoreItem.reopen,
        SelectionMoreItem.completedAt,
        SelectionMoreItem.priority,
        SelectionMoreItem.tags,
      ]);
      expect(selectionMoreItems(SelectionContext.trash), [
        SelectionMoreItem.restore,
        SelectionMoreItem.purge,
      ]);
    });

    test('§5.11.6 일반 목록의 더보기: 모두 닫힌 것이면 「취소 완료」, 아니면 「완료」', () {
      List<SelectionMoreItem> items(List<int> s) =>
          selectionMoreItems(SelectionContext.list, selectedStatuses: s);
      expect(items([0, 0]), [SelectionMoreItem.complete]);
      expect(items([0, 2]), [SelectionMoreItem.complete]);
      expect(items([2, -1]), [SelectionMoreItem.reopen]);
      expect(items([]), [SelectionMoreItem.complete]);
    });

    test('§5.11.8 6B A65 0개면 줄이 흐리다', () {
      expect(selectionItemsEnabled(const Selection.off().enter()), isFalse);
      expect(selectionItemsEnabled(const Selection.off().enter('a')), isTrue);
    });

    test('§5.11.6 6A A32 고른 것의 상태를 각각 뒤집고, 직전 상태(원래 완료 시각)를 남긴다', () {
      final at = DateTime.utc(2026, 12, 20, 3);
      final plan = planStatusToggle([
        const StatusBefore(id: 'a', status: 0),
        const StatusBefore(id: 'b', status: 0),
        StatusBefore(id: 'c', status: 2, completedAt: at),
      ]);
      expect(plan.complete, ['a', 'b']);
      expect(plan.reopen, ['c']);
      expect(plan.before.last.completedAt, at);
    });
  });

  group('§5.11.6 「모두 선택」과 접은 것의 선택 (A30)', () {
    test('§5.11.6 A30 「모두 선택」은 보이지 않는 선택을 버리지 않는다', () {
      final s = const Selection.off().enter('hidden').toggleAll(['a']);
      expect(s.ids, {'hidden', 'a'});
    });

    test('§5.11.6 A30 「모두 선택 취소」는 보이지 않는 것까지 뺀다', () {
      final s = const Selection.off().enter('hidden').toggle('a').toggleAll([
        'a',
      ]);
      expect(s.ids, isEmpty);
    });
  });

  test('§5.11.8 `6-12d` 0개일 때 진하게 보이는 더보기 줄은 휴지통뿐이고, 누를 수는 없다', () {
    final none = const Selection.off().enter();
    expect(selectionItemsEnabled(none), isFalse);
    expect(
      [
        for (final c in SelectionContext.values)
          selectionMoreLooksEnabled(c, none),
      ],
      [false, false, true],
    );
  });
}
