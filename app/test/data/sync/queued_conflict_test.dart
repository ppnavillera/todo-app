@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';
import 'package:todo_app/data/sync/typed_journal.dart';
import 'package:todo_app/data/sync/typed_replay.dart';

import '../../support/fake_journal_storage.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.3, 사람 결정 2026-12-25 (Q178·Q179): 쌓인 수정을 보낼 때의 충돌.
///
/// - 표: 필드 6 × 오프라인 수정 1·2번 × 다시 켰는지 × 다른 기기가 같은 필드를 고쳤는지 = 48칸.
/// - 「다른 기기가 같은 필드 아니오」는 같은 행의 **다른 필드**를 고친 것이다(version 충돌은 난다).
/// - 「다시 켬」은 오프라인에서 고친 뒤 엔진을 버리고 새 엔진(새 실행)으로 보내는 것이다.
const String _added = '2026-11-10T08:30:00.000000+00:00';

enum _Field { title, content, item, priority, tags, list }

const _textFields = {_Field.title, _Field.content, _Field.item};

class _World {
  _World._(this.h);

  SyncHarness h;
  final List<SyncNotice> notices = [];

  static Future<_World> create({
    String kind = 'text',
    String content = '',
  }) async {
    final h = SyncHarness.create();
    await h.seedInbox();
    for (final id in const ['L2', 'L3', 'L4']) {
      h.remote.addList(
        serverList(id: id, changedAt: _added, name: id, isInbox: false),
      );
    }
    h.remote.addTask({
      ...serverTask(id: 'x', changedAt: _added, title: '가'),
      'kind': kind,
      'content': content,
    });
    if (kind == 'checklist') {
      h.remote.tables['checklist_items']!.add(
        tableRow(
          'checklist_items',
          'i1',
          changedAt: _added,
          extra: {
            'task_id': 'x',
            'title': 'orig',
            'is_checked': false,
            'sort_order': 0.0,
          },
        ),
      );
    }
    await h.engine.pull();
    await h.engine.idle();
    final world = _World._(h);
    h.engine.notices.listen(world.notices.add);
    return world;
  }

  JsonRow serverRow(String table, String id) => h.remote.serverRow(table, id)!;

  /// 다른 기기의 수정 (아직 당겨오지 않았다).
  void serverEdits(String table, String id, Map<String, Object?> changes) {
    final row = serverRow(table, id);
    row
      ..addAll(changes)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  void offline(String rowId) =>
      h.remote.rejectUpdateFor[rowId] = const RemoteException.network();

  /// 다시 이어진다. [restart] 면 앱을 닫았다가 연다(같은 DB, 새 엔진).
  Future<void> reconnect({required bool restart}) async {
    await h.engine.idle();
    h.remote.rejectUpdateFor.clear();
    if (restart) {
      h.engine.dispose();
      h = SyncHarness.create(
        store: h.store,
        remote: h.remote,
        clock: h.clock,
        scheduler: h.scheduler,
      );
      h.engine.notices.listen(notices.add);
      h.engine.start();
    } else {
      await h.engine.flush(force: true);
    }
    await h.engine.idle();
    await pumpEventQueue();
    await h.engine.idle();
  }

  int get changed =>
      notices.where((n) => n.kind == SyncNoticeKind.changedElsewhere).length;

  Future<List<Object?>> held(String field) async => [
    for (final entry in await h.store.queueEntries())
      if (entry.status == queueHeld &&
          (entry.payload['held']! as Map).containsKey(field))
        (entry.payload['held']! as Map)[field],
  ];

  Future<List<QueueEntry>> pending() async => [
    for (final entry in await h.store.queueEntries())
      if (entry.isPending) entry,
  ];

  Future<void> dispose() => h.dispose();
}

typedef _Spec = ({
  String table,
  String row,
  String column,
  List<Object?> mine,
  Object? theirs,
  String otherColumn,
  Object? otherValue,
  Future<void> Function(_World w, Object? value) edit,
});

_Spec _spec(_Field field) => switch (field) {
  _Field.title => (
    table: 'tasks',
    row: 'x',
    column: 'title',
    mine: ['B', 'C'],
    theirs: 'T',
    otherColumn: 'priority',
    otherValue: 3,
    edit: (w, v) => w.h.engine.updateTask('x', {'title': v}, autosave: true),
  ),
  _Field.content => (
    table: 'tasks',
    row: 'x',
    column: 'content',
    mine: ['B', 'C'],
    theirs: 'T',
    otherColumn: 'priority',
    otherValue: 3,
    edit: (w, v) => w.h.engine.updateTask('x', {'content': v}, autosave: true),
  ),
  _Field.item => (
    table: 'checklist_items',
    row: 'i1',
    column: 'title',
    mine: ['B', 'C'],
    theirs: 'T',
    otherColumn: 'is_checked',
    otherValue: true,
    // Q215: 화면의 항목 저장은 치는 글이다 (제목·본문과 같다).
    edit: (w, v) =>
        w.h.engine.renameChecklistItem('i1', v! as String, autosave: true),
  ),
  _Field.priority => (
    table: 'tasks',
    row: 'x',
    column: 'priority',
    mine: [1, 5],
    theirs: 3,
    otherColumn: 'title',
    otherValue: 'T',
    edit: (w, v) => w.h.engine.setTaskPriority('x', v! as int),
  ),
  _Field.tags => (
    table: 'tasks',
    row: 'x',
    column: 'tags',
    mine: [
      ['a'],
      ['a', 'b'],
    ],
    theirs: ['z'],
    otherColumn: 'title',
    otherValue: 'T',
    edit: (w, v) async =>
        w.h.engine.attachTag('x', (v! as List).last as String),
  ),
  _Field.list => (
    table: 'tasks',
    row: 'x',
    column: 'list_id',
    mine: ['L2', 'L3'],
    theirs: 'L4',
    otherColumn: 'title',
    otherValue: 'T',
    edit: (w, v) async => w.h.engine.moveTaskToList('x', v! as String),
  ),
};

const _names = {
  _Field.title: '제목',
  _Field.content: '본문',
  _Field.item: '체크 항목 글',
  _Field.priority: '우선순위',
  _Field.tags: '태그',
  _Field.list: '목록',
};

void main() {
  group('§8.3 Q178·Q179 표 48칸', () {
    for (final field in _Field.values) {
      for (final edits in const [1, 2]) {
        for (final restart in const [false, true]) {
          for (final same in const [false, true]) {
            final name =
                '§8.3 ${_names[field]} · $edits번 · 다시 ${restart ? '켬' : '안 켬'} · 같은 필드 ${same ? '예' : '아니오'}';
            test(name, () async {
              final spec = _spec(field);
              final w = await _World.create(
                kind: field == _Field.item ? 'checklist' : 'text',
              );
              w.offline(spec.row);
              for (final value in spec.mine.take(edits)) {
                await spec.edit(w, value);
                await w.h.engine.idle();
              }
              w.serverEdits(
                spec.table,
                spec.row,
                same
                    ? {spec.column: spec.theirs}
                    : {spec.otherColumn: spec.otherValue},
              );
              await w.reconnect(restart: restart);

              final mine = spec.mine[edits - 1];
              // 자동 저장 중인 글(제목·본문, 체크 항목의 글 — 사람 결정 2026-12-25 Q215)은 앱을 켠 동안만 내 값이 이긴다
              // (§8.3 예외).
              final typing = _textFields.contains(field) && !restart;
              // 글이 아닌 필드를 2번 고친 칸도 서버 값이 남는다 (6B D18·결B14, Q211 — 6A-1 에서 고쳤다).
              final lost = same && !typing;
              // 치는 글이 이길 때 덮이는 남의 글은 보관하고 알린다 (사람 결정 2026-12-25, Q210).
              final theirsKept = same && typing;
              final expected = lost ? spec.theirs : mine;
              final row = w.serverRow(spec.table, spec.row);
              final local = (await w.h.store.getRow(spec.table, spec.row))!;
              expect(row[spec.column], expected, reason: '서버 값');
              expect(local[spec.column], expected, reason: '로컬(화면) 값');
              if (!same) {
                expect(
                  row[spec.otherColumn],
                  spec.otherValue,
                  reason: '다른 기기의 다른 필드가 남는다',
                );
                expect(local[spec.otherColumn], spec.otherValue);
              }
              expect(
                w.changed,
                lost || theirsKept ? 1 : 0,
                reason: '「다른 기기에서 바뀜」 수',
              );
              expect(
                await w.held(spec.column),
                theirsKept
                    ? [spec.theirs]
                    : lost && _textFields.contains(field)
                    ? [mine]
                    : isEmpty,
                reason: '보관한 글',
              );
              expect(await w.pending(), isEmpty);
              await w.dispose();
            });
          }
        }
      }
    }
  });

  group('§8.3 Q178·Q179 표 밖', () {
    test('§8.3 Q215 치는 글이 아닌 항목 저장(autosave 없음)은 켜 둔 채 충돌해도 서버 글이 남는다', () async {
      final w = await _World.create(kind: 'checklist');
      w.offline('i1');
      await w.h.engine.renameChecklistItem('i1', 'B');
      await w.h.engine.idle();
      w.serverEdits('checklist_items', 'i1', {'title': 'T'});
      await w.reconnect(restart: false);

      expect(w.serverRow('checklist_items', 'i1')['title'], 'T');
      expect(w.changed, 1);
      expect(await w.held('title'), ['B']);
      expect(await w.pending(), isEmpty);
      await w.dispose();
    });

    for (final restart in const [false, true]) {
      final when = restart ? '다시 켬' : '다시 안 켬';
      test('§8.3 첫 수정은 반영되고 응답만 잃었다($when): 둘째 수정을 남의 변경으로 보지 않는다', () async {
        final w = await _World.create();
        w.offline('x');
        await w.h.engine.updateTask('x', {'title': 'B'}, autosave: true);
        await w.h.engine.updateTask('x', {'title': 'C'}, autosave: true);
        await w.h.engine.idle();
        w.serverEdits('tasks', 'x', {'title': 'B'}); // 앞 시도가 서버에는 닿았다
        await w.reconnect(restart: restart);
        expect(w.serverRow('tasks', 'x')['title'], 'C');
        expect((await w.h.localTask('x'))!['title'], 'C');
        expect(w.changed, 0);
        expect(await w.held('title'), isEmpty);
        expect(await w.pending(), isEmpty);
        await w.dispose();
      });

      test('§8.3 다른 기기의 글이 내 마지막 글과 같다($when): 안내·보관 없음', () async {
        final w = await _World.create();
        w.offline('x');
        await w.h.engine.updateTask('x', {'title': 'B'}, autosave: true);
        await w.h.engine.updateTask('x', {'title': 'C'}, autosave: true);
        await w.h.engine.idle();
        w.serverEdits('tasks', 'x', {'title': 'C'});
        await w.reconnect(restart: restart);
        expect(w.serverRow('tasks', 'x')['title'], 'C');
        expect((await w.h.localTask('x'))!['title'], 'C');
        expect(w.changed, 0);
        expect(await w.held('title'), isEmpty);
        expect(await w.pending(), isEmpty);
        await w.dispose();
      });
    }

    test('§8.3 내 글이 비었다(본문을 지움, 다시 켬): 서버 값 + 안내, 보관 없음', () async {
      final w = await _World.create(content: 'old');
      w.offline('x');
      await w.h.engine.updateTask('x', {'content': ''}, autosave: true);
      await w.h.engine.idle();
      w.serverEdits('tasks', 'x', {'content': 'T'});
      await w.reconnect(restart: true);
      expect(w.serverRow('tasks', 'x')['content'], 'T');
      expect((await w.h.localTask('x'))!['content'], 'T');
      expect(w.changed, 1);
      expect(await w.held('content'), isEmpty);
      await w.dispose();
    });

    for (final theirsColumn in const ['content', 'title']) {
      test(
        '§8.3 두 수정이 다른 필드(제목 → 본문)이고 다른 기기가 $theirsColumn 만 고쳤다(다시 켬): 그 필드만 진다',
        () async {
          final mineColumn = theirsColumn == 'title' ? 'content' : 'title';
          final w = await _World.create();
          w.offline('x');
          await w.h.engine.updateTask('x', {'title': '내 제목'}, autosave: true);
          await w.h.engine.updateTask('x', {'content': '내 본문'}, autosave: true);
          await w.h.engine.idle();
          w.serverEdits('tasks', 'x', {theirsColumn: 'T'});
          await w.reconnect(restart: true);
          final mine = {'title': '내 제목', 'content': '내 본문'};
          final row = w.serverRow('tasks', 'x');
          final local = (await w.h.localTask('x'))!;
          expect(row[theirsColumn], 'T');
          expect(local[theirsColumn], 'T');
          expect(row[mineColumn], mine[mineColumn]);
          expect(local[mineColumn], mine[mineColumn]);
          expect(w.changed, 1);
          expect(await w.held(theirsColumn), [mine[theirsColumn]]);
          expect(await w.held(mineColumn), isEmpty);
          expect(await w.pending(), isEmpty);
          await w.dispose();
        },
      );
    }

    test('§8.3 두 수정 사이에 모드 전환이 끼었다: 전환이 바꾼 본문을 남의 변경으로 보지 않는다', () async {
      final w = await _World.create(content: 'a\nb');
      w.h.remote.installChecklistRpcs();
      w.offline('x');
      await w.h.engine.updateTask('x', {'title': '내 제목'}, autosave: true);
      await w.h.engine.idle();
      await w.h.engine.switchToChecklist('x');
      await w.h.engine.switchToText('x');
      await w.h.engine.idle();
      w.serverEdits('tasks', 'x', {'priority': 3});
      final mineContent = (await w.h.localTask('x'))!['content'];
      await w.reconnect(restart: true);
      expect(w.serverRow('tasks', 'x')['title'], '내 제목');
      expect(w.serverRow('tasks', 'x')['content'], mineContent);
      expect(w.serverRow('tasks', 'x')['priority'], 3);
      expect(w.changed, 0);
      expect(await w.held('content'), isEmpty);
      await w.dispose();
    });

    for (final theirsChanged in const [true, false]) {
      test(
        '§8.3 태그 이름 바꾸기 뒤에 제목을 고쳤고 다른 기기가 ${theirsChanged ? '제목' : '우선순위'}을 고쳤다(다시 켬): '
        '${theirsChanged ? '서버 값 + 안내 + 보관' : '내 제목'}',
        () async {
          final w = await _World.create();
          w.serverEdits('tasks', 'x', {
            'tags': ['old'],
          });
          w.h.remote.tables['tags']!.add(
            tableRow(
              'tags',
              'g1',
              changedAt: w.h.remote.nowText,
              extra: {'name': 'old'},
            ),
          );
          await w.h.engine.pull();
          await w.h.engine.idle();
          var offline = true;
          w.h.remote.rpcHandlers['rename_tag'] = (args) {
            if (offline) {
              throw const RemoteException.network();
            }
            w.serverEdits('tasks', 'x', {
              'tags': ['new'],
            });
            w.serverRow('tags', 'g1')
              ..['name'] = 'new'
              ..['version'] = 2;
            return null;
          };
          await w.h.engine.renameTag('old', 'new');
          await w.h.engine.updateTask('x', {'title': '내 제목'}, autosave: true);
          await w.h.engine.idle();
          w.serverEdits(
            'tasks',
            'x',
            theirsChanged ? {'title': 'T'} : {'priority': 3},
          );
          offline = false;
          await w.reconnect(restart: true);
          expect(
            w.serverRow('tasks', 'x')['title'],
            theirsChanged ? 'T' : '내 제목',
          );
          expect(
            (await w.h.localTask('x'))!['title'],
            theirsChanged ? 'T' : '내 제목',
          );
          expect(w.changed, theirsChanged ? 1 : 0);
          expect(await w.held('title'), theirsChanged ? ['내 제목'] : isEmpty);
          expect(await w.pending(), isEmpty);
          await w.dispose();
        },
      );
    }

    for (final (label, content, theirs) in [
      ('줄바꿈 모양만 다르다', 'a\r\nb', 'a\nb'),
      ('없음과 빈 글만 다르다', null, ''),
    ]) {
      test('§8.3 서버 본문이 고치기 전 값과 $label(다시 켬): 남의 변경이 아니니 내 글을 보낸다', () async {
        final w = await _World.create();
        w.serverEdits('tasks', 'x', {'content': content});
        await w.h.engine.pull();
        await w.h.engine.idle();
        w.offline('x');
        await w.h.engine.updateTask('x', {'content': '내 본문'}, autosave: true);
        await w.h.engine.idle();
        w.serverEdits('tasks', 'x', {'content': theirs, 'priority': 3});
        await w.reconnect(restart: true);
        expect(w.serverRow('tasks', 'x')['content'], '내 본문');
        expect((await w.h.localTask('x'))!['content'], '내 본문');
        expect(w.changed, 0);
        expect(await w.held('content'), isEmpty);
        expect(await w.pending(), isEmpty);
        await w.dispose();
      });
    }

    test(
      '§8.3 지난 실행의 수정 뒤에 이번 실행에서 같은 칸을 더 쳤다: 지금 치는 글이 남고 남의 글은 보관·안내 (예외)',
      () async {
        final w = await _World.create();
        w.offline('x');
        await w.h.engine.updateTask('x', {'title': 'B'}, autosave: true);
        await w.h.engine.idle();
        w.h.engine.dispose();
        w.h = SyncHarness.create(
          store: w.h.store,
          remote: w.h.remote,
          clock: w.h.clock,
          scheduler: w.h.scheduler,
        );
        w.h.engine.notices.listen(w.notices.add);
        await w.h.engine.updateTask('x', {'title': 'C'}, autosave: true);
        await w.h.engine.idle();
        w.serverEdits('tasks', 'x', {'title': 'T'});
        await w.reconnect(restart: false);
        expect(w.serverRow('tasks', 'x')['title'], 'C');
        expect((await w.h.localTask('x'))!['title'], 'C');
        expect(w.changed, 1);
        expect(await w.held('title'), ['T']);
        expect(await w.pending(), isEmpty);
        await w.dispose();
      },
    );

    test('§8.3 Q176 복원과 대기열이 같은 글을 함께 갖는다(다시 켬): 한 번만 보관한다', () async {
      final w = await _World.create();
      final disk = JournalDisk();
      final old = disk.open();
      final before = TypedJournal(
        storage: old,
        userId: 'user-a',
        enabled: () => true,
        clock: w.h.clock,
      );
      w.offline('x');
      before.forTask('x').type(titleSlot, 'B', base: '가');
      await w.h.engine.updateTask('x', {'title': 'B'}, autosave: true);
      await w.h.engine.idle();
      disk.kill(old);
      w.serverEdits('tasks', 'x', {'title': 'T'});
      await w.reconnect(restart: true);
      await replayTypedText(
        journal: TypedJournal(
          storage: disk.open(),
          userId: 'user-a',
          enabled: () => true,
          clock: w.h.clock,
        ),
        engine: w.h.engine,
        store: w.h.store,
        checklistAddDrafts: {},
      );
      await w.h.engine.idle();
      expect(w.serverRow('tasks', 'x')['title'], 'T');
      expect(await w.held('title'), ['B']);
      await w.dispose();
    });

    for (final back in const [false, true]) {
      test(
        '§8.3 제목을 고친 뒤 체크리스트로 바꿨고${back ? ' 다시 텍스트로 바꿨고' : ''} 다른 기기가 본문을 고쳤다: 남의 본문이 남고 안내',
        () async {
          final w = await _World.create(content: 'a\nb');
          w.h.remote.installChecklistRpcs();
          w.offline('x');
          await w.h.engine.updateTask('x', {'title': '내 제목'}, autosave: true);
          await w.h.engine.idle();
          await w.h.engine.switchToChecklist('x');
          if (back) {
            await w.h.engine.switchToText('x');
          }
          await w.h.engine.idle();
          w.serverEdits('tasks', 'x', {'content': '남의 본문'});
          await w.reconnect(restart: true);
          expect(w.serverRow('tasks', 'x')['content'], '남의 본문');
          expect((await w.h.localTask('x'))!['content'], '남의 본문');
          expect(w.serverRow('tasks', 'x')['title'], '내 제목');
          expect(w.serverRow('tasks', 'x')['kind'], 'text');
          expect(w.changed, greaterThan(0));
          expect(await w.pending(), isEmpty);
          await w.dispose();
        },
      );
    }

    test('§8.3 제목을 고친 뒤 체크리스트로 바꿨고 다른 기기가 우선순위만 고쳤다: 전환이 그대로 된다', () async {
      final w = await _World.create(content: 'a\nb');
      w.h.remote.installChecklistRpcs();
      w.offline('x');
      await w.h.engine.updateTask('x', {'title': '내 제목'}, autosave: true);
      await w.h.engine.idle();
      await w.h.engine.switchToChecklist('x');
      await w.h.engine.idle();
      w.serverEdits('tasks', 'x', {'priority': 3});
      await w.reconnect(restart: true);
      final row = w.serverRow('tasks', 'x');
      expect(
        (row['title'], row['kind'], row['content'], row['priority']),
        ('내 제목', 'checklist', '', 3),
      );
      expect(w.h.remote.tables['checklist_items']!.map((i) => i['title']), [
        'a',
        'b',
      ]);
      expect(w.changed, 0);
      expect(await w.pending(), isEmpty);
      await w.dispose();
    });

    test('§8.3 태그 이름 바꾸기 뒤에 체크리스트로 바꿨고 다른 기기가 본문을 고쳤다: 남의 본문이 남고 안내', () async {
      final w = await _World.create(content: 'a\nb');
      w.h.remote.installChecklistRpcs();
      w.serverEdits('tasks', 'x', {
        'tags': ['old'],
      });
      w.h.remote.tables['tags']!.add(
        tableRow(
          'tags',
          'g1',
          changedAt: w.h.remote.nowText,
          extra: {'name': 'old'},
        ),
      );
      await w.h.engine.pull();
      await w.h.engine.idle();
      var offline = true;
      w.h.remote.rpcHandlers['rename_tag'] = (args) {
        if (offline) {
          throw const RemoteException.network();
        }
        w.serverEdits('tasks', 'x', {
          'tags': ['new'],
        });
        w.serverRow('tags', 'g1')
          ..['name'] = 'new'
          ..['version'] = 2;
        return null;
      };
      await w.h.engine.renameTag('old', 'new');
      await w.h.engine.switchToChecklist('x');
      await w.h.engine.idle();
      w.serverEdits('tasks', 'x', {'content': '남의 본문'});
      offline = false;
      await w.reconnect(restart: true);
      expect(w.serverRow('tasks', 'x')['content'], '남의 본문');
      expect((await w.h.localTask('x'))!['content'], '남의 본문');
      expect(w.changed, greaterThan(0));
      expect(await w.pending(), isEmpty);
      await w.dispose();
    });
  });
}
