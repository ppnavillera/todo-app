import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/menu_model.dart';
import 'package:todo_app/core/rules/list_rules/move_order.dart';

const _lists = [
  MenuListRow(id: 'work', name: 'Work', groupId: 'project', sortOrder: 1),
  MenuListRow(id: 'job', name: '작업', sortOrder: 3),
  MenuListRow(id: 'inbox', name: '', isInbox: true, sortOrder: 9),
  MenuListRow(id: 'personal', name: 'Personal', sortOrder: 1),
  MenuListRow(id: 'old', name: '보관', isClosed: true),
];
const _groups = [
  MenuGroupRow(id: 'project', name: 'Project', sortOrder: 2),
  MenuGroupRow(id: 'empty', name: '빈 폴더'),
];

List<String> _ids(List<MoveNode> nodes) => [
  for (final n in nodes)
    switch (n) {
      MoveListNode(:final list) => list.id,
      MoveFolderNode(:final group, :final lists) =>
        '${group.id}(${[for (final l in lists) l.id].join(',')})',
    },
];

void main() {
  test('§5.11.11 A96 기본함이 맨 위, 그 아래는 메뉴처럼 목록과 폴더가 섞이고 보관·빈 폴더는 없다 (`18`)', () {
    expect(_ids(moveNodes(lists: _lists, groups: _groups)), [
      'inbox',
      'personal',
      'project(work)',
      'job',
    ]);
  });

  test('§5.11.11 걸러지면 남은 목록이 없는 폴더도 빠진다', () {
    expect(
      _ids(
        moveNodes(
          lists: _lists,
          groups: _groups,
          matches: (l) => l.name == '작업',
        ),
      ),
      ['job'],
    );
  });
}
