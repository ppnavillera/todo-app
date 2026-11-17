@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/table_keys.dart';
import 'package:todo_app/data/remote/rpc_calls.dart';
import 'package:todo_app/data/remote/supabase_remote.dart';

import '../../support/fake_http.dart';

/// 00 §7 표의 한 줄. [scope] 는 계약 「00 §7 줄 대응표」의 「이번 범위」: `함`·`해당 없음`(클라이언트가 로컬에서 거름)·`미룸`.
/// [calls] 는 줄에 대응하는 호출 하나마다 (호출, 기대 메서드, 기대 경로 접두) — 가짜 HTTP 로 요청 모양을 단정한다.
class _Line {
  _Line(this.spec, this.scope, [this.calls = const []]);

  final String spec;
  final String scope;
  final List<_Call> calls;
}

class _Call {
  _Call(this.label, this.run, this.method, this.path, {this.query = const {}});

  final String label;
  final Future<Object?> Function(SupabaseRemote r) run;
  final String method;
  final String path;
  final Map<String, String> query;
}

_Call _rpc(RpcCall c) => _Call(c.name, (r) => r.rpc(c.name, c.args), 'POST', '/rest/v1/rpc/${c.name}');
_Call _read(String table) => _Call('fetchChanges($table)', (r) => r.fetchChanges(table, limit: 5), 'GET', '/rest/v1/$table');
_Call _insert(String table) =>
    _Call('insertRow($table)', (r) => r.insertRow(table, {'id': 'x'}), 'POST', '/rest/v1/$table', query: {'on_conflict': 'id'});
_Call _patch(String table, [String label = 'updateRow']) => _Call(
      '$label($table)',
      (r) => r.updateRow(table, 'x', expectedVersion: 2, changes: {'name': 'n'}),
      'PATCH',
      '/rest/v1/$table',
      query: {'id': 'eq.x', 'version': 'eq.2'},
    );

/// 00 §7 표를 줄 단위로 옮겼다 (39줄). 순서는 00 §7 표와 같다.
final List<_Line> _lines = [
  _Line('POST /auth/*', '함', []), // 로그인·세션 갱신·오류 대응만 (아래 인증 테스트). 가입·재설정·로그아웃 호출은 미룸(4단계 F1)
  _Line('GET /me', '함', [
    _Call('fetchProfile', (r) => r.fetchProfile(), 'GET', '/rest/v1/profiles'),
    _read('entitlements'),
  ]),
  _Line('PATCH /me {plan}', '함', [_rpc(Rpc.setPlan(newPlan: 'pro'))]),
  _Line('DELETE /me', '함', [_Call('deleteAccount', (r) => r.deleteAccount(), 'POST', '/functions/v1/delete-account')]),
  _Line('GET /me/limits', '함', [_read('plan_limits')]),
  _Line('GET/PATCH /settings', '함', [_read('user_settings'), _patch('user_settings')]),
  _Line('GET/POST/PATCH /lists', '함', [_read('lists'), _insert('lists'), _patch('lists')]),
  _Line('DELETE /lists/{id}', '함', [_rpc(Rpc.deleteList(listId: 'l1', expectedVersion: 1))]),
  _Line('/list-groups 전부', '함', [
    _read('list_groups'),
    _insert('list_groups'),
    _patch('list_groups'),
    _Call('deleteRow(list_groups)', (r) => r.deleteRow('list_groups', 'g1'), 'DELETE', '/rest/v1/list_groups', query: {'id': 'eq.g1'}),
  ]),
  _Line('GET/POST /tags', '함', [_read('tags'), _insert('tags')]),
  _Line('PATCH/DELETE /tags/{name}', '함', [_rpc(Rpc.renameTag(name: 'a', newName: 'b')), _rpc(Rpc.deleteTag(name: 'a'))]),
  _Line('GET /pins · PUT /pins', '함', [_read('pins'), _rpc(Rpc.putPins(items: []))]),
  _Line('GET /tasks', '함', [_read('tasks'), _read('sort_orders'), _read('lists')]),
  _Line('GET /tasks/search', '함', [_rpc(Rpc.searchParentCandidates(q: '장'))]),
  _Line('POST /tasks', '함', [_Call('insertTask', (r) => r.insertTask({'id': 'x'}), 'POST', '/rest/v1/tasks', query: {'on_conflict': 'id'})]),
  _Line('GET /tasks/{id}', '함', [_Call('fetchRow(tasks)', (r) => r.fetchRow('tasks', 'x'), 'GET', '/rest/v1/tasks', query: {'id': 'eq.x'})]),
  _Line('PATCH /tasks/{id}', '함', [
    _patch('tasks'),
    _rpc(Rpc.applyRepeatScope(taskId: 't', expectedVersion: 1, scope: 'all', op: 'update')),
    _rpc(Rpc.switchTaskToChecklist(taskId: 't', expectedVersion: 1, items: [])),
  ]),
  _Line('DELETE /tasks/{id}', '함', [
    _rpc(Rpc.trashTasks(taskIds: ['t'])),
    _rpc(Rpc.purgeTasks(taskIds: ['t'])),
    _rpc(Rpc.applyRepeatScope(taskId: 't', expectedVersion: 1, scope: 'this', op: 'delete')),
  ]),
  _Line('POST /tasks/{id}/status', '함', [_rpc(Rpc.setTaskStatus(taskId: 't', expectedVersion: 1, newStatus: 'completed'))]),
  _Line('POST /tasks/{id}/repeat/catch-up', '함', [_rpc(Rpc.catchUpTaskRepeat(taskId: 't', expectedVersion: 1, action: 'skip_all'))]),
  _Line('POST /tasks/bulk', '함', [_rpc(Rpc.bulkTasks(taskIds: ['t'], op: 'delete'))]),
  _Line('GET /tasks/completed · abandoned', '해당 없음'), // fetchChanges('tasks') 가 거르지 않고 받은 로컬 행에서 클라이언트가 거른다
  _Line('PUT /sort-orders/{viewKey}', '함', [
    _Call(
      'upsertRows(sort_orders)',
      (r) => r.upsertRows('sort_orders', [
        {'view_key': 'v', 'task_id': 't', 'sort_order': 1.0},
      ], onConflict: 'user_id,view_key,task_id'),
      'POST',
      '/rest/v1/sort_orders',
      query: {'on_conflict': 'user_id,view_key,task_id'},
    ),
  ]),
  _Line('GET/POST /tasks/{id}/items', '함', [_read('checklist_items'), _insert('checklist_items')]),
  _Line('PATCH /checklist-items/{id}', '함', [
    _patch('checklist_items'),
    _rpc(Rpc.setChecklistItemChecked(itemId: 'i', expectedVersion: 1, isChecked: true)),
  ]),
  _Line('DELETE /checklist-items/{id}', '함', [_patch('checklist_items', 'updateRow(deleted_at)')]),
  _Line('POST /tasks/{id}/attachments', '함', [_read('attachments'), _insert('attachments')]), // 행 쓰기까지. 저장소 올리기·서명 주소는 미룸
  _Line('DELETE /attachments/{id}', '함', [_patch('attachments', 'updateRow(deleted_at)')]),
  _Line('GET /trash', '해당 없음'),
  _Line('POST /trash/restore', '함', [_rpc(Rpc.restoreTasks(taskIds: ['t']))]),
  _Line('POST /trash/purge · DELETE /trash', '함', [_rpc(Rpc.purgeTasks(emptyTrash: true))]), // 호출까지. 저장소 파일 지우기는 미룸
  _Line('GET /calendar/items', '해당 없음'),
  _Line('GET /calendar/agenda', '해당 없음'),
  _Line('PUT /focus-records/{id}', '함', [
    _rpc(Rpc.saveFocusRecord(id: 'f', type: 'pomodoro', startAt: 'a', endAt: 'b')),
  ]),
  _Line('GET /focus-records', '함', [_read('focus_records'), _read('focus_segments')]),
  _Line('PATCH/DELETE /focus-records/{id}', '함', [_patch('focus_records'), _patch('focus_records', 'updateRow(deleted_at)')]),
  _Line('GET /focus/summary', '해당 없음'),
  _Line('GET /changes', '함', [for (final t in pulledTables) _read(t)]),
  _Line('§7.12 알림 전달', '해당 없음'),
];

void main() {
  group('00 §7 표 줄 단위 대응 (A17)', () {
    test('00 §7 표 39줄을 모두 옮겼고 이번 범위 「함」 줄은 33줄, 「해당 없음」은 6줄이다', () {
      expect(_lines.length, 39);
      expect(_lines.where((l) => l.scope == '함').length, 33);
      expect(_lines.where((l) => l.scope == '해당 없음').length, 6);
      expect(_lines.where((l) => l.scope == '미룸').length, 0, reason: '줄 전체를 미루는 것은 없다 (줄 안의 일부 호출만 미룸)');
    });

    var ran = 0;
    for (final line in _lines.where((l) => l.scope == '함' && l.calls.isNotEmpty)) {
      for (final call in line.calls) {
        test('00 §7 ${line.spec}: ${call.label} → ${call.method} ${call.path}', () async {
          final backend = FakeBackend((_) => FakeResponse.json(200, [
                {'id': 'x', 'version': 3},
              ]));
          addTearDown(backend.dispose);
          await call.run(backend.remote);
          ran++;
          final r = backend.requests.first;
          expect(r.method, call.method);
          expect(r.path, call.path);
          for (final q in call.query.entries) {
            expect(r.query[q.key], q.value, reason: '쿼리 ${q.key}');
          }
        });
      }
    }

    test('00 §7 「함」 줄 중 호출이 있는 줄은 32줄이고(인증 줄은 SDK 오류 대응으로 따로 시험) 돈 호출은 줄에 적은 호출 수와 같다', () {
      final withCalls = _lines.where((l) => l.scope == '함' && l.calls.isNotEmpty);
      expect(withCalls.length, 32);
      expect(ran, withCalls.fold<int>(0, (n, l) => n + l.calls.length));
    });
  });

  group('00 §7 GET /changes: 읽기 14개 테이블', () {
    test('00 §8.2 당겨오는 테이블 14개(deletions 포함)를 각각 읽는다', () async {
      final backend = FakeBackend();
      addTearDown(backend.dispose);
      for (final t in pulledTables) {
        await backend.remote.fetchChanges(t, limit: 1);
      }
      expect(backend.requests.map((r) => r.path.split('/').last).toList(), pulledTables);
    });

    test('00 §7 fetchChanges 는 행을 거르지 않는다: 완료·포기·삭제 표시 조건이 요청에 없다 (해석 2)', () async {
      final backend = FakeBackend();
      addTearDown(backend.dispose);
      await backend.remote.fetchChanges('tasks', limit: 5);
      expect(backend.last.query.keys.toSet().difference({'select', 'order', 'limit'}), isEmpty);
    });
  });
}
