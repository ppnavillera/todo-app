import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import 'rows.dart';
import 'sync_harness.dart';

/// 두 기기 충돌 시험의 공통 준비: 할 일 `x`(「장보기」, 본문 「우유」)와 체크 항목 `i0`·`i1` 을 당겨온 상태 (00 §8.3).
class ConflictBed {
  ConflictBed._(this.h);

  static const String at = '2026-11-10T08:30:00.000000+00:00';

  SyncHarness h;
  final List<SyncNotice> notices = [];

  static Future<ConflictBed> start({
    String kind = 'checklist',
    String content = '우유',
  }) async {
    final bed = ConflictBed._(SyncHarness.create());
    final h = bed.h;
    await h.seedInbox();
    h.remote.installChecklistRpcs();
    h.remote.installSetTaskStatus();
    h.remote.addTask({
      ...serverTask(id: 'x', changedAt: at, title: '장보기'),
      'content': content,
      'kind': kind,
      'progress': 0,
    });
    if (kind == 'checklist') {
      for (final i in ['i0', 'i1']) {
        h.remote.tables['checklist_items']!.add(
          tableRow(
            'checklist_items',
            i,
            changedAt: at,
            extra: {'task_id': 'x', 'title': '항목 $i'},
          ),
        );
      }
    }
    await h.engine.pull();
    await h.engine.idle();
    h.engine.notices.listen(bed.notices.add);
    return bed;
  }

  /// 다른 기기가 서버의 행을 고친다.
  void other(String table, String id, Map<String, Object?> fields) {
    h.clock.advance(const Duration(seconds: 1));
    final row = h.remote.serverRow(table, id)!;
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  /// 보관한 글 가운데 [field] 의 것.
  Future<List<Object?>> held(String field) async => [
    for (final e in await h.store.queueEntries())
      if (e.status == queueHeld &&
          (e.payload['held']! as Map).containsKey(field))
        (e.payload['held']! as Map)[field],
  ];

  /// 다시 연결됐다: 대기열을 보내고 당겨온다.
  Future<void> online() async {
    h.clock.advance(const Duration(minutes: 5));
    await h.engine.flush(force: true);
    await h.engine.idle();
    await h.engine.pull();
    await h.engine.idle();
  }

  /// 첫 RPC 를 네트워크 오류로 막아 뒤 쓰기를 쌓는다.
  void offlineOnce() => h.remote.rpcErrors.add(const RemoteException.network());

  /// [name] 의 첫 호출은 서버에 반영되고 응답만 잃는다.
  void loseFirstResponse(String name) {
    final handler = h.remote.rpcHandlers[name]!;
    var lost = true;
    h.remote.rpcHandlers[name] = (args) {
      final result = handler(args);
      if (lost) {
        lost = false;
        throw const RemoteException.network('response lost');
      }
      return result;
    };
  }

  /// 같은 로컬 DB 로 앱을 다시 켠다.
  void restart() {
    final store = h.store;
    h.engine.dispose();
    h = SyncHarness.create(store: store, remote: h.remote, clock: h.clock);
    notices.clear();
    h.engine.notices.listen(notices.add);
  }

  Object? serverValue(String table, String id, String field) =>
      h.remote.serverRow(table, id)![field];

  List<SyncNoticeKind> get kinds => [for (final n in notices) n.kind];

  Future<void> dispose() => h.dispose();
}
