import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/scheduler.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  group('§5.11.5 §5.5 [확인] 항목을 미완료로 되돌리기: 부모를 먼저, 420ms 뒤 갱신', () {
    test('§5.11.5 갱신 지연은 420ms 다 (모듈 상수)', () {
      expect(checklistUncheckRefreshDelay, const Duration(milliseconds: 420));
    });

    test('§5.11.5 가짜 시계: 419ms 에는 갱신하지 않고 420ms 에 한다', () {
      final clock = FakeClock(DateTime.utc(2026, 12, 1, 9));
      final scheduler = FakeScheduler(clock);
      var refreshed = 0;
      scheduler.after(checklistUncheckRefreshDelay, () => refreshed++);
      scheduler.advance(const Duration(milliseconds: 419));
      expect(refreshed, 0);
      scheduler.advance(const Duration(milliseconds: 1));
      expect(refreshed, 1);
    });

    test('§5.5 부모가 완료이고 모든 항목이 완료였으면 부모를 먼저 미완료로 되돌린다', () {
      expect(
        reopenParentFirst(parentCompleted: true, allItemsCheckedBefore: true),
        isTrue,
      );
    });
    test('§5.5 부모가 미완료면 되돌릴 것이 없다', () {
      expect(
        reopenParentFirst(parentCompleted: false, allItemsCheckedBefore: true),
        isFalse,
      );
    });
    test('§5.5 항목이 하나라도 미완료였으면(부모는 이미 미완료) 되돌릴 것이 없다', () {
      expect(
        reopenParentFirst(parentCompleted: true, allItemsCheckedBefore: false),
        isFalse,
      );
    });
  });
}
