import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

void main() {
  group('§5.1 §5.11.4 편집·체크 가능 조건 [확인]', () {
    test('§5.1 편집: 검사 순서는 휴지통 → 닫힌 목록 (둘 다면 휴지통 안내)', () {
      expect(editBlock(inTrash: true, listClosed: true), EditBlock.trash);
      expect(editBlock(inTrash: false, listClosed: true), EditBlock.closedList);
      expect(editBlock(inTrash: false, listClosed: false), EditBlock.none);
    });

    test('§5.1 안내 문구 구분: 휴지통/닫힌 목록(보관) × 노트/할 일', () {
      expect(editNotice(EditBlock.trash, isNote: false), BlockNotice.trashTask);
      expect(editNotice(EditBlock.trash, isNote: true), BlockNotice.trashNote);
      expect(editNotice(EditBlock.closedList, isNote: false), BlockNotice.archivedTask);
      expect(editNotice(EditBlock.closedList, isNote: true), BlockNotice.archivedNote);
      expect(editNotice(EditBlock.none, isNote: true), isNull);
    });

    test('§5.11.4 체크: 닫힌 목록 → 체크리스트 항목 포기 → 휴지통 화면 순으로 검사', () {
      CheckBlock c({bool closed = false, bool item = false, bool abandon = false, bool trash = false}) =>
          checkBlock(listClosed: closed, isChecklistItemRow: item, toAbandon: abandon, onTrashScreen: trash);
      expect(c(closed: true, item: true, abandon: true, trash: true), CheckBlock.closedList);
      expect(c(item: true, abandon: true, trash: true), CheckBlock.unsupportedStatusChange);
      expect(c(trash: true), CheckBlock.trashScreen);
      expect(c(), CheckBlock.none);
    });

    test('§5.11.4 포기는 일반 할 일 행에서만 된다 (체크리스트 항목 행의 완료는 가능)', () {
      expect(checkBlock(listClosed: false, isChecklistItemRow: false, toAbandon: true, onTrashScreen: false), CheckBlock.none);
      expect(checkBlock(listClosed: false, isChecklistItemRow: true, toAbandon: false, onTrashScreen: false), CheckBlock.none);
    });

    test('§5.11.4 체크 안내 문구: 닫힌 목록·휴지통 화면 (노트/할 일 구분), 포기 불가는 안내 없음', () {
      expect(checkNotice(CheckBlock.closedList, isNote: true), BlockNotice.archivedNote);
      expect(checkNotice(CheckBlock.trashScreen, isNote: false), BlockNotice.trashTask);
      expect(checkNotice(CheckBlock.unsupportedStatusChange, isNote: false), isNull);
    });
  });

  group('§5.11.2 1T 에서 앞당긴 삭제 표시 판정은 그대로', () {
    test('§5.11.2 삭제 표시가 있는 항목은 뺀다 (isNotDeleted·withoutDeleted)', () {
      expect(isNotDeleted(null), isTrue);
      expect(isNotDeleted(DateTime.utc(2026, 1, 1)), isFalse);
      expect(withoutDeleted<int>([1, 2, 3], (i) => i == 2 ? DateTime.utc(2026) : null), [1, 3]);
    });
  });
}
