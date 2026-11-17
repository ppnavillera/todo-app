@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/error_mapping.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/fake_http.dart';

/// 00 §5.3 일반 쓰기의 요청 모양과 0행 구분 (A18, Q59·Q60). 가짜 HTTP 로 요청만 본다 — 실제 서버를 부르지 않는다.
void main() {
  late FakeBackend backend;

  tearDown(() => backend.dispose());

  group('00 §5.3 §2.1 일반 넣기', () {
    test('00 §5.3 같은 ID 무시: POST /rest/v1/tasks?on_conflict=id + Prefer resolution=ignore-duplicates, 본문에 user_id 없음', () async {
      backend = FakeBackend();
      await backend.remote.insertRow('tasks', {'id': 't1', 'list_id': 'l1', 'title': '제목', 'status': 'open'});
      final r = backend.last;
      expect(r.method, 'POST');
      expect(r.path, '/rest/v1/tasks');
      expect(r.query['on_conflict'], 'id');
      expect(r.prefer, contains('resolution=ignore-duplicates'));
      expect(r.bodyKeys, {'id', 'list_id', 'title', 'status'});
      expect(r.bodyKeys.contains('user_id'), isFalse);
    });

    test('00 §5.3 insertTask 는 tasks 일반 넣기와 같은 모양이다 (1T 호출 유지)', () async {
      backend = FakeBackend();
      await backend.remote.insertTask({'id': 't1', 'list_id': 'l1', 'title': 'x', 'status': 'open'});
      expect(backend.last.path, '/rest/v1/tasks');
      expect(backend.last.query['on_conflict'], 'id');
    });
  });

  group('00 §5.3 version 조건 수정', () {
    test('00 §5.3 PATCH …?id=eq.<id>&version=eq.<기대> + Prefer return=representation, 본문에 version·changed_at 없음', () async {
      backend = FakeBackend((_) => FakeResponse.json(200, [
            {'id': 't1', 'version': 4, 'title': '새 제목'},
          ]));
      final row = await backend.remote.updateRow(
        'tasks',
        't1',
        expectedVersion: 3,
        changes: {'title': '새 제목', 'version': 99, 'changed_at': 'x', 'id': 'zzz', 'user_id': 'u'},
      );
      final r = backend.last;
      expect(r.method, 'PATCH');
      expect(r.path, '/rest/v1/tasks');
      expect(r.query['id'], 'eq.t1');
      expect(r.query['version'], 'eq.3');
      expect(r.prefer, contains('return=representation'));
      expect(r.bodyKeys, {'title'}, reason: '서버 트리거가 version·changed_at 을 올린다');
      expect(row['version'], 4, reason: '서버가 돌려준 행(T7 보정 결과 포함)을 그대로 돌려준다');
      expect(backend.requests, hasLength(1));
    });

    test('00 §5.3 §7 Q60 0행이 바뀌고 같은 ID 가 보이면 VERSION_CONFLICT 이고 details 에 서버 행이 들어 있다', () async {
      backend = FakeBackend((r) => r.method == 'PATCH'
          ? const FakeResponse(200)
          : FakeResponse.json(200, [
              {'id': 't1', 'version': 5, 'title': '서버 제목'},
            ]));
      final error = await backend.remote.updateRow('tasks', 't1', expectedVersion: 3, changes: {'title': 'x'}).then<RemoteException?>((_) => null, onError: (Object e) => e as RemoteException);
      expect(error, isNotNull);
      expect(error!.status, 409);
      expect(error.message, 'VERSION_CONFLICT');
      expect(serverRowOf(error), {'id': 't1', 'version': 5, 'title': '서버 제목'});
      expect(backend.requests.map((r) => r.method), ['PATCH', 'GET']);
      expect(backend.last.query['id'], 'eq.t1');
    });

    test('00 §7 Q60 0행이 바뀌고 재조회도 안 보이면(없거나 남의 행, RLS) NOT_FOUND', () async {
      backend = FakeBackend((_) => const FakeResponse(200));
      final error = await backend.remote.updateRow('tasks', 'other', expectedVersion: 1, changes: {'title': 'x'}).then<RemoteException?>((_) => null, onError: (Object e) => e as RemoteException);
      expect(error!.status, 404);
      expect(error.message, 'NOT_FOUND');
    });

    test('00 §5.3 서버가 PT409 로 거절하면 상태 409·코드 문자열·details 가 RemoteException 에 담긴다', () async {
      backend = FakeBackend((_) => FakeResponse.json(409, {'code': 'PT409', 'message': 'VERSION_CONFLICT', 'details': '{"id":"t1","version":9}', 'hint': null}));
      final error = await backend.remote.trashTasks(taskIds: ['t1'], expectedVersions: {'t1': 1}).then<RemoteException?>((_) => null, onError: (Object e) => e as RemoteException);
      expect(error!.status, 409);
      expect(error.message, 'VERSION_CONFLICT');
      expect(error.code, 'PT409');
      expect(serverRowOf(error)!['version'], 9);
    });

    test('Q59 유일 제약 위반(23505)은 상태 409 이고 §7.1 코드가 아니라 코드 문자열 없음이며 code 가 남는다', () async {
      backend = FakeBackend((_) => FakeResponse.json(409, {'code': '23505', 'message': 'duplicate key value violates unique constraint "tags_user_lower_name"', 'details': 'Key exists.', 'hint': null}));
      final error = await backend.remote.insertRow('tags', {'id': 'x', 'name': 'Work'}).then<RemoteException?>((_) => null, onError: (Object e) => e as RemoteException);
      expect(error!.status, 409);
      expect(error.code, uniqueViolationCode);
      expect(errorCodeOf(error), isNull);
    });

    test('00 §7 네트워크가 끊기면 isNetwork 인 RemoteException 이다', () async {
      backend = FakeBackend((_) => throw StateError('socket'));
      final error = await backend.remote.fetchRow('tasks', 'x').then<RemoteException?>((_) => null, onError: (Object e) => e as RemoteException);
      expect(error!.isNetwork, isTrue);
    });
  });

  group('00 §5.3 수동 정렬 저장(sort_orders 여러 행 upsert, Q59)', () {
    test('00 §5.3 여러 행이 요청 한 번으로 나가고 on_conflict=user_id,view_key,task_id + merge-duplicates, 본문에 id 없음', () async {
      backend = FakeBackend();
      await backend.remote.upsertRows(
        'sort_orders',
        [
          {'id': 'client-1', 'view_key': 'inbox', 'task_id': 'a', 'sort_order': 1.0},
          {'id': 'client-2', 'view_key': 'inbox', 'task_id': 'b', 'sort_order': 2.0},
          {'view_key': 'inbox', 'task_id': 'c', 'sort_order': 3.0},
        ],
        onConflict: 'user_id,view_key,task_id',
      );
      expect(backend.requests, hasLength(1), reason: '한 요청은 원자적');
      final r = backend.last;
      expect(r.method, 'POST');
      expect(r.path, '/rest/v1/sort_orders');
      expect(r.query['on_conflict'], 'user_id,view_key,task_id');
      expect(r.prefer, contains('resolution=merge-duplicates'));
      expect(r.bodyKeys, {'view_key', 'task_id', 'sort_order'});
      expect((r.json as List).length, 3);
    });
  });

  group('00 §7 변경분 읽기의 요청 모양', () {
    test('00 §8.2 changed_at 조건과 (changed_at, 키) 이어 읽기, 정렬, 최대 행 수', () async {
      backend = FakeBackend();
      await backend.remote.fetchChanges(
        'tasks',
        changedAfter: '2026-11-10T09:00:00.000000Z',
        afterChangedAt: '2026-11-10T09:00:05.000000Z',
        afterId: 'abc',
        limit: 500,
      );
      final r = backend.last;
      expect(r.method, 'GET');
      expect(r.path, '/rest/v1/tasks');
      expect(r.query['changed_at'], 'gt.2026-11-10T09:00:00.000000Z');
      expect(r.query['or'], contains('id.gt.abc'));
      expect(r.query['order'], 'changed_at.asc.nullslast,id.asc.nullslast');
      expect(r.query['limit'], '500');
    });

    test('Q59 plan_limits 는 키가 plan 이라 정렬·이어 읽기가 plan 을 쓴다', () async {
      backend = FakeBackend();
      await backend.remote.fetchChanges('plan_limits', afterChangedAt: '2026-11-10T09:00:05.000000Z', afterId: 'free', limit: 2);
      final r = backend.last;
      expect(r.path, '/rest/v1/plan_limits');
      expect(r.query['order'], 'changed_at.asc.nullslast,plan.asc.nullslast');
      expect(r.query['or'], contains('plan.gt.free'));
    });

    test('00 §7 행 하나 읽기(fetchRow): GET …?id=eq.<id>, 없으면 null', () async {
      backend = FakeBackend();
      expect(await backend.remote.fetchRow('tasks', 't1'), isNull);
      expect(backend.last.query['id'], 'eq.t1');
      backend.http.handler = (_) => FakeResponse.json(200, [
            {'id': 't1', 'version': 2},
          ]);
      expect((await backend.remote.fetchRow('tasks', 't1'))!['version'], 2);
    });
  });
}
