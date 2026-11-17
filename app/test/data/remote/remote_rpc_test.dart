@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/remote/rpc_calls.dart';

import '../../support/fake_http.dart';

/// 모든 인자를 채운 R1~R15 호출 (R12 는 둘). 인자 이름이 마이그레이션과 같은지 대조하는 데 쓴다.
final List<RpcCall> _full = [
  Rpc.setTaskStatus(
    taskId: 't1',
    expectedVersion: 3,
    newStatus: 'completed',
    completedAt: '2026-11-17T01:00:00Z',
    completedChildIds: ['c1'],
    repeatResult: {'completedInstance': {'id': 'copy-1'}},
    targetKind: 'task',
  ),
  Rpc.catchUpTaskRepeat(
    taskId: 't1',
    expectedVersion: 3,
    action: 'complete_all',
    occurrenceDate: '2026-11-17',
    processedCount: 2,
    repeatResult: {'x': 1},
  ),
  Rpc.applyRepeatScope(taskId: 't1', expectedVersion: 3, scope: 'this', op: 'delete', repeatResult: {'x': 1}),
  Rpc.trashTasks(taskIds: ['t1'], expectedVersions: {'t1': 3}),
  Rpc.restoreTasks(taskIds: ['t1'], expectedVersions: {'t1': 3}),
  Rpc.purgeTasks(taskIds: ['t1'], emptyTrash: true, emptyTaskOnly: true, skipTrash: true),
  Rpc.deleteList(listId: 'l1', expectedVersion: 2),
  Rpc.bulkTasks(taskIds: ['t1'], op: 'priority', value: 3, repeatResults: {'t1': {}}),
  Rpc.setChecklistItemChecked(
    itemId: 'i1',
    expectedVersion: 1,
    isChecked: true,
    progress: 100,
    taskStatus: 'completed',
    repeatResult: {'x': 1},
  ),
  Rpc.switchTaskToChecklist(taskId: 't1', expectedVersion: 3, items: [
    {'title': 'a'},
  ]),
  Rpc.saveFocusRecord(
    id: 'f1',
    type: 'pomodoro',
    startAt: '2026-11-17T01:00:00Z',
    endAt: '2026-11-17T01:25:00Z',
    pausedMs: 0,
    adjustMs: 0,
    note: '메모',
    segments: [
      {'start_at': 'a', 'end_at': 'b'},
    ],
    discarded: false,
    tz: 'Asia/Seoul',
  ),
  Rpc.renameTag(name: 'a', newName: 'b'),
  Rpc.deleteTag(name: 'a'),
  Rpc.putPins(items: [
    {'type': 'list', 'ref_id': 'l1'},
  ]),
  Rpc.searchParentCandidates(q: '장', excludeId: 't1', limit: 10),
  Rpc.setPlan(newPlan: 'pro'),
];

/// 마이그레이션에서 `create or replace function public.<이름>(` 의 인자 이름을 읽는다. 나중 파일이 앞 파일을 덮어쓴다.
Map<String, List<String>> _latestFunctionParams() {
  final dir = Directory('../supabase/migrations');
  final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.sql')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final result = <String, List<String>>{};
  final header = RegExp(r'create or replace function public\.(\w+)\s*\(([^)]*)\)', multiLine: true, dotAll: true);
  for (final file in files) {
    final text = file.readAsStringSync();
    for (final m in header.allMatches(text)) {
      final params = RegExp(r'\bp_\w+').allMatches(m.group(2)!).map((p) => p.group(0)!).toList();
      result[m.group(1)!] = params;
    }
  }
  return result;
}

void main() {
  group('00 §5.2 R1~R15 함수 이름·인자 이름이 마이그레이션의 최신 정의와 같다 (A19)', () {
    final latest = _latestFunctionParams();

    test('00 §5.2 마이그레이션에서 읽은 R 함수 16개(R12 는 둘)가 rpcParameters 의 이름·인자와 같다', () {
      expect(rpcParameters.length, 16);
      for (final entry in rpcParameters.entries) {
        expect(latest[entry.key], isNotNull, reason: '${entry.key} 선언을 마이그레이션에서 못 찾음');
        expect(entry.value, latest[entry.key], reason: entry.key);
      }
    });

    test('00 §5.2 모든 인자를 채운 호출의 인자 이름 집합이 선언과 같다 (오타·누락 없음)', () {
      expect(_full.length, 16);
      expect({for (final c in _full) c.name}, rpcParameters.keys.toSet());
      for (final call in _full) {
        expect(call.args.keys.toSet(), rpcParameters[call.name]!.toSet(), reason: call.name);
      }
    });

    test('00 §5.2 값이 없는 인자는 보내지 않는다 (서버 기본값)', () {
      expect(Rpc.setTaskStatus(taskId: 't', expectedVersion: 1, newStatus: 'completed').args.keys.toSet(),
          {'p_task_id', 'p_expected_version', 'p_new_status', 'p_target_kind'});
      expect(Rpc.deleteList(listId: 'l').args, {'p_list_id': 'l'});
      expect(Rpc.trashTasks(taskIds: ['a']).args, {'p_task_ids': ['a']});
    });
  });

  group('00 §5.2 §7 R1~R15 요청 모양: POST /rest/v1/rpc/<이름> 본문 키', () {
    for (final call in _full) {
      test('00 §5.2 ${call.name}: POST /rest/v1/rpc/${call.name}, 본문 키가 인자 이름이다', () async {
        final backend = FakeBackend((_) => FakeResponse.json(200, {'ok': true}));
        addTearDown(backend.dispose);
        final result = await backend.remote.rpc(call.name, call.args);
        expect(backend.requests, hasLength(1));
        expect(backend.last.method, 'POST');
        expect(backend.last.path, '/rest/v1/rpc/${call.name}');
        expect(backend.last.bodyKeys, rpcParameters[call.name]!.toSet());
        expect(result, {'ok': true});
      });
    }

    test('00 §5.1 반복 R1: 본문 p_repeat_result.completedInstance.id 가 넘긴 완료 사본 ID 그대로다 (서버 멱등 키 경로)', () async {
      final backend = FakeBackend((_) => FakeResponse.json(200, {}));
      addTearDown(backend.dispose);
      final call = Rpc.setTaskStatus(
        taskId: 't1',
        expectedVersion: 3,
        newStatus: 'completed',
        repeatResult: {
          'completedInstance': {'id': 'copy-1'},
        },
      );
      await backend.remote.rpc(call.name, call.args);
      final body = backend.last.json! as Map;
      expect(((body['p_repeat_result'] as Map)['completedInstance'] as Map)['id'], 'copy-1');
    });

    test('00 §5.1 마이그레이션의 R1 멱등 검사 경로가 completedInstance.id 이다 (본문 키 경로 대조)', () {
      final text = File('../supabase/migrations/20261109120013_r1_next_none_completed_at.sql').readAsStringSync();
      expect(text.contains("'completedInstance'") && text.contains("'id'"), isTrue);
    });

    test('00 §7 서버 오류(PT409 + details)는 RemoteException 으로 상태·코드 문자열·details 를 담는다', () async {
      final backend = FakeBackend((_) => FakeResponse.json(409, {
            'code': 'PT409',
            'message': 'VERSION_CONFLICT',
            'details': '{"id":"t1","version":7}',
            'hint': null,
          }));
      addTearDown(backend.dispose);
      final call = Rpc.trashTasks(taskIds: ['t1'], expectedVersions: {'t1': 1});
      final error = await backend.remote.rpc(call.name, call.args).then<RemoteException?>((_) => null, onError: (Object e) => e as RemoteException);
      expect([error!.status, error.message, error.details], [409, 'VERSION_CONFLICT', '{"id":"t1","version":7}']);
    });
  });
}
