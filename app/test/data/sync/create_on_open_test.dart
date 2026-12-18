@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 새 상세를 열 때 새 행을 만드는 쓰기 (spec §5.2 「새 앱은 새 상세를 열 때 행을 바로 만든다」 [추정], §5.3 F4, Q116·Q125, 4B-2 A9·A10·A15).
/// 가짜 원격·가짜 시계로 돈다 (sync-contract §1.3).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  Future<void> addList(String id, {String name = '업무'}) async {
    h.remote.addList(
      serverList(
        id: id,
        changedAt: '2026-11-10T08:00:30.000000+00:00',
        name: name,
        isInbox: false,
      ),
    );
    await h.engine.pull();
    await h.engine.idle();
  }

  /// 서버에 [count] 개의 열린 할 일을 [listId] 에 넣고 당겨온다.
  Future<void> seedOpen(String listId, int count, {String prefix = 'o'}) async {
    for (var i = 0; i < count; i++) {
      h.remote.addTask(
        serverTask(
          id: '$prefix$i',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          listId: listId,
          title: '$prefix$i',
          sortOrder: i + 1.0,
        ),
      );
    }
    await h.engine.pull();
    await h.engine.idle();
  }

  setUp(() async {
    h = await detailEngineHarness();
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() => h.dispose());

  group('§5.3 F4 이전 할 일 바로 뒤에 같은 목록·모드로 만든다', () {
    test(
      '§5.3 6 체크리스트 할 일 뒤: 같은 목록·kind=checklist, 제목 비어 있음, 이웃 값 사이, 로컬 먼저·서버에 insert 1건',
      () async {
        await addList('l-work');
        await addServerTask(
          h,
          'a',
          title: 'A',
          listId: 'l-work',
          kind: 'checklist',
          extra: {'sort_order': 1.0},
        );
        await addServerTask(
          h,
          'b',
          title: 'B',
          listId: 'l-work',
          extra: {'sort_order': 2.0},
        );

        final result = await h.engine.createTaskAfter('a');
        expect(result.outcome, SaveAndNewOutcome.created);
        final id = result.taskId!;
        final local = (await h.localTask(id))!;
        expect(local['list_id'], 'l-work');
        expect(local['kind'], 'checklist');
        expect(local['title'], '');
        expect(local['parent_id'], isNull);
        expect(local['sort_order'], 1.5, reason: '이전(1) < 새 < 다음(2)');
        await h.engine.idle();
        expect(h.remote.insertCalls, 1);
        final sent = h.remote.insertedPayloads.single;
        expect(sent['id'], id);
        expect(sent['list_id'], 'l-work');
        expect(sent['kind'], 'checklist');
        expect(sent['title'], '');
        expect(sent['sort_order'], 1.5);
        expect(
          sent.containsKey('parent_id'),
          isFalse,
          reason: '부모·태그·날짜·우선순위는 물려받지 않는다',
        );
        expect(sent.containsKey('tags'), isFalse);
      },
    );

    test('§5.3 4 노트에서는 노트로, 텍스트에서는 텍스트로 만든다', () async {
      await addServerTask(h, 'n', kind: 'note', extra: {'sort_order': 1.0});
      await addServerTask(h, 't', kind: 'text', extra: {'sort_order': 2.0});
      final fromNote = await h.engine.createTaskAfter('n');
      final fromText = await h.engine.createTaskAfter('t');
      expect((await h.localTask(fromNote.taskId!))!['kind'], 'note');
      expect((await h.localTask(fromText.taskId!))!['kind'], 'text');
    });

    test('§5.3 6 이전 할 일이 마지막이면 그 값 + 1', () async {
      await addServerTask(h, 'last', extra: {'sort_order': 5.0});
      final result = await h.engine.createTaskAfter('last');
      expect((await h.localTask(result.taskId!))!['sort_order'], 6.0);
    });

    test('§5.3 6 Q97 보기에서 덮어쓴 순서 값(sort_orders)을 반영해 이웃을 정한다', () async {
      await addServerTask(h, 'a', extra: {'sort_order': 1.0});
      await addServerTask(h, 'b', extra: {'sort_order': 2.0});
      // 이 목록 보기에서는 b 가 a 앞이다 (b=0, a=10).
      h.remote.tables['sort_orders']!
        ..add(
          tableRow(
            'sort_orders',
            'so-a',
            changedAt: '2026-11-10T09:00:03.000000+00:00',
            extra: {
              'view_key': 'list:${SyncHarness.inboxId}',
              'task_id': 'a',
              'sort_order': 10.0,
            },
          ),
        )
        ..add(
          tableRow(
            'sort_orders',
            'so-b',
            changedAt: '2026-11-10T09:00:03.000000+00:00',
            extra: {
              'view_key': 'list:${SyncHarness.inboxId}',
              'task_id': 'b',
              'sort_order': 0.0,
            },
          ),
        );
      await h.engine.pull();
      await h.engine.idle();
      // 보이는 순서: b(0) → a(10). a 뒤는 마지막이므로 11, b 뒤는 (0, 10) 사이 5.
      final afterB = await h.engine.createTaskAfter('b');
      expect((await h.localTask(afterB.taskId!))!['sort_order'], 5.0);
      await h.engine.idle();
      final afterA = await h.engine.createTaskAfter('a');
      expect((await h.localTask(afterA.taskId!))!['sort_order'], 11.0);
    });

    test('§5.3 이전 할 일이 없거나 휴지통에 있으면 만들지 않는다', () async {
      expect(
        (await h.engine.createTaskAfter('없음')).outcome,
        SaveAndNewOutcome.notAllowed,
      );
      await addServerTask(
        h,
        'gone',
        extra: {'deleted_at': '2026-11-10T09:30:00.000000+00:00'},
      );
      expect(
        (await h.engine.createTaskAfter('gone')).outcome,
        SaveAndNewOutcome.notAllowed,
      );
      expect(h.remote.insertCalls, 0);
    });
  });

  group(
    '§5.3 1 한도 (무료 99: 97+1 통과, 98+1 거절) · Q118 H-m 한도에 닿으면 아무것도 만들지 않는다',
    () {
      test(
        '§5.3 1 ITEM-159 step 4 미완료 98 개인 일반 목록에서는 새 행이 생기지 않고 대기열도 비어 있다',
        () async {
          await addList('l-b98');
          await seedOpen('l-b98', 98);
          final before = (await h.localTasks()).length;
          final result = await h.engine.createTaskAfter('o0');
          expect(result.outcome, SaveAndNewOutcome.limitReached);
          expect(result.taskId, isNull);
          expect((await h.localTasks()).length, before);
          expect(await h.store.queueEntries(), isEmpty);
          expect(h.remote.insertCalls, 0);
        },
      );

      test('§5.3 1 경계: 미완료 97 개인 목록에서는 만들어진다 (97 + 1 < 99)', () async {
        await addList('l-b97');
        await seedOpen('l-b97', 97);
        expect(
          (await h.engine.createTaskAfter('o0')).outcome,
          SaveAndNewOutcome.created,
        );
      });

      test(
        '§5.3 1 Q125 A10 (3) 「전체」 보기에서 연 상세는 무료도 Pro 한도로 본다: 로컬은 통과',
        () async {
          await addList('l-b98');
          await seedOpen('l-b98', 98);
          final result = await h.engine.createTaskAfter(
            'o0',
            openedFromAllView: true,
          );
          expect(
            result.outcome,
            SaveAndNewOutcome.created,
            reason: '로컬은 Pro 한도(999)로 센다',
          );
        },
      );

      test('§5.3 1 무료 사용자의 받은편지함은 Pro 한도로 검사한다 (98 개여도 통과)', () async {
        await seedOpen(SyncHarness.inboxId, 98);
        expect(
          (await h.engine.createTaskAfter('o0')).outcome,
          SaveAndNewOutcome.created,
        );
      });

      test('§5.3 1 완료된 할 일은 세지 않는다', () async {
        await addList('l-b98');
        await seedOpen('l-b98', 97);
        h.remote.addTask(
          serverTask(
            id: 'done',
            changedAt: '2026-11-10T09:00:02.000000+00:00',
            listId: 'l-b98',
          )..['status'] = 'completed',
        );
        await h.engine.pull();
        await h.engine.idle();
        expect(
          (await h.engine.createTaskAfter('o0')).outcome,
          SaveAndNewOutcome.created,
        );
      });
    },
  );

  group(
    '§5.3 Q125 서버 T5 가 새 행 넣기를 거절하면: 로컬 행 제거 + 한도 안내(LIMIT_EXCEEDED) + 대기열 비움',
    () {
      test(
        '§5.3 A10 (3) 전체 보기에서 열어 로컬은 통과했지만 서버가 LIMIT_EXCEEDED 로 거절 → 로컬 행이 지워지고 안내가 행 ID 와 코드를 싣는다',
        () async {
          await addList('l-b98');
          await seedOpen('l-b98', 98);
          h.remote.insertErrors.add(
            const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
          );
          final result = await h.engine.createTaskAfter(
            'o0',
            openedFromAllView: true,
          );
          expect(result.outcome, SaveAndNewOutcome.created);
          await h.engine.idle();
          await pumpEventQueue();
          expect(
            await h.localTask(result.taskId!),
            isNull,
            reason: '로컬 행이 지워졌다',
          );
          expect(await h.store.queueEntries(), isEmpty);
          final notice = notices.single;
          expect(notice.kind, SyncNoticeKind.saveFailed);
          expect(notice.code, 'LIMIT_EXCEEDED');
          expect(notice.table, 'tasks');
          expect(notice.rowId, result.taskId);
          expect(
            h.remote.serverTaskById(result.taskId!),
            isNull,
            reason: '서버에는 처음부터 없다',
          );
        },
      );

      test(
        '§5.3 안내는 행이 사라진 것이 보이기 전에 나와 열린 상세가 먼저 거절을 알 수 있다 (안내 → 행 사라짐 순서)',
        () async {
          await addServerTask(h, 'a', extra: {'sort_order': 1.0});
          h.remote.insertErrors.add(
            const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
          );
          final events = <String>[];
          var knownIds = <String>{};
          h.engine.notices.listen((n) => events.add('notice:${n.table}'));
          final sub = h.store.watchRows('tasks').listen((rows) {
            final ids = {for (final r in rows) r['id']! as String};
            if (knownIds.difference(ids).any((id) => id != 'a')) {
              events.add('gone');
            }
            knownIds = ids;
          });
          await h.engine.createTaskAfter('a');
          await h.engine.idle();
          await pumpEventQueue();
          await sub.cancel();
          expect(events, ['notice:tasks', 'gone']);
        },
      );

      test(
        '§5.3 일시 오류(네트워크)면 행이 남고 항목은 대기한다 — 오프라인에서 만든 새 행은 그대로 있다',
        () async {
          await addServerTask(h, 'a', extra: {'sort_order': 1.0});
          h.remote.insertErrors.add(const RemoteException.network());
          final result = await h.engine.createTaskAfter('a');
          await h.engine.idle();
          expect(await h.localTask(result.taskId!), isNotNull);
          expect((await h.store.queueEntries()).single.isPending, isTrue);
          expect(notices, isEmpty);
        },
      );

      test(
        '§5.3 다른 거절 코드(VALIDATION)는 되돌림 대상이 아니다 (항목을 실패로 표시하고 로컬 행은 남긴다, 4A 규칙 그대로)',
        () async {
          await addServerTask(h, 'a', extra: {'sort_order': 1.0});
          h.remote.insertErrors.add(
            const RemoteException(status: 400, message: 'VALIDATION'),
          );
          final result = await h.engine.createTaskAfter('a');
          await h.engine.idle();
          expect(await h.localTask(result.taskId!), isNotNull);
          expect((await h.store.queueEntries()).single.isPending, isFalse);
        },
      );
    },
  );

  group(
    '§5.2 순서: 만들기 → 제목 입력 → 지움 → 정리 가 서버에 insert → update → purge 로 간다 (A15)',
    () {
      test(
        '§5.2 00 §8.1 insert → update → purge 순서로 나가고 서버에 행이 남지 않는다',
        () async {
          h.remote.rpcHandlers['purge_tasks'] = (args) {
            h.remote.tables['tasks']!.removeWhere(
              (row) => (args['p_task_ids']! as List).contains(row['id']),
            );
            return null;
          };
          await addServerTask(h, 'a', extra: {'sort_order': 1.0});
          h.remote.callLog.clear();
          // 서버로 나가기 전에(오프라인처럼) 쓰기를 모은다: 첫 넣기가 일시 오류로 대기한다.
          h.remote.insertErrors.add(const RemoteException.network());
          final id = (await h.engine.createTaskAfter('a')).taskId!;
          await h.engine.idle();
          await h.engine.updateTask(id, {'title': '쳤다'}, autosave: true);
          await h.engine.updateTask(id, {'title': ''}, autosave: true);
          await h.engine.purgeEmptyTask(id);
          expect(await h.localTask(id), isNull, reason: '정리는 로컬에서 즉시');
          // 복구: 대기열이 순서대로 나간다.
          await h.engine.flush(force: true);
          await h.engine.idle();
          final order = [
            for (final call in h.remote.callLog)
              if (call.startsWith('insert:') ||
                  call.startsWith('update:tasks') ||
                  call == 'rpc:purge_tasks')
                call.split(':').first == 'rpc'
                    ? 'purge'
                    : call.split(':').first,
          ];
          expect(order.first, 'insert', reason: '넣기가 먼저 닿는다');
          expect(order.last, 'purge', reason: '정리가 마지막');
          expect(order.where((c) => c == 'purge'), hasLength(1));
          expect(h.remote.serverTaskById(id), isNull);
        },
      );

      test(
        '§5.2 열자마자 닫기(V17): 넣기 응답 전에 정리가 대기열에 들어가도 순서가 지켜져 서버에 행이 남지 않는다',
        () async {
          h.remote.rpcHandlers['purge_tasks'] = (args) {
            h.remote.tables['tasks']!.removeWhere(
              (row) => (args['p_task_ids']! as List).contains(row['id']),
            );
            return null;
          };
          await addServerTask(h, 'a', extra: {'sort_order': 1.0});
          final gate = h.remote.insertGate = Completer<void>(); // 넣기 응답을 붙잡아 둔다
          final id = (await h.engine.createTaskAfter('a')).taskId!;
          await pumpEventQueue();
          await h.engine.purgeEmptyTask(id); // 응답을 기다리지 않고 바로
          expect(await h.localTask(id), isNull, reason: '로컬은 바로 지워진다');
          expect(
            h.remote.callLog.where((c) => c == 'insert:$id'),
            hasLength(1),
            reason: '넣기는 나갔고 응답만 기다리는 중',
          );
          expect(h.remote.rpcCalls, isEmpty, reason: '정리는 넣기가 끝날 때까지 나가지 않는다');
          gate.complete();
          await h.engine.idle();
          expect(
            h.remote.callLog.indexOf('insert:$id'),
            lessThan(h.remote.callLog.indexOf('rpc:purge_tasks')),
            reason: '넣기 → 정리 순서',
          );
          expect(h.remote.serverTaskById(id), isNull);
          expect(await h.localTask(id), isNull);
          expect(await h.store.queueEntries(), isEmpty);
        },
      );
    },
  );

  group('§5.2 딸린 행 확인 (정리 보호, Q117)', () {
    test('§5.2 Q117 체크리스트 항목이나 하위 할 일이 있으면 true, 삭제 표시만 있으면 false', () async {
      await addServerTask(h, 'p');
      expect(await h.engine.taskHasDependents('p'), isFalse);
      await addServerItem(h, 'i1', 'p');
      expect(await h.engine.taskHasDependents('p'), isTrue);
      await addServerTask(h, 'q');
      await addServerTask(h, 'q-child', parentId: 'q');
      expect(await h.engine.taskHasDependents('q'), isTrue);
      await addServerTask(h, 'r');
      await addServerTask(
        h,
        'r-gone',
        parentId: 'r',
        extra: {'deleted_at': '2026-11-10T09:30:00.000000+00:00'},
      );
      expect(await h.engine.taskHasDependents('r'), isFalse);
    });
  });

  group('§5.2 createTask 확장 인자 (종류·부모·태그·날짜·정렬 값)', () {
    test(
      '§5.2 지정한 종류·부모·태그·시작·종일·시간대·정렬 값이 로컬 행과 서버 payload 에 같이 간다',
      () async {
        final id = await h.engine.createTask(
          '하위',
          listId: SyncHarness.inboxId,
          sortOrder: 7,
          kind: 'checklist',
          parentId: 'p',
          tags: const ['home'],
          startLocal: '2026-12-18T00:00',
          isAllDay: true,
          timeZone: 'Asia/Seoul',
        );
        await h.engine.idle();
        final local = (await h.localTask(id!))!;
        expect(local['kind'], 'checklist');
        expect(local['parent_id'], 'p');
        expect(local['tags'], ['home']);
        expect(local['sort_order'], 7);
        final sent = h.remote.insertedPayloads.single;
        expect(sent['start_local'], '2026-12-18T00:00');
        expect(sent['is_all_day'], true);
        expect(sent['time_zone'], 'Asia/Seoul');
      },
    );
  });
}
