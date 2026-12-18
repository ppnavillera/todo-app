import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

/// 부모 연결 (spec §5.5 부모 연결·§7.6 `parentId` [추정], F5 7, Q121, 4B-2 A30·A31).
void main() {
  ParentTask t(
    String id, {
    String? parent,
    String list = 'inbox',
    String kind = 'text',
    int status = 0,
    bool deleted = false,
    String? title,
  }) => ParentTask(
    id: id,
    title: title ?? id,
    listId: list,
    parentId: parent,
    kind: kind,
    status: status,
    isDeleted: deleted,
  );

  List<String> ids(Iterable<ParentTask> tasks) => [for (final x in tasks) x.id];

  test('§5.5 Q121 정책 값: 다른 목록이면 부모의 목록으로 함께 옮긴다, 완료된 할 일은 후보가 아니다', () {
    expect(parentLinkMovesToParentList, isTrue);
    expect(parentCandidatesIncludeCompleted, isFalse);
  });

  group('§5.5 Q121 (1) 후보: 미완료 할 일(노트 제외), 휴지통·보관 목록 아님, 자기·자손 아님', () {
    final tasks = [
      t('Self'),
      t('Self-child', parent: 'Self'),
      t('Self-grand', parent: 'Self-child'),
      t('P-cand', list: 'work'),
      t('Plain'),
      t('Note', kind: 'note'),
      t('Done', status: 2),
      t('Abandoned', status: -1),
      t('Trashed', deleted: true),
      t('InArchive', list: 'old'),
      t('Anc'), // 조상은 후보가 된다
      t('Chk', kind: 'checklist'),
    ];

    test('§5.5 A30 (1) 모든 목록의 미완료 할 일이고 노트·완료·포기·휴지통·보관 목록의 것은 없다', () {
      final found = parentCandidates(
        selfId: 'Self',
        tasks: tasks,
        closedListIds: {'old'},
      );
      expect(ids(found), ['P-cand', 'Plain', 'Anc', 'Chk']);
    });

    test('§5.5 A30 (3) 자기 자신과 자손(하위·손자)은 결과에 없다', () {
      final found = ids(parentCandidates(selfId: 'Self', tasks: tasks));
      expect(found, isNot(contains('Self')));
      expect(found, isNot(contains('Self-child')));
      expect(found, isNot(contains('Self-grand')));
    });

    test('§5.5 A30 (3) 조상은 후보에 있다', () {
      final withAncestor = [t('Anc'), t('Self', parent: 'Anc')];
      expect(ids(parentCandidates(selfId: 'Self', tasks: withAncestor)), [
        'Anc',
      ]);
    });

    test(
      '§5.5 휴지통에 있는 하위 할 일은 자손으로 세지 않는다 (그 아래 줄은 지워진 가지의 것이라 후보 판정에 영향이 없다)',
      () {
        final x = [
          t('Self'),
          t('Gone', parent: 'Self', deleted: true),
          t('Under', parent: 'Gone'),
        ];
        expect(ids(parentCandidates(selfId: 'Self', tasks: x)), ['Under']);
      },
    );

    test('§5.5 정책을 뒤집으면 완료된 것도 후보다', () {
      final found = parentCandidates(
        selfId: 'Self',
        tasks: tasks,
        includeCompleted: true,
      );
      expect(ids(found), containsAll(['Done', 'Abandoned']));
      expect(
        ids(found),
        isNot(contains('Note')),
        reason: '노트는 어느 경우에도 후보가 아니다',
      );
    });
  });

  group('§7.6 A30 (2) 제목 일부로 거른다 (대소문자 무시, 앞뒤 공백 무시)', () {
    final tasks = [
      t('a', title: 'Buy Milk'),
      t('b', title: '우유 사기'),
      t('c', title: 'Trip prep'),
      t('Self', title: 'me'),
    ];
    test(
      '§7.6 대소문자를 가리지 않는다',
      () => expect(
        ids(parentCandidates(selfId: 'Self', tasks: tasks, query: 'milk')),
        ['a'],
      ),
    );
    test(
      '§7.6 한글 일부',
      () => expect(
        ids(parentCandidates(selfId: 'Self', tasks: tasks, query: '우유')),
        ['b'],
      ),
    );
    test(
      '§7.6 앞뒤 공백은 지운다',
      () => expect(
        ids(parentCandidates(selfId: 'Self', tasks: tasks, query: '  TRIP ')),
        ['c'],
      ),
    );
    test(
      '§7.6 빈 검색어는 거르지 않는다',
      () => expect(
        ids(parentCandidates(selfId: 'Self', tasks: tasks, query: '  ')),
        ['a', 'b', 'c'],
      ),
    );
    test(
      '§7.6 맞는 것이 없으면 빈 목록',
      () => expect(
        parentCandidates(selfId: 'Self', tasks: tasks, query: 'zzz'),
        isEmpty,
      ),
    );
  });

  group('§5.5 A31 깊이 검사: 후보 조상 수 + 1 + 내 하위 트리 높이 − 1 ≤ 4', () {
    test('§5.5 A31 식 경계: 조상 3 + 높이 1(하위 없음) = 4 → 된다', () {
      expect(parentLinkDepthOk(candidateAncestors: 3, selfHeight: 1), isTrue);
    });
    test('§5.5 A31 식 경계: 조상 3 + 높이 2(하위 있음) = 5 → 막는다', () {
      expect(parentLinkDepthOk(candidateAncestors: 3, selfHeight: 2), isFalse);
    });
    test('§5.5 식: 조상 0 인 후보에는 높이 4 까지 붙는다', () {
      expect(parentLinkDepthOk(candidateAncestors: 0, selfHeight: 4), isTrue);
      expect(parentLinkDepthOk(candidateAncestors: 0, selfHeight: 5), isFalse);
    });

    // 계약 5장 데이터: 체인 D1→D2→D3→Deep(Deep 의 조상 3개), Self 에 하위 Self-child, 하위 없는 Self-leaf.
    final tasks = [
      t('D1'),
      t('D2', parent: 'D1'),
      t('D3', parent: 'D2'),
      t('Deep', parent: 'D3'),
      t('Self'),
      t('Self-child', parent: 'Self'),
      t('Self-leaf'),
      t('P-cand', list: 'work'),
    ];
    test('§5.5 A31 하위가 있는 Self 를 Deep(조상 3개)에 붙이면 6단계라 막는다', () {
      expect(
        parentLinkAllowed(selfId: 'Self', candidateId: 'Deep', tasks: tasks),
        isFalse,
      );
    });
    test('§5.5 A31 경계: 하위 없는 Self-leaf 를 Deep 에 붙이는 것은 된다', () {
      expect(
        parentLinkAllowed(
          selfId: 'Self-leaf',
          candidateId: 'Deep',
          tasks: tasks,
        ),
        isTrue,
      );
    });
    test('§5.5 A31 최상위 후보 P-cand 에는 하위가 있는 Self 도 붙는다', () {
      expect(
        parentLinkAllowed(selfId: 'Self', candidateId: 'P-cand', tasks: tasks),
        isTrue,
      );
    });
    test('§5.5 휴지통에 있는 하위는 높이에 세지 않는다', () {
      final x = [...tasks, t('Self-trash', parent: 'Self-leaf', deleted: true)];
      expect(
        parentLinkAllowed(selfId: 'Self-leaf', candidateId: 'Deep', tasks: x),
        isTrue,
      );
    });
  });

  group('§5.5 A31 H-k 다른 목록이면 자기와 자손이 부모의 목록으로 함께 옮겨진다', () {
    final tasks = [
      t('Self', list: 'inbox'),
      t('Self-child', parent: 'Self', list: 'inbox'),
      t('Self-grand', parent: 'Self-child', list: 'inbox'),
      t('Self-gone', parent: 'Self', list: 'inbox', deleted: true),
      t('P-cand', list: 'work'),
    ];
    test('§5.5 A31 (3) 부모가 다른 목록이면 자기 + 자손 전부 (삭제 표시 있는 자손은 뺀다)', () {
      expect(
        parentLinkMoveIds(
          selfId: 'Self',
          selfListId: 'inbox',
          parentListId: 'work',
          tasks: tasks,
        ),
        ['Self', 'Self-child', 'Self-grand'],
      );
    });
    test('§5.5 같은 목록이면 옮길 것이 없다', () {
      expect(
        parentLinkMoveIds(
          selfId: 'Self',
          selfListId: 'inbox',
          parentListId: 'inbox',
          tasks: tasks,
        ),
        isEmpty,
      );
    });
    test('§5.5 Q121 (2) 정책을 뒤집으면 옮기지 않는다', () {
      expect(
        parentLinkMoveIds(
          selfId: 'Self',
          selfListId: 'inbox',
          parentListId: 'work',
          tasks: tasks,
          movesToParentList: false,
        ),
        isEmpty,
      );
    });
  });

  group('§5.5 A30 (4) H-s 고른 상태: 한 번에 하나, 다시 누르면 해제, 고른 뒤에만 ✓ 가 켜진다', () {
    test('§5.5 A30 (4) 고르면 그 후보, 같은 후보를 다시 누르면 해제', () {
      expect(toggleParentSelection(null, 'a'), 'a');
      expect(toggleParentSelection('a', 'a'), isNull);
    });
    test('§5.5 A30 (4) 다른 후보를 누르면 고른 것이 바뀐다 (한 번에 하나)', () {
      expect(toggleParentSelection('a', 'b'), 'b');
    });
    test('§5.5 A30 (4) 고르기 전에는 ✓ 가 꺼져 있다', () {
      final all = [t('a'), t('b')];
      expect(
        parentConfirmEnabled(selectedId: null, allCandidates: all),
        isFalse,
      );
      expect(parentConfirmEnabled(selectedId: 'a', allCandidates: all), isTrue);
    });
    test('§5.5 A30 (4) 고른 후보가 후보 목록에서 사라지면(다른 기기에서 삭제 등) ✓ 가 꺼진다', () {
      expect(
        parentConfirmEnabled(selectedId: 'gone', allCandidates: [t('a')]),
        isFalse,
      );
    });
  });
}
