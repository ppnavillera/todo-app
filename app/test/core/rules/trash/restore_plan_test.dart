import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/menu_model.dart';
import 'package:todo_app/core/rules/trash/restore_plan.dart';

const _lists = [
  MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true),
  MenuListRow(id: 'family', name: '가족'),
  MenuListRow(id: 'work', name: '회사'),
  MenuListRow(id: 'closed', name: '보관', isClosed: true),
];

MenuTaskRow _t(
  String id, {
  String list = 'inbox',
  String? parent,
  bool note = false,
  bool deleted = true,
}) => MenuTaskRow(
  id: id,
  listId: list,
  parentId: parent,
  isNote: note,
  deletedAt: deleted ? DateTime.utc(2026, 12, 1) : null,
);

RestorePlan _plan(Set<String> chosen, List<MenuTaskRow> tasks) =>
    planRestore(chosen: chosen, tasks: tasks, lists: _lists);

void main() {
  group('§5.11.8 복원 계획', () {
    test('§5.11.8 4 [확인] 목록이 하나면 그 목록, 둘 이상이면 「원래 목록」', () {
      final tasks = [_t('a', list: 'family'), _t('b', list: 'family'), _t('c')];
      expect(_plan({'a', 'b'}, tasks).singleListId, 'family');
      final two = _plan({'a', 'c'}, tasks);
      expect(two.singleListId, isNull);
      expect(two.destinationListIds, {'family', 'inbox'});
    });

    test('§5.11.8 6B D5 부모를 복원하면 휴지통의 자손도 함께, 자손의 목록도 안내에 센다', () {
      final tasks = [
        _t('p', list: 'family'),
        _t('c', list: 'work', parent: 'p'),
        _t('g', list: 'family', parent: 'c'),
        _t('live', parent: 'p', deleted: false),
      ];
      final plan = _plan({'p'}, tasks);
      expect(plan.restoreIds, {'p', 'c', 'g'});
      expect(plan.singleListId, isNull);
    });

    test('§5.11.8 6B D5 하위만 고르면 그 아래만 복원한다', () {
      final tasks = [_t('p'), _t('c', list: 'work', parent: 'p')];
      final plan = _plan({'c'}, tasks);
      expect(plan.restoreIds, {'c'});
      expect(plan.singleListId, 'work');
    });

    test('§5.11.8 6B D7 원래 목록이 없으면 받은편지함', () {
      final plan = _plan({'a'}, [_t('a', list: 'gone')]);
      expect(plan.singleListId, 'inbox');
      expect(plan.restoreIds, {'a'});
    });

    test('§5.11.8 결B13 보관 목록이 섞인 트리만 남고 나머지는 복원', () {
      final tasks = [
        _t('p', list: 'family'),
        _t('c', list: 'closed', parent: 'p'),
        _t('x', list: 'work'),
      ];
      final plan = _plan({'p', 'c', 'x'}, tasks);
      expect(plan.restoreIds, {'x'});
      expect(plan.blockedIds, {'p', 'c'});
      expect(plan.blockedIsNote, isFalse);
      expect(plan.singleListId, 'work');
    });

    test('§5.1 6B W3 보관 목록의 노트만 막히면 노트 안내', () {
      final plan = _plan({'n'}, [_t('n', list: 'closed', note: true)]);
      expect(plan.restoreIds, isEmpty);
      expect(plan.blockedIsNote, isTrue);
    });

    test('§5.11.8 6B D5·D6 살아 있는 중간 할 일 아래의 휴지통 손자도 함께 복원한다 (서버 R5)', () {
      final plan = _plan(
        {'p'},
        [
          _t('p', list: 'family'),
          _t('m', parent: 'p', deleted: false),
          _t('g', list: 'work', parent: 'm'),
        ],
      );
      expect(plan.restoreIds, {'p', 'g'});
      expect(plan.destinationListIds, {'family', 'work'});
    });

    test('§5.11.8 결B13 살아 있는 중간 아래 손자가 보관 목록이면 트리를 통째로 뺀다', () {
      final tasks = [
        _t('p'),
        _t('m', parent: 'p', deleted: false),
        _t('g', list: 'closed', parent: 'm'),
      ];
      for (final chosen in [
        {'p'},
        {'p', 'g'},
      ]) {
        final plan = _plan(chosen, tasks);
        expect(plan.restoreIds, isEmpty, reason: '$chosen');
        expect(plan.blockedIds, {'p', 'g'}, reason: '$chosen');
      }
    });

    test('§5.11.8 6B D6 살아 있는 중간 아래 손자를 함께 골라도 막힌 트리는 손자까지 남는다', () {
      final plan = _plan(
        {'p', 'g'},
        [
          _t('p'),
          _t('m', parent: 'p', deleted: false),
          _t('g', list: 'work', parent: 'm'),
          _t('x', list: 'closed', parent: 'p'),
        ],
      );
      expect(plan.restoreIds, isEmpty);
      expect(plan.blockedIds, {'p', 'g', 'x'});
    });

    test('§5.11.8 결B13 살아 있는 자손의 목록은 막기와 안내에 세지 않는다', () {
      final plan = _plan(
        {'p'},
        [
          _t('p', list: 'family'),
          _t('m', list: 'closed', parent: 'p', deleted: false),
        ],
      );
      expect(plan.restoreIds, {'p'});
      expect(plan.singleListId, 'family');
      expect(plan.hasBlocked, isFalse);
    });

    test('§5.11.8 휴지통에 없는 ID 는 무시하고, 부모 연결이 돌아도 끝난다', () {
      final tasks = [_t('a', parent: 'b'), _t('b', parent: 'a')];
      expect(_plan({'zzz'}, tasks).restoreIds, isEmpty);
      expect(_plan({'a', 'b'}, tasks).blockedIds, isEmpty);
    });
  });
}
