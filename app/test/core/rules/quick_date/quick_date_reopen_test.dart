import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/quick_date/quick_date_popup.dart';
import 'package:todo_app/core/rules/quick_date/quick_date_reopen.dart';

void main() {
  final picked = DateSpec(start: DateTime(2026, 11, 20), isAllDay: true);
  final QuickDateSelection selection = (
    date: picked,
    mode: QuickDateMode.advanced,
  );

  final targets = <String, QuickDateTarget>{
    '할 일': QuickDateTarget.task('t1'),
    '체크리스트 항목': QuickDateTarget.checklistItem(taskId: 't1', itemId: 'i1'),
    '대상 할 일 묶음': QuickDateTarget.tasks(['t1', 't2']),
    '일괄 작업': QuickDateTarget.tasks(['t1'], isBatch: true),
  };

  group('§5.6 대화상자를 다시 열 때', () {
    for (final MapEntry(key: name, value: target) in targets.entries) {
      test('§5.6 $name: 대상은 되살리고 고른 날짜·모드는 되살리지 않는다', () {
        final reopened = QuickDateDialogState(
          target: target,
          selection: selection,
        ).reopened();
        expect(reopened.target, target);
        expect(reopened.selection, isNull);
      });
    }

    test('§5.6 대상의 값: 할 일·항목·묶음·일괄 여부', () {
      void check(String name, List<String> ids, String? itemId, bool batch) {
        final target = targets[name]!;
        expect(target.taskIds, ids, reason: name);
        expect(target.itemId, itemId, reason: name);
        expect(target.isBatch, batch, reason: name);
      }

      check('할 일', ['t1'], null, false);
      check('체크리스트 항목', ['t1'], 'i1', false);
      check('일괄 작업', ['t1'], null, true);
      expect(targets['대상 할 일 묶음']!.taskIds, ['t1', 't2']);
    });

    test('§5.6 [미확인] 선택 상태를 되살릴지는 정책 상수가 정한다', () {
      final state = QuickDateDialogState(
        target: targets['할 일']!,
        selection: selection,
      );
      expect(
        state.reopened().selection,
        quickDateRestoreSelection ? selection : null,
      );
      expect(state.reopened(restoreSelection: true).selection, selection);
      expect(state.reopened(restoreSelection: false).selection, isNull);
    });
  });
}
