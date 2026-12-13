@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/sync_harness.dart';

/// 체크리스트 항목 체크 (spec §5.5 [확인], §5.11.5, §4.5 progress, §4.6, R9, 4B-1 A20·A21).
void main() {
  late SyncHarness h;
  late List<SyncNotice> notices;

  setUp(() async {
    h = await detailEngineHarness();
    notices = [];
    h.engine.notices.listen(notices.add);
  });

  tearDown(() => h.dispose());

  Future<List<QueueEntry>> entries() => h.store.queueEntries();
  Future<void> settleAll() async {
    await h.engine.idle();
    await pumpEventQueue();
    await h.engine.idle();
  }

  /// 체크리스트 할 일 `x` 와 항목 [n] 개 (앞에서 [checked] 개는 체크됨).
  Future<void> checklist(
    int n, {
    int checked = 0,
    Map<String, Object?> task = const {},
  }) async {
    await addServerTask(h, 'x', kind: 'checklist', extra: task);
    for (var i = 1; i <= n; i++) {
      await addServerItem(
        h,
        'i$i',
        'x',
        title: '항목$i',
        checked: i <= checked,
        order: i.toDouble(),
      );
    }
  }

  Future<JsonRow> item(String id) async =>
      (await h.store.getRow('checklist_items', id))!;

  group('§5.5 항목 체크 → 진행률 (R9)', () {
    test(
      '§5.5 §4.5 3개 중 1개 체크 → 진행률 33, R9 인자(항목 version·체크·진행률)와 완료 시각: 체크 때 넣고 해제 때 지운다',
      () async {
        await checklist(3);
        final result = await h.engine.setChecklistItemChecked(
          'i1',
          checked: true,
        );
        expect(result.changed, isTrue);
        expect(result.parentCompleted, isFalse);
        expect((await item('i1'))['is_checked'], true, reason: '로컬 먼저');
        expect((await item('i1'))['completed_at'], isNotNull);
        expect((await h.localTask('x'))!['progress'], 33);
        await settleAll();

        final call = h.remote.rpcCalls.single;
        expect(call.name, 'set_checklist_item_checked');
        expect(
          [
            call.args['p_item_id'],
            call.args['p_expected_version'],
            call.args['p_is_checked'],
            call.args['p_progress'],
          ],
          ['i1', 1, true, 33],
        );
        expect(call.args['p_task_status'], isNull);
        expect(
          h.remote.serverRow('checklist_items', 'i1')!['completed_at'],
          isNotNull,
          reason: '서버 값은 R9 가 넣는다',
        );
        expect(h.remote.serverTaskById('x')!['progress'], 33);

        await h.engine.setChecklistItemChecked('i1', checked: false);
        expect((await item('i1'))['completed_at'], isNull, reason: '해제 때 지운다');
        await settleAll();
        expect(
          h.remote.serverRow('checklist_items', 'i1')!['completed_at'],
          isNull,
        );
        expect(h.remote.serverTaskById('x')!['progress'], 0);
        expect(await entries(), isEmpty);
      },
    );

    test('§4.5 진행률 반올림: 1/3 = 33 · 2/3 = 67', () async {
      await checklist(3);
      await h.engine.setChecklistItemChecked('i1', checked: true);
      await h.engine.setChecklistItemChecked('i2', checked: true);
      expect((await h.localTask('x'))!['progress'], 67);
      await settleAll();
      expect(h.remote.serverTaskById('x')!['progress'], 67);
    });

    test(
      '§5.5 같은 값으로 바꾸면 아무것도 보내지 않는다. 연달아 두 항목을 체크해도 두 번째가 version 충돌 없이 나간다',
      () async {
        await checklist(3);
        expect(
          (await h.engine.setChecklistItemChecked(
            'i1',
            checked: false,
          )).changed,
          isFalse,
        );
        await h.engine.setChecklistItemChecked('i1', checked: true);
        await h.engine.setChecklistItemChecked('i2', checked: true);
        await settleAll();
        expect(h.remote.rpcCalls, hasLength(2));
        expect(notices, isEmpty);
        expect(await entries(), isEmpty);
      },
    );

    test(
      '§4.6 항목은 task_id 로 붙는다: 다른 할 일의 항목·하위 할 일(parent_id)은 진행률에 들어가지 않는다',
      () async {
        await checklist(2);
        await addServerTask(h, 'child', parentId: 'x', status: 'completed');
        await addServerTask(h, 'y', kind: 'checklist');
        await addServerItem(h, 'other', 'y', title: '다른 할 일 항목');
        await h.engine.setChecklistItemChecked('i1', checked: true);
        expect(
          (await h.localTask('x'))!['progress'],
          50,
          reason: '항목 2개 중 1개 (하위 할 일은 세지 않는다)',
        );
        expect((await h.localTask('y'))!['progress'], 0);
        expect((await item('other'))['is_checked'], false);
      },
    );
  });

  group('§5.5 마지막 항목 → 할 일 완료 (조건 3개)', () {
    test(
      '§5.5 §5.11.5 마지막 항목을 체크하면 미완료 할 일이 완료된다: R9 p_task_status=completed, 로컬·서버 status=completed, 진행률 100',
      () async {
        await checklist(2, checked: 1);
        final result = await h.engine.setChecklistItemChecked(
          'i2',
          checked: true,
        );
        expect(result.parentCompleted, isTrue);
        expect((await h.localTask('x'))!['status'], 'completed');
        await settleAll();
        expect(h.remote.rpcCalls.single.args['p_task_status'], 'completed');
        expect(h.remote.serverTaskById('x')!['status'], 'completed');
        expect(h.remote.serverTaskById('x')!['progress'], 100);
      },
    );

    test('§5.5 미완료 하위 할 일이 있으면 마지막 항목을 체크해도 할 일은 미완료 그대로다 (진행률만)', () async {
      await checklist(1);
      await addServerTask(h, 'child', parentId: 'x');
      final result = await h.engine.setChecklistItemChecked(
        'i1',
        checked: true,
      );
      expect(result.parentCompleted, isFalse);
      await settleAll();
      expect(h.remote.rpcCalls.single.args['p_task_status'], isNull);
      expect(h.remote.serverTaskById('x')!['status'], 'open');
      expect(h.remote.serverTaskById('x')!['progress'], 100);
    });

    test('§5.5 완료된 하위 할 일만 있으면 완료된다', () async {
      await checklist(1);
      await addServerTask(h, 'child', parentId: 'x', status: 'completed');
      expect(
        (await h.engine.setChecklistItemChecked(
          'i1',
          checked: true,
        )).parentCompleted,
        isTrue,
      );
    });

    test(
      '§5.5 ITEM-192 반복 할 일은 이번 스프린트에 자동 완료하지 않는다 (항목 체크·진행률만, 반복 시리즈를 잘못 닫지 않는다)',
      () async {
        await checklist(
          1,
          task: {'repeat_rule': 'FREQ=DAILY', 'repeat_basis': 'due'},
        );
        final result = await h.engine.setChecklistItemChecked(
          'i1',
          checked: true,
        );
        expect(result.parentCompleted, isFalse);
        await settleAll();
        expect(h.remote.rpcCalls.single.args['p_task_status'], isNull);
        expect(h.remote.serverTaskById('x')!['status'], 'open');
        expect(h.remote.serverTaskById('x')!['progress'], 100);
      },
    );

    test('§4.5 이미 완료된 할 일은 항목을 체크해도 진행률을 다시 계산하지 않는다', () async {
      await checklist(
        2,
        checked: 1,
        task: {'status': 'completed', 'progress': 50},
      );
      await h.engine.setChecklistItemChecked('i2', checked: true);
      expect(
        (await h.localTask('x'))!['progress'],
        50,
        reason: '이미 완료된 할 일은 다시 계산하지 않는다 (§4.5)',
      );
    });
  });

  group('§5.11.5 항목 되돌리기: 부모를 먼저 미완료로', () {
    test(
      '§5.11.5 A21 모든 항목이 완료였던 완료 할 일의 항목을 풀면 부모가 먼저 미완료로 돌아오고 진행률이 다시 계산된다 (서버 open)',
      () async {
        await checklist(
          2,
          checked: 2,
          task: {
            'status': 'completed',
            'progress': 100,
            'completed_at': '2026-11-10T09:00:00.000000+00:00',
          },
        );
        final result = await h.engine.setChecklistItemChecked(
          'i1',
          checked: false,
        );
        expect(result.parentReopened, isTrue);
        final local = (await h.localTask('x'))!;
        expect(
          [local['status'], local['completed_at'], local['progress']],
          ['open', null, 50],
        );
        await settleAll();
        expect(h.remote.serverTaskById('x')!['status'], 'open');
        expect(h.remote.serverTaskById('x')!['progress'], 50);
        expect(
          h.remote.rpcCalls,
          hasLength(1),
          reason: '부모 되돌리기는 R9 한 번 안에서 서버가 한다 (대기열에서 순서가 뒤집히지 않는다)',
        );
      },
    );

    test('§5.11.5 모든 항목이 완료였던 것이 아니면(1개만 완료인 완료 할 일) 부모를 건드리지 않는다', () async {
      await checklist(
        2,
        checked: 1,
        task: {'status': 'completed', 'progress': 50},
      );
      final result = await h.engine.setChecklistItemChecked(
        'i1',
        checked: false,
      );
      expect(result.parentReopened, isFalse);
      expect((await h.localTask('x'))!['status'], 'completed');
    });
  });

  group('§7.1 항목 체크가 서버에서 거절될 때 (R9, A11)', () {
    for (final code in ['LIST_CLOSED', 'IN_TRASH']) {
      test(
        '§7.1 $code: 항목·부모 할 일이 서버 값으로 되돌아가고 대기열이 비며 거절 코드를 실은 안내가 난다',
        () async {
          await checklist(1);
          h.remote.rpcErrors.add(RemoteException(status: 403, message: code));
          await h.engine.setChecklistItemChecked('i1', checked: true);
          expect(
            (await h.localTask('x'))!['status'],
            'completed',
            reason: '거절 전에는 로컬 먼저',
          );
          await settleAll();
          expect((await item('i1'))['is_checked'], false);
          expect((await h.localTask('x'))!['status'], 'open');
          expect((await h.localTask('x'))!['progress'], 0);
          expect(await entries(), isEmpty);
          expect(
            notices.map((n) => (n.kind, n.code, n.table, n.rowId)).toList(),
            [(SyncNoticeKind.saveFailed, code, 'checklist_items', 'i1')],
          );
        },
      );
    }

    test(
      '§8.3 U1 항목을 다른 기기가 먼저 바꿨으면(version 충돌) 서버 값이 이기고 「다른 기기에서 바뀜」 안내',
      () async {
        await checklist(2);
        serverEdit(h, 'checklist_items', 'i1', {'is_checked': true});
        await h.engine.setChecklistItemChecked('i1', checked: true);
        await settleAll();
        expect(notices.map((n) => n.kind), [SyncNoticeKind.changedElsewhere]);
        expect(await entries(), isEmpty);
      },
    );
  });

  group('§5.5 뒤에 보류 중인 쓰기와의 version', () {
    test(
      '§5.5 R9 가 할 일 version 을 올렸어도 뒤에 기다리던 제목 수정이 version 충돌 없이 나간다',
      () async {
        await checklist(2);
        await h.engine.setChecklistItemChecked('i1', checked: true);
        await h.engine.updateTask('x', {'title': '새 제목'});
        await settleAll();
        expect(h.remote.serverTaskById('x')!['title'], '새 제목');
        expect(notices, isEmpty);
        expect(await entries(), isEmpty);
      },
    );
  });
}
