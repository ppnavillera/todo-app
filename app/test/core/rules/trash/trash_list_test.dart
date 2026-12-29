import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/menu_model.dart';
import 'package:todo_app/core/rules/trash/trash_list.dart';

MenuTaskRow _t(String id, {String modified = '', bool deleted = true}) =>
    MenuTaskRow(
      id: id,
      listId: 'inbox',
      modifiedAt: modified,
      deletedAt: deleted ? DateTime.utc(2026, 12, 1) : null,
    );

void main() {
  group('§5.11.8 휴지통의 줄', () {
    test('§5.11.8 [추정] 수정 시각 내림차순, 시각 없는 것은 맨 뒤, 같으면 ID', () {
      final rows = trashRows([
        _t('none'),
        _t('old', modified: '2026-12-01T10:00:00Z'),
        _t('b', modified: '2026-12-02T10:00:00.000Z'),
        _t('a', modified: '2026-12-02T10:00:00+00:00'),
        _t('newest', modified: '2026-12-02T10:00:00.001Z'),
      ]);
      expect([for (final r in rows) r.id], ['newest', 'a', 'b', 'old', 'none']);
    });

    test('§5.11.8 [확인] 휴지통이 아닌 것과 되돌리기 대기 중인 것은 뺀다', () {
      final rows = trashRows(
        [_t('live', deleted: false), _t('pending'), _t('shown')],
        hiddenIds: {'pending'},
      );
      expect([for (final r in rows) r.id], ['shown']);
    });

    test('§5.11.8 [확인] 50개씩 읽는다', () => expect(trashPageSize, 50));
  });
}
