@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 상세의 우선순위·태그·노트 변환 쓰기 (spec §4.5 priority, §4.4 tags, §5.4·Q8, 4B-1 A19·A23·A24).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    h = await detailEngineHarness();
    await addServerTask(h, 'x');
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() => h.dispose());

  Future<void> settleAll() async {
    await h.engine.idle();
    await pumpEventQueue();
    await h.engine.idle();
  }

  List<String> serverTags() => [
    for (final t in h.remote.tables['tags']!) '${t['name']}',
  ];
  List<Object?> serverTaskTags() =>
      (h.remote.serverTaskById('x')!['tags'] as List).toList();

  group('§4.5 priority', () {
    test('§4.5 우선순위를 고르면 로컬 priority 가 바로 바뀌고 서버에도 간다', () async {
      await h.engine.setTaskPriority('x', 3);
      expect((await h.localTask('x'))!['priority'], 3);
      await settleAll();
      expect(h.remote.serverTaskById('x')!['priority'], 3);
    });

    test(
      '§7.1 A11 당겨오기 전에 보관된 목록이면(LIST_CLOSED) 우선순위가 서버 값으로 되돌아가고 안내가 난다',
      () async {
        h.remote.updateErrors.add(
          const RemoteException(status: 403, message: 'LIST_CLOSED'),
        );
        await h.engine.setTaskPriority('x', 5);
        await settleAll();
        expect((await h.localTask('x'))!['priority'], 0);
        expect(notices.map((n) => (n.code, n.rowId)).toList(), [
          ('LIST_CLOSED', 'x'),
        ]);
      },
    );

    test('§8.3 U1 다른 기기가 먼저 우선순위를 바꿨으면 서버 값 + 「다른 기기에서 바뀜」 안내', () async {
      serverEdit(h, 'tasks', 'x', {'priority': 1});
      await h.engine.setTaskPriority('x', 5);
      await settleAll();
      expect((await h.localTask('x'))!['priority'], 1);
      expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
    });
  });

  group('§4.4 tags', () {
    test(
      '§4.4 A24 없는 이름을 붙이면 tags 행이 생기고 할 일의 tags 배열에 이름이 들어간다 (앞뒤 공백 제거)',
      () async {
        expect(await h.engine.attachTag('x', ' 업무 '), '업무');
        await settleAll();
        expect(serverTags(), ['업무']);
        expect(serverTaskTags(), ['업무']);
      },
    );

    test(
      '§4.4 A24 대소문자만 다른 이름은 같은 태그다: 「Work」가 있으면 「work」는 새 태그를 만들지 않고 「Work」로 붙는다',
      () async {
        h.remote.tables['tags']!.add(
          tableRow(
            'tags',
            't1',
            changedAt: '2026-11-10T08:00:08.000000+00:00',
            extra: {'name': 'Work'},
          ),
        );
        await h.engine.pull();
        expect(await h.engine.attachTag('x', 'work'), 'Work');
        await settleAll();
        expect(serverTags(), ['Work']);
        expect(serverTaskTags(), ['Work']);
      },
    );

    test('§4.4 이미 붙은 태그를 다시 붙이면(대소문자만 달라도) 아무것도 하지 않고, 빈 이름은 붙지 않는다', () async {
      await h.engine.attachTag('x', '업무');
      await settleAll();
      h.remote.updateCalls.clear();
      expect(await h.engine.attachTag('x', '업무'), '업무');
      expect(await h.engine.attachTag('x', '   '), isNull);
      await settleAll();
      expect(h.remote.updateCalls, isEmpty);
    });

    test('§4.4 A24 태그를 떼면 배열에서 빠진다 (대소문자 무시), 다른 태그는 남는다', () async {
      await h.engine.attachTag('x', '업무');
      await h.engine.attachTag('x', '집');
      await settleAll();
      await h.engine.detachTag('x', '업무');
      await settleAll();
      expect(serverTaskTags(), ['집']);
    });
  });

  group('§5.4 노트 ↔ 할 일 변환 (Q8)', () {
    test('§5.4 Q8 A19 하위 할 일이 없으면 노트로, 노트는 작업으로 바뀐다 (서버 kind)', () async {
      expect(await h.engine.convertKind('x', toNote: true), isTrue);
      await settleAll();
      expect(h.remote.serverTaskById('x')!['kind'], 'note');
      expect(await h.engine.convertKind('x', toNote: false), isTrue);
      await settleAll();
      expect(h.remote.serverTaskById('x')!['kind'], 'text');
    });

    test('§5.4 Q8 A19 하위 할 일이 있으면 노트로 바꿀 수 없다 (kind 그대로, 쓰기 없음)', () async {
      await addServerTask(h, 'child', parentId: 'x');
      expect(await h.engine.convertKind('x', toNote: true), isFalse);
      await settleAll();
      expect(h.remote.serverTaskById('x')!['kind'], 'text');
      expect(h.remote.updateCalls, isEmpty);
    });

    test('§5.4 Q113 체크리스트 모드의 할 일은 노트로 바꿀 수 없다. 삭제된 하위 할 일은 막지 않는다', () async {
      await addServerTask(h, 'chk', kind: 'checklist');
      expect(await h.engine.convertKind('chk', toNote: true), isFalse);
      await addServerTask(
        h,
        'del',
        parentId: 'x',
        extra: {'deleted_at': '2026-11-10T09:00:01.000000+00:00'},
      );
      expect(await h.engine.convertKind('x', toNote: true), isTrue);
    });
  });
}
