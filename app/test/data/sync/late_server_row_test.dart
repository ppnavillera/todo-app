@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/storage_mode.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';
import 'package:todo_app/platform/files/file_picker_port.dart';

import '../../support/fake_ports.dart';
import '../../support/fake_remote.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.2 (Q151, 평가자의 재현 시험에서 옮김). 서버 행을 받은 뒤 로컬에 넣기 전에, 그 행이 다른 곳에서 영구 삭제되고 당겨오기가 그 삭제보다
/// 5초 넘게 뒤인 삭제 기록까지 반영한다. 기대 = 명세대로 지워진 채. 엔진은 하나다.
String at(int s) =>
    '2026-11-10T09:${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}.000000+00:00';

/// 서버가 처리를 **끝낸 뒤** 응답만 붙잡을 수 있는 가짜 원격.
class HoldRemote extends FakeRemote {
  HoldRemote(super.clock) : super(userId: 'user-a');
  String? _key;
  Completer<void> arrived = Completer<void>();
  Completer<void> gate = Completer<void>();
  void hold(String key) {
    _key = key;
    arrived = Completer<void>();
    gate = Completer<void>();
  }

  Future<T> _after<T>(String key, Future<T> Function() call) async {
    Object? error;
    late T value;
    try {
      value = await call();
    } on RemoteException catch (e) {
      error = e;
    }
    if (_key == key) {
      _key = null;
      final g = gate;
      arrived.complete();
      await g.future;
    }
    if (error != null) {
      final failure = error as RemoteException;
      if (noDetails && failure.message == 'VERSION_CONFLICT') {
        throw RemoteException(status: failure.status, message: failure.message);
      }
      throw error;
    }
    return value;
  }

  /// 충돌 응답에 현재 행(details)을 싣지 않는다.
  bool noDetails = false;

  /// 행 읽기에 답하기 전에 하는 일.
  Future<void> Function()? onFetchRow;

  @override
  Future<JsonRow?> fetchRow(String table, String id) =>
      _after('fetchRow:$id', () async {
        await onFetchRow?.call();
        return super.fetchRow(table, id);
      });
  @override
  Future<JsonRow> updateRow(
    String table,
    String id, {
    required int expectedVersion,
    required JsonRow changes,
  }) => _after(
    'updateRow:$id',
    () => super.updateRow(
      table,
      id,
      expectedVersion: expectedVersion,
      changes: changes,
    ),
  );
  @override
  Future<void> trashTasks({
    required List<String> taskIds,
    required Map<String, int> expectedVersions,
  }) => _after(
    'trash',
    () =>
        super.trashTasks(taskIds: taskIds, expectedVersions: expectedVersions),
  );
  @override
  Future<Object?> rpc(String name, JsonRow args) =>
      _after('rpc:$name', () => super.rpc(name, args));
  @override
  Future<void> upsertRows(
    String table,
    List<JsonRow> rows, {
    required String onConflict,
  }) => _after(
    'upsert',
    () => super.upsertRows(table, rows, onConflict: onConflict),
  );
  @override
  Future<void> deleteRow(String table, String id) =>
      _after('deleteRow:$id', () => super.deleteRow(table, id));
}

/// 로컬 읽기 뒤·트랜잭션 앞에서 한 번 멈출 수 있는 저장소.
class HookStore extends DriftLocalStore {
  HookStore(super.db, {super.mode});
  Future<void> Function()? beforeTransaction;
  Future<void> Function()? afterGetRow;
  int _depth = 0;
  Future<void> Function()? _take(bool tx) {
    final f = tx ? beforeTransaction : afterGetRow;
    if (tx) {
      beforeTransaction = null;
    } else {
      afterGetRow = null;
    }
    return f;
  }

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    await _take(true)?.call();
    return super.transaction(() async {
      _depth++;
      try {
        return await action();
      } finally {
        _depth--;
      }
    });
  }

  @override
  Future<JsonRow?> getRow(String table, String id) async {
    final row = await super.getRow(table, id);
    if (_depth == 0) {
      await _take(false)?.call();
    }
    return row;
  }
}

/// 다음 로컬 읽기(`getRow`) 뒤나 다음 트랜잭션 앞 가운데 **먼저 오는 곳에서 한 번만** 멈춘다.
/// 읽기와 쓰기가 한 트랜잭션이면 트랜잭션 앞에서 멈추고(안에서 멈추면 당겨오기가 끼어들지 못해 교착), 아니면 읽은 뒤에 멈춘다.
void pauseOnce(HookStore store, Completer<void> reached, Completer<void> gate) {
  var done = false;
  Future<void> pause() async {
    if (done) {
      return;
    }
    done = true;
    reached.complete();
    await gate.future;
  }

  store
    ..beforeTransaction = pause
    ..afterGetRow = pause;
}

Future<void> release2(SyncHarness h) async {
  await pumpEventQueue(times: 200);
  await h.engine.idle();
  await h.engine.pull();
}

const permanent = RemoteException(status: 422, message: 'LIST_CLOSED');

void main() {
  late SyncHarness h;
  late HoldRemote r;
  late HookStore store;

  Future<void> start({bool memory = false}) async {
    final clock = FakeClock(DateTime.utc(2026, 11, 10, 9));
    r = HoldRemote(clock);
    store = HookStore(
      AppDatabase(NativeDatabase.memory()),
      mode: memory ? LocalStorageMode(inMemory: true) : null,
    );
    h = SyncHarness.create(remote: r, clock: clock, store: store);
    const old = '2026-11-10T08:00:00.000000+00:00';
    r
      ..addList(serverList(id: SyncHarness.inboxId, changedAt: old))
      ..addTask(serverTask(id: 'x', changedAt: old))
      ..addTask(serverTask(id: 'keep', changedAt: old))
      ..addDeletion(
        serverDeletion(
          id: 'd0',
          changedAt: old,
          tableName: 'tasks',
          rowId: 'none',
        ),
      );
    r.tables['plan_limits']!.addAll([
      tableRow(
        'plan_limits',
        'free',
        changedAt: old,
        extra: {'max_uploads_per_day': 99},
      ),
      tableRow('plan_limits', 'pro', changedAt: old),
    ]);
    r.tables['list_groups']!.add(tableRow('list_groups', 'g', changedAt: old));
    r.tables['checklist_items']!.add(
      tableRow(
        'checklist_items',
        'i1',
        changedAt: old,
        extra: {'task_id': 'x'},
      ),
    );
  }

  Future<void> settle() async {
    await h.engine.idle();
    await pumpEventQueue(times: 200);
    await h.engine.idle();
  }

  Future<void> firstPull() async {
    await h.engine.pull();
    await settle();
  }

  /// 다른 기기: [id] 를 영구 삭제하고 29초 뒤 다른 행도 지웠다. 그리고 이 기기의 당겨오기가 둘 다 반영한다.
  Future<void> purgedElsewhere(String table, String id) async {
    r.tables[table]!.removeWhere((row) => row['id'] == id);
    r
      ..addDeletion(
        serverDeletion(
          id: 'd-$id',
          changedAt: at(1),
          tableName: table,
          rowId: id,
        ),
      )
      ..addDeletion(
        serverDeletion(
          id: 'd-z',
          changedAt: at(30),
          tableName: 'tasks',
          rowId: 'z',
        ),
      );
    await h.engine.pull();
    expect(await store.getRow(table, id), isNull, reason: '전제: 당겨오기가 지웠다');
    expect(await store.cursor('deletions'), at(30), reason: '전제: 커서가 지나갔다');
  }

  Future<void> release() async {
    r.gate.complete();
    await settle();
    await h.engine.pull();
    await settle();
  }

  Future<void> expectGone(String table, String id) async => expect(
    await store.getRow(table, id),
    isNull,
    reason: '영구 삭제한 행이 되살아나 다음 당겨오기 뒤에도 남았다',
  );

  tearDown(() => h.dispose());

  group('§8.2-3 Q151 (1) 서버 행을 받은 뒤 늦게 넣기 → 영구 삭제한 행', () {
    test('P2 수정 결과 _applyUpdateResult', () async {
      await start();
      await firstPull();
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      await purgedElsewhere('tasks', 'x');
      await release();
      await expectGone('tasks', 'x');
    });

    test('P2b 체크리스트 전환 뒤 본문 비우기 _sendContentClear', () async {
      await start();
      r.serverRow('tasks', 'x')!['content'] = '한 줄';
      await firstPull();
      r.rpcHandlers['switch_task_to_checklist'] = (_) {
        final row = r.serverRow('tasks', 'x')!
          ..['version'] = 2
          ..['kind'] = 'checklist';
        return {'task': Map<String, Object?>.from(row)};
      };
      r.hold('updateRow:x');
      await h.engine.switchToChecklist('x');
      await r.arrived.future;
      await purgedElsewhere('tasks', 'x');
      await release();
      await expectGone('tasks', 'x');
    });

    test('P3 수정 충돌 _sendUpdate', () async {
      await start();
      await firstPull();
      r.serverRow('tasks', 'x')!
        ..['version'] = 2
        ..['priority'] = 3;
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      await purgedElsewhere('tasks', 'x');
      await release();
      await expectGone('tasks', 'x');
    });

    test('P4 RPC 충돌 _handleRpcConflict (휴지통 보내기)', () async {
      await start();
      await firstPull();
      r.serverRow('tasks', 'x')!['version'] = 2;
      r.hold('trash');
      await h.engine.deleteTask('x');
      await r.arrived.future;
      await purgedElsewhere('tasks', 'x');
      await release();
      await expectGone('tasks', 'x');
    });

    test('P4b RPC 충돌에서 여러 행을 차례로 읽는 동안 (완료 + 하위)', () async {
      await start();
      r.addTask({
        ...serverTask(id: 'c1', changedAt: '2026-11-10T08:00:00.000000+00:00'),
        'parent_id': 'x',
      });
      r.addTask({
        ...serverTask(id: 'c2', changedAt: '2026-11-10T08:00:00.000000+00:00'),
        'parent_id': 'x',
      });
      await firstPull();
      r.serverRow('tasks', 'x')!['version'] = 2;
      r.rpcHandlers['set_task_status'] = (_) => throw RemoteException(
        status: 409,
        message: 'VERSION_CONFLICT',
        details: jsonEncode(r.serverRow('tasks', 'x')),
      );
      r.hold('fetchRow:c2'); // c1 은 이미 읽었다
      await h.engine.completeTask('x');
      await r.arrived.future;
      await purgedElsewhere('tasks', 'c1');
      await release();
      await expectGone('tasks', 'c1');
    });

    test('P5a 되돌리기 _revert: 거절된 수정', () async {
      await start();
      await firstPull();
      r.updateErrors.add(permanent);
      r.hold('fetchRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      await purgedElsewhere('tasks', 'x');
      await release();
      await expectGone('tasks', 'x');
    });

    test('P5b 되돌리기 _revert: 거절된 RPC 의 바뀐 행 (항목 체크)', () async {
      await start();
      r.serverRow('tasks', 'x')!['kind'] = 'checklist';
      await firstPull();
      r.rpcErrors.add(permanent);
      r.hold('fetchRow:i1');
      await h.engine.setChecklistItemChecked('i1', checked: true);
      await r.arrived.future;
      await purgedElsewhere('checklist_items', 'i1');
      await release();
      await expectGone('checklist_items', 'i1');
    });

    test('P5b2 되돌리기 _revert: 거절된 RPC 의 지운 행 (빈 할 일 정리)', () async {
      await start();
      await firstPull();
      r.rpcErrors.add(permanent);
      r.hold('fetchRow:x');
      await h.engine.purgeEmptyTask('x');
      await r.arrived.future;
      await purgedElsewhere('tasks', 'x');
      await release();
      await expectGone('tasks', 'x');
    });

    test('P5c 되돌리기 _revert: 지우기 실패 (메모리 DB 모드, 폴더)', () async {
      await start(memory: true);
      await firstPull();
      r.deleteRowErrors.add(const RemoteException.network());
      r.hold('fetchRow:g');
      await h.engine.deleteListGroup('g');
      await r.arrived.future;
      await purgedElsewhere('list_groups', 'g');
      await release();
      await expectGone('list_groups', 'g');
    });

    test('P6 첨부 올린 뒤 다시 읽은 행', () async {
      await start();
      await firstPull();
      final picker = FakeFilePicker();
      picker.next = picker.file('a.png', size: 4, bytes: Uint8List(4));
      r.hold('fetchRow:task-1'); // 새 첨부 ID
      final done = h.engine.attachFile('keep', picker, PickKind.any);
      await r.arrived.future;
      await purgedElsewhere('attachments', 'task-1');
      r.gate.complete();
      await done;
      await settle();
      await h.engine.pull();
      await settle();
      await expectGone('attachments', 'task-1');
      expect(
        await h.engine.taskAttachmentCount('keep'),
        0,
        reason: '지워진 첨부가 한도에 계속 잡힌다',
      );
    });

    test('P7 (대조) RPC 결과는 로컬 행이 있을 때만 version 을 올린다', () async {
      await start();
      await firstPull();
      r.rpcHandlers['set_task_status'] = (_) => {
        'task': {'id': 'x', 'version': 2},
      };
      r.hold('rpc:set_task_status');
      await h.engine.completeTask('x');
      await r.arrived.future;
      await purgedElsewhere('tasks', 'x');
      await release();
      await expectGone('tasks', 'x');
    });
  });

  group('§8.2-3 Q151 (2) 로컬에서 읽어 둔 행을 나중에 다시 넣기 → 영구 삭제한 행', () {
    for (final (name, act) in <(String, Future<void> Function())>[
      ('L1 목록 지우기 deleteList', () => h.engine.deleteList('l2')),
      ('L2 태그 이름 바꾸기 renameTag', () => h.engine.renameTag('home', 'work')),
      ('L3 태그 지우기 deleteTag', () => h.engine.deleteTag('home')),
    ]) {
      test(name, () async {
        await start();
        const old = '2026-11-10T08:00:00.000000+00:00';
        r.addList(
          serverList(id: 'l2', changedAt: old, isInbox: false, name: '둘'),
        );
        r.tables['tags']!.add(
          tableRow('tags', 'tg', changedAt: old, extra: {'name': 'home'}),
        );
        r.serverRow('tasks', 'x')!
          ..['list_id'] = 'l2'
          ..['tags'] = ['home'];
        await firstPull();
        for (final n in ['delete_list', 'rename_tag', 'delete_tag']) {
          r.rpcHandlers[n] = (_) => null;
        }
        final reached = Completer<void>();
        final gate = Completer<void>();
        store.beforeTransaction = () {
          reached.complete();
          return gate.future;
        };
        final running = act();
        await reached.future;
        await purgedElsewhere('tasks', 'x');
        gate.complete();
        await running;
        await settle();
        await h.engine.pull();
        await settle();
        await expectGone('tasks', 'x');
      });
    }

    test('L4 되돌리기 _revert: 서버에 닿지 못해 고치기 전 값으로 (메모리 DB 모드)', () async {
      await start(memory: true);
      await firstPull();
      r.updateErrors.add(const RemoteException.network());
      r.fetchRowErrors.add(const RemoteException.network());
      r.hold('fetchRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      final reached = Completer<void>();
      final gate = Completer<void>();
      pauseOnce(store, reached, gate);
      r.gate.complete();
      await reached.future;
      await purgedElsewhere('tasks', 'x');
      gate.complete();
      await settle();
      await h.engine.pull();
      await settle();
      await expectGone('tasks', 'x');
    });
  });

  group('§8.2-3 Q151 (2) 로컬에서 읽어 둔 행을 나중에 다시 넣기 → 영구 삭제한 행', () {
    test('L5 되돌리기 _revert: 정렬 옛 값 (메모리 DB 모드)', () async {
      await start(memory: true);
      r.tables['sort_orders']!.add(
        tableRow(
          'sort_orders',
          'so',
          changedAt: '2026-11-10T08:00:00.000000+00:00',
          extra: {'view_key': 'v', 'task_id': 'keep', 'sort_order': 1.0},
        ),
      );
      await firstPull();
      r.upsertErrors.add(const RemoteException.network());
      r.hold('upsert');
      await h.engine.saveSortOrders('v', {'keep': 9});
      await r.arrived.future;
      final reached = Completer<void>();
      final gate = Completer<void>();
      pauseOnce(store, reached, gate);
      r.gate.complete();
      await reached.future;
      await purgedElsewhere('sort_orders', 'so');
      gate.complete();
      await settle();
      await h.engine.pull();
      await settle();
      await expectGone('sort_orders', 'so');
    });
  });

  group('§8.2-3 Q151 (3) 내가 지웠고 아직 보내지 않은 삭제를 다시 보는가', () {
    Future<void> sendAll() async {
      for (var i = 0; i < 3; i++) {
        await h.engine.flush(force: true);
        await settle();
        await h.engine.pull();
        await settle();
      }
      expect(await store.queueEntries(), isEmpty, reason: '전제: 다 보냈다');
    }

    test('D3z 끝 상태: 고치고 응답 전에 휴지통 (= H3)', () async {
      await start();
      await firstPull();
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      await h.engine.deleteTask('x');
      r.gate.complete();
      await settle();
      await sendAll();
      expect(
        r.serverRow('tasks', 'x')!['deleted_at'],
        isNotNull,
        reason: '끝나고도 삭제가 풀림',
      );
    });

    test('§8.3 D4z 끝 상태: 휴지통 대기 중 다른 기기가 고침 (충돌이면 삭제가 취소된다)', () async {
      await start();
      await firstPull();
      r.trashErrors.add(const RemoteException.network());
      await h.engine.deleteTask('x');
      await settle();
      r.serverRow('tasks', 'x')!
        ..['version'] = 2
        ..['changed_at'] = at(1);
      await sendAll();
      expect(
        r.serverRow('tasks', 'x')!['deleted_at'],
        isNull,
        reason: '충돌이면 삭제가 취소된다 (00 §8.3)',
      );
      expect((await store.getRow('tasks', 'x'))!['deleted_at'], isNull);
    });

    test('D1 수정 결과: 폴더 지우기(delete_row)가 대기 중', () async {
      await start();
      await firstPull();
      r.hold('updateRow:g');
      await h.engine.renameListGroup('g', '새');
      await r.arrived.future;
      await h.engine.deleteListGroup('g');
      final first = r.gate;
      r.hold('deleteRow:g');
      first.complete();
      await r.arrived.future;
      final during = await store.getRow('list_groups', 'g');
      r.gate.complete();
      r.addDeletion(
        serverDeletion(
          id: 'd-g',
          changedAt: at(1),
          tableName: 'list_groups',
          rowId: 'g',
        ),
      );
      await settle();
      await h.engine.pull();
      expect(await store.getRow('list_groups', 'g'), isNull, reason: '끝나고도 남음');
      expect(during, isNull, reason: '보내는 동안 되살아남');
    });

    test('D2 수정 충돌: 영구 삭제(R6)가 대기 중', () async {
      await start();
      await firstPull();
      r.serverRow('tasks', 'x')!
        ..['version'] = 2
        ..['priority'] = 3;
      r.rpcHandlers['purge_tasks'] = (_) => null;
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      await h.engine.purgeEmptyTask('x');
      final first = r.gate;
      r.hold('rpc:purge_tasks');
      first.complete();
      await r.arrived.future;
      final during = await store.getRow('tasks', 'x');
      r.gate.complete();
      await settle();
      expect(during, isNull, reason: '보내는 동안 되살아남');
    });

    test('D3 수정 결과: 휴지통 보내기가 대기 중', () async {
      await start();
      await firstPull();
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      await h.engine.deleteTask('x');
      final first = r.gate;
      r.hold('trash');
      first.complete();
      await r.arrived.future;
      final during = await store.getRow('tasks', 'x');
      r.gate.complete();
      await settle();
      await h.engine.pull();
      expect(during!['deleted_at'], isNotNull, reason: '보내는 동안 목록에 다시 보임');
      expect(
        (await store.getRow('tasks', 'x'))!['deleted_at'],
        isNotNull,
        reason: '끝나고도 삭제가 풀림',
      );
    });

    test('D4 당겨오기: 휴지통 보내기가 대기 중(오프라인)이고 다른 기기가 제목을 바꿈', () async {
      await start();
      await firstPull();
      r.trashErrors.add(const RemoteException.network());
      await h.engine.deleteTask('x');
      await settle();
      r.serverRow('tasks', 'x')!
        ..['version'] = 2
        ..['title'] = '남이 바꿈'
        ..['changed_at'] = at(1);
      await h.engine.pull();
      expect((await store.getRow('tasks', 'x'))!['deleted_at'], isNotNull);
    });

    test('D5 당겨오기: 폴더 지우기가 대기 중(오프라인)이고 다른 기기가 이름을 바꿈', () async {
      await start();
      await firstPull();
      r.deleteRowErrors.add(const RemoteException.network());
      await h.engine.deleteListGroup('g');
      await settle();
      r.serverRow('list_groups', 'g')!
        ..['version'] = 2
        ..['name'] = '남이 바꿈'
        ..['changed_at'] = at(1);
      await h.engine.pull();
      expect(await store.getRow('list_groups', 'g'), isNull);
    });
  });

  group(
    '§8.2-3 Q151 (3) 내가 지웠고 아직 보내지 않은 삭제를 다시 보는가 (다른 기기 없음, 그 표에서 가장 최근에 바뀐 행 = 겹침 안)',
    () {
      test('D5b 당겨오기: 폴더 지우기 대기 중 (폴더 가운데 가장 최근에 바뀐 것, 한 시간 전)', () async {
        await start();
        await firstPull();
        r.deleteRowErrors.add(const RemoteException.network());
        await h.engine.deleteListGroup('g');
        await settle();
        expect(
          await store.getRow('list_groups', 'g'),
          isNull,
          reason: '전제: 로컬에서 지웠다',
        );
        await h.engine.pull();
        expect(
          await store.getRow('list_groups', 'g'),
          isNull,
          reason: '보내기 전 당겨오기에 되살아남',
        );
      });

      test('D8 당겨오기: 목록 지우기 대기 중', () async {
        await start();
        r.addList(
          serverList(
            id: 'l2',
            changedAt: '2026-11-10T08:00:01.000000+00:00',
            isInbox: false,
            name: '둘',
          ),
        );
        await firstPull();
        r.rpcErrors.add(const RemoteException.network());
        await h.engine.deleteList('l2');
        await settle();
        expect(
          await store.getRow('lists', 'l2'),
          isNull,
          reason: '전제: 로컬에서 지웠다',
        );
        await h.engine.pull();
        expect(
          await store.getRow('lists', 'l2'),
          isNull,
          reason: '보내기 전 당겨오기에 되살아남',
        );
      });

      test('D9 당겨오기: 고정 해제(put_pins) 대기 중', () async {
        await start();
        r.tables['pins']!.add(
          tableRow(
            'pins',
            'p1',
            changedAt: at(0),
            extra: {'type': 'list', 'ref_id': 'l9', 'position': 1},
          ),
        );
        await firstPull();
        r.rpcErrors.add(const RemoteException.network());
        await h.engine.savePins([]);
        await settle();
        expect(
          await store.getRow('pins', 'p1'),
          isNull,
          reason: '전제: 로컬에서 지웠다',
        );
        await h.engine.pull();
        expect(
          await store.getRow('pins', 'p1'),
          isNull,
          reason: '보내기 전 당겨오기에 되살아남',
        );
      });

      test('D10 자연 키 교체: 태그를 지우고 같은 이름으로 다시 만든 뒤, 지우기를 보내기 전 당겨오기', () async {
        await start();
        r.tables['tags']!.add(
          tableRow('tags', 'tg', changedAt: at(0), extra: {'name': 'home'}),
        );
        r.rpcHandlers['delete_tag'] = (_) {
          r.tables['tags']!.removeWhere((t) => t['id'] == 'tg');
          r.addDeletion(
            serverDeletion(
              id: 'd-tg',
              changedAt: at(1),
              tableName: 'tags',
              rowId: 'tg',
            ),
          );
          return null;
        };
        await firstPull();
        r.rpcErrors.add(const RemoteException.network());
        await h.engine.deleteTag('home');
        await settle();
        final fresh = await h.engine.createRow('tags', {'name': 'home'});
        await settle();
        expect(
          await store.getRow('tags', fresh),
          isNotNull,
          reason: '전제: 새 태그가 있다',
        );
        await h.engine.pull();
        await settle();
        for (var i = 0; i < 3; i++) {
          await h.engine.flush(force: true);
          await settle();
          await h.engine.pull();
          await settle();
        }
        expect(await store.queueEntries(), isEmpty, reason: '전제: 다 보냈다');
        expect(
          [for (final t in await store.allRows('tags')) t['id']],
          [fresh],
          reason: '새로 만든 태그가 사라졌거나 옛 태그로 바뀜',
        );
      });

      test('D6 당겨오기: 태그 지우기 대기 중', () async {
        await start();
        r.tables['tags']!.add(
          tableRow('tags', 'tg', changedAt: at(0), extra: {'name': 'home'}),
        );
        await firstPull();
        r.rpcErrors.add(const RemoteException.network());
        await h.engine.deleteTag('home');
        await settle();
        expect(
          await store.getRow('tags', 'tg'),
          isNull,
          reason: '전제: 로컬에서 지웠다',
        );
        await h.engine.pull();
        expect(
          await store.getRow('tags', 'tg'),
          isNull,
          reason: '보내기 전 당겨오기에 되살아남',
        );
      });
    },
  );

  group('§8.2-3 대조: 순서가 겹치지 않으면', () {
    test('C1 응답을 넣은 뒤 삭제와 당겨오기', () async {
      await start();
      await firstPull();
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      r.gate.complete();
      await settle();
      await purgedElsewhere('tasks', 'x');
      await h.engine.pull();
      await expectGone('tasks', 'x');
    });

    test('C3 태그를 지우고 같은 이름으로 다시 만듦, 보내기 전 당겨오기 없음', () async {
      await start();
      r.tables['tags']!.add(
        tableRow('tags', 'tg', changedAt: at(0), extra: {'name': 'home'}),
      );
      r.rpcHandlers['delete_tag'] = (_) {
        r.tables['tags']!.removeWhere((t) => t['id'] == 'tg');
        r.addDeletion(
          serverDeletion(
            id: 'd-tg',
            changedAt: at(1),
            tableName: 'tags',
            rowId: 'tg',
          ),
        );
        return null;
      };
      await firstPull();
      r.rpcErrors.add(const RemoteException.network());
      await h.engine.deleteTag('home');
      await settle();
      final fresh = await h.engine.createRow('tags', {'name': 'home'});
      await settle();
      expect(
        await store.getRow('tags', fresh),
        isNotNull,
        reason: '전제: 새 태그가 있다',
      );
      for (var i = 0; i < 3; i++) {
        await h.engine.flush(force: true);
        await settle();
        await h.engine.pull();
        await settle();
      }
      expect(await store.queueEntries(), isEmpty, reason: '전제: 다 보냈다');
      expect(
        [for (final t in await store.allRows('tags')) t['id']],
        [fresh],
        reason: '새로 만든 태그가 사라졌거나 옛 태그로 바뀜',
      );
    });

    test('C2 뒤따른 삭제 기록이 5초 안이면 다음 당겨오기가 지운다', () async {
      await start();
      await firstPull();
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      r.tables['tasks']!.removeWhere((row) => row['id'] == 'x');
      r
        ..addDeletion(
          serverDeletion(
            id: 'd-x',
            changedAt: at(1),
            tableName: 'tasks',
            rowId: 'x',
          ),
        )
        ..addDeletion(
          serverDeletion(
            id: 'd-z',
            changedAt: at(4),
            tableName: 'tasks',
            rowId: 'z',
          ),
        );
      await h.engine.pull();
      expect(await store.getRow('tasks', 'x'), isNull);
      r.gate.complete();
      await h.engine.idle();
      await release2(h);
      await expectGone('tasks', 'x');
    });
  });

  group('§8.2-3 Q151 (4) 받은 옛 행이 그사이 당겨온 새 행을 덮는가', () {
    /// 다른 기기가 x 를 v5 로 바꾸고 29초 뒤 다른 할 일도 바꿨다. 당겨오기가 둘 다 반영한다.
    Future<void> newerElsewhere() async {
      r.serverRow('tasks', 'x')!
        ..['version'] = 5
        ..['priority'] = 5
        ..['changed_at'] = at(1);
      r.serverRow('tasks', 'keep')!
        ..['version'] = 2
        ..['changed_at'] = at(30);
      await h.engine.pull();
      expect(await store.cursor('tasks'), at(30));
    }

    test('V1 수정 결과', () async {
      await start();
      await firstPull();
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      await newerElsewhere();
      await release();
      expect((await store.getRow('tasks', 'x'))!['priority'], 5);
    });

    test('V2 되돌리기', () async {
      await start();
      await firstPull();
      r.updateErrors.add(permanent);
      r.hold('fetchRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      await newerElsewhere();
      await release();
      expect((await store.getRow('tasks', 'x'))!['priority'], 5);
      expect(
        (await store.getRow('tasks', 'x'))!['title'],
        r.serverRow('tasks', 'x')!['title'],
        reason: '거절된 제목이 남았다',
      );
    });

    test('V3 RPC 충돌', () async {
      await start();
      await firstPull();
      r.serverRow('tasks', 'x')!['version'] = 2;
      r.hold('trash');
      await h.engine.deleteTask('x');
      await r.arrived.future;
      await newerElsewhere();
      await release();
      expect((await store.getRow('tasks', 'x'))!['priority'], 5);
      expect(
        (await store.getRow('tasks', 'x'))!['deleted_at'],
        isNull,
        reason: '서버에 살아 있는 할 일이 로컬에서 숨었다',
      );
    });
  });

  group('§8.2 Q151 다시 읽기의 상한', () {
    var moving = true;

    /// 행을 읽을 때마다 삭제 기록 커서가 옮겨 간다 (다른 당겨오기가 계속 반영하는 흉내).
    void keepMovingCursor() {
      var n = 0;
      r.onFetchRow = () async {
        if (moving) {
          await store.setCursor('deletions', at(100 + n++));
        }
      };
    }

    int fetched(String id) => r.rowFetches.where((f) => f.id == id).length;

    test('§8.2 되돌리기: 상한까지 다시 읽고 항목을 남긴 채 재시도를 예약한다', () async {
      moving = true;
      await start();
      await firstPull();
      keepMovingCursor();
      r.rpcErrors.add(permanent);
      await h.engine.purgeEmptyTask('x');
      await settle();
      expect(fetched('x'), pullStaleRetryMax + 1);
      expect(await store.getRow('tasks', 'x'), isNull);
      expect((await store.queueEntries()).single.isPending, isTrue);
      expect(h.scheduler.pendingCount, greaterThan(0));
      moving = false;
      r.rpcErrors.add(permanent);
      await h.engine.flush(force: true);
      await settle();
      expect(await store.getRow('tasks', 'x'), isNotNull, reason: '멈추면 되돌린다');
      expect(await store.queueEntries(), isEmpty);
    });

    test('§8.2 수정 결과: 상한을 넘으면 항목을 남기고 다음에 다시 보낸다', () async {
      moving = true;
      await start();
      await firstPull();
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      await store.deleteRow('tasks', 'x');
      await store.setCursor('deletions', at(99));
      keepMovingCursor();
      r.gate.complete();
      await settle();
      expect(fetched('x'), pullStaleRetryMax);
      expect(await store.getRow('tasks', 'x'), isNull, reason: '낡은 것은 넣지 않는다');
      expect((await store.queueEntries()).single.isPending, isTrue);
      expect(await store.watchSyncError().first, isNull);
      moving = false;
      await h.engine.flush(force: true);
      await settle();
      expect(await store.queueEntries(), isEmpty);
    });
  });

  group('§8.3 Q151 수정 결과를 넣는 사이', () {
    /// 수정 응답을 받은 뒤, 로컬에 넣는 도중의 [at] 지점에서 한 번 [meanwhile] 을 한다. 그 지점이 없으면(넣기가 한 번에 끝나면) 뒤에 한다.
    Future<void> during(Future<void> Function() meanwhile) async {
      r.hold('updateRow:x');
      await h.engine.updateTask('x', {'title': '새'});
      await r.arrived.future;
      final reached = Completer<void>();
      final gate = Completer<void>();
      var done = false;
      // 첫 트랜잭션 뒤의, 트랜잭션 밖 행 읽기 직후.
      store.beforeTransaction = () async {
        store.afterGetRow = () async {
          done = true;
          reached.complete();
          await gate.future;
        };
      };
      r.gate.complete();
      await Future.any([reached.future, h.engine.idle()]);
      await meanwhile();
      if (done) {
        gate.complete();
      }
      store
        ..beforeTransaction = null
        ..afterGetRow = null;
      await h.engine.idle();
      await pumpEventQueue(times: 200);
      await h.engine.idle();
    }

    test('§8.2 그 사이 당겨오기가 넣은 더 새 행은 늦은 수정 결과가 덮지 않는다', () async {
      await start();
      await firstPull();
      await during(() async {
        r.serverRow('tasks', 'x')!
          ..['title'] = '남'
          ..['version'] = 3
          ..['changed_at'] = at(20);
        // 커서가 겹침 시간 밖으로 지나가 다음 당겨오기가 x 를 다시 받지 않는다.
        r.serverRow('tasks', 'keep')!
          ..['version'] = 2
          ..['changed_at'] = at(60);
        await h.engine.pull();
      });
      expect((await store.getRow('tasks', 'x'))!['title'], '남');
      expect((await store.getRow('tasks', 'x'))!['version'], 3);
    });

    test('§8.3 그 사이에 지우면 삭제가 취소되지 않는다', () async {
      await start();
      await firstPull();
      await during(() => h.engine.deleteTask('x'));
      await h.engine.flush(force: true);
      await h.engine.idle();
      expect(r.serverRow('tasks', 'x')!['deleted_at'], isNotNull);
      expect((await store.getRow('tasks', 'x'))!['deleted_at'], isNotNull);
    });
  });

  group('§8.3 Q151 충돌 뒤 다시 보낼 때의 base', () {
    for (final noDetails in [false, true]) {
      test(
        '§8.3 서버에서 빈 필드를 고치는데 다른 필드의 충돌이 두 번 나도 내 값이 남는다 (details ${noDetails ? '없음' : '있음'})',
        () async {
          await start();
          await firstPull();
          final notices = <SyncNotice>[];
          h.engine.notices.listen(notices.add);
          final row = r.serverRow('tasks', 'x')!;
          row
            ..['title'] = '남1'
            ..['version'] = 2;
          r
            ..noDetails = noDetails
            ..hold('updateRow:x');
          await h.engine.updateTask('x', {'due_local': '2026-11-20T00:00:00'});
          await r.arrived.future;
          if (noDetails) {
            // 행을 따로 읽는 길: 읽은 뒤에 다른 기기가 또 고친다.
            final first = r.gate;
            r.hold('fetchRow:x');
            first.complete();
            await r.arrived.future;
          }
          row
            ..['priority'] = 3
            ..['version'] = 3;
          r.gate.complete();
          await h.engine.idle();
          await pumpEventQueue(times: 200);
          await h.engine.idle();
          expect(
            r.serverRow('tasks', 'x')!['due_local'],
            '2026-11-20T00:00:00',
          );
          expect(
            (await store.getRow('tasks', 'x'))!['due_local'],
            '2026-11-20T00:00:00',
          );
          expect(notices, isEmpty);
        },
      );
    }
  });
}
