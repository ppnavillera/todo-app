import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';

import '../../support/conflict_steps.dart';
import '../../support/sync_harness.dart';

/// 두 기기 무작위 순서 시험 (00 §8.3). 씨앗이 고정이라 같은 순서가 늘 되풀이된다. 사전 검토(3C Q210 수정 확인)의 도구를 옮긴 것.
///
/// - 남이 쓴 글이 내가 보지 못한 채 덮이면 보관과 안내가 있어야 한다.
/// - 내 마지막 글은 서버에 간 적이 있거나 보관돼 있어야 한다.
/// - 끝나면 대기열이 비고 로컬이 서버와 같아야 한다.
/// - 기기가 하나면(`one`) 안내·보관이 하나도 없고 내 마지막 글이 서버의 글이어야 한다.
///
/// 「앞 저장의 응답이 늦는 사이 당겨오기」는 무작위로는 거의 만들어지지 않아 한 묶음 단계로 둔다 (C1).
/// `reopen` 은 보내기만 막힌 동안 치고, 당겨오고, 앱을 다시 켜고, 모드를 바꾸고, 그 뒤 본문을 더 치는 순서를 몰아서 만든다.
/// 보통 시험에서는 조금만 돌린다. 넓게 볼 때는 `--dart-define=FUZZ_SEEDS=1500`.
const _seeds = int.fromEnvironment('FUZZ_SEEDS', defaultValue: 40);
const _steps = 14;

void main() {
  for (final mode in ['one', 'text', 'items', 'switch', 'reopen']) {
    test('§8.3 무작위 순서 · $mode', () async {
      final bad = <int, String>{};
      for (var seed = 0; seed < _seeds; seed++) {
        String? result;
        try {
          result = await _Run(seed, mode).run();
        } on Object catch (e) {
          result = '예외: $e';
        }
        if (result != null) {
          bad[seed] = result;
        }
      }
      final byKind = <String, int>{};
      for (final v in bad.values) {
        final kind = v.split(':').first;
        byKind[kind] = (byKind[kind] ?? 0) + 1;
      }
      final shortest = bad.entries.toList()
        ..sort((a, c) => a.value.length.compareTo(c.value.length));
      expect(
        bad,
        isEmpty,
        reason:
            '실패 ${bad.length}/$_seeds $byKind\n${[for (final e in shortest.take(4)) 'seed ${e.key}: ${e.value}'].join('\n')}',
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}

class _Run {
  _Run(this.seed, this.mode) : r = Random(seed);

  final int seed;
  final String mode;
  final Random r;
  late final ConflictBed b;

  bool get alone => mode == 'one';
  bool get items => mode == 'items';
  bool get switching => mode == 'switch' || reopen;
  bool get reopen => mode == 'reopen';

  /// 보내기가 막혀 있다 (`reopen`). 당겨오기는 된다.
  var blocked = false;

  final log = <String>[];

  /// 서버의 지금 글 (`행/칸`). 내 수정이 덮은 값을 알아보려고 둔다.
  final server = <String, String>{
    'x/title': '장보기',
    'x/content': '우유',
    'i0/title': '항목 i0',
    'i1/title': '항목 i1',
  };
  final history = <String>{};
  final shown = <String>{};
  final mustHold = <String>{};
  final lastMine = <String, String>{};
  var lose = 0;
  var n = 0;
  var engines = 0;

  /// 걸린 응답을 모두 보낸다.
  void release() {
    b.h.remote.applyThenHangUpdates = 0;
    for (final c in b.h.remote.hung) {
      if (!c.isCompleted) {
        c.complete();
      }
    }
  }

  void other(String table, String id, String field, [String? same]) {
    final text = same ?? '남$id$field${++n}';
    log.add('other $id/$field $text');
    server['$id/$field'] = text;
    if (same != null) {
      history.add(text); // 같은 글은 남의 손으로 서버에 올랐다: 내 글이 없어진 것이 아니다
    }
    b.other(table, id, {field: text});
  }

  /// 같은 로컬 DB 로 앱을 다시 켠다. `ConflictBed.restart` 는 새 ID 를 처음부터 다시 세어 옛 항목 ID 와 겹치므로 쓰지 않는다.
  Future<void> restart() async {
    log.add('restart');
    final old = b.h;
    old.engine.dispose();
    final round = ++engines;
    var made = 0;
    b.h = SyncHarness.create(
      store: old.store,
      remote: old.remote,
      clock: old.clock,
      newId: () => 'r$round-${++made}',
    );
    b.h.engine.notices.listen(b.notices.add);
    release();
    await pumpEventQueue();
  }

  /// 저장 하나. [screen] 은 치던 칸에 보이던 글(없으면 지금 로컬 행의 것).
  Future<String?> save(String field, {String? screen, String? text}) async {
    final row = await b.h.store.getRow('tasks', 'x');
    // 본문 칸은 체크리스트에도 있다 (`reopen`).
    if (row == null ||
        (field == 'content' && !reopen && row['kind'] != 'text')) {
      return null;
    }
    final seen = screen ?? '${row[field] ?? ''}';
    shown.add(seen);
    final mine = text ?? '내$field${++n}';
    lastMine['x/$field'] = mine;
    log.add('save $mine (보던 $seen)');
    await b.h.engine.updateTask(
      'x',
      {field: mine},
      autosave: true,
      seen: {field: seen},
    );
    return mine;
  }

  Future<String?> rename(String item, {String? screen, String? text}) async {
    final row = await b.h.store.getRow('checklist_items', item);
    if (row == null || row['deleted_at'] != null) {
      return null;
    }
    final seen = screen ?? '${row['title']}';
    shown.add(seen);
    final mine = text ?? '내항목${++n}';
    lastMine['$item/title'] = mine;
    log.add('rename $item $mine (보던 $seen)');
    await b.h.engine.renameChecklistItem(item, mine, seen: seen);
    return mine;
  }

  /// 내 저장이 서버에 반영되고 응답이 늦는 사이 다른 기기가 쓰고 내가 당겨온다. 그 뒤 이어서 친다.
  Future<void> lateResponse() async {
    release();
    await pumpEventQueue(times: 30);
    final item = items && r.nextBool() ? 'i${r.nextInt(2)}' : null;
    final field = item != null ? 'title' : (r.nextBool() ? 'title' : 'content');
    b.h.remote.applyThenHangUpdates = 1;
    log.add('[늦은 응답]');
    final mine = item != null ? await rename(item) : await save(field);
    await pumpEventQueue(times: 30);
    if (mine == null || b.h.remote.hung.every((c) => c.isCompleted)) {
      release(); // 앞의 쓰기가 밀려 있거나 오프라인이다: 이번에는 만들지 않는다
      return;
    }
    final table = item != null ? 'checklist_items' : 'tasks';
    final id = item ?? 'x';
    final next = '내${item != null ? '항목' : field}${++n}';
    if (!alone) {
      switch (r.nextInt(4)) {
        case 0 || 1:
          other(table, id, field);
        case 2: // 다른 칸
          other('tasks', 'x', field == 'title' ? 'content' : 'title');
        case 3: // 같은 글
          other(table, id, field, next);
      }
    }
    await b.h.engine.pull();
    Future<void> typeOn() async {
      if (item != null) {
        await rename(item, screen: mine, text: next);
      } else {
        await save(field, screen: mine, text: next);
      }
    }

    switch (r.nextInt(3)) {
      case 0: // 응답 전에 친다
        await typeOn();
        release();
      case 1: // 응답 뒤, 다음 당겨오기 전에 친다
        b.h.remote.fetchErrors.addAll(
          List.filled(4, const RemoteException.network()),
        );
        release();
        await pumpEventQueue(times: 30);
        await typeOn();
        await pumpEventQueue(times: 30);
        b.h.remote.fetchErrors.clear();
      case 2: // 친 것을 보내기 전에 다시 켠다
        await typeOn();
        await restart();
    }
  }

  /// 모드 전환 단추. 화면에 보이던 글은 본 것이다.
  Future<void> switchMode() async {
    final kind = (await b.h.store.getRow('tasks', 'x'))!;
    shown.add('${kind['content']}');
    for (final it in await b.h.store.allRows('checklist_items')) {
      shown.add('${it['title']}');
    }
    if (r.nextInt(4) == 0) {
      b.h.remote.rpcLoseResponses = 1;
    }
    log.add('switch ${kind['kind']} lose=${b.h.remote.rpcLoseResponses}');
    if (kind['kind'] == 'text') {
      await b.h.engine.switchToChecklist('x');
    } else {
      await b.h.engine.switchToText('x');
    }
  }

  void block() {
    b.h.remote.updateErrors.addAll(
      List.filled(30, const RemoteException.network()),
    );
    b.h.remote.rpcErrors.addAll(
      List.filled(30, const RemoteException.network()),
    );
  }

  void unblock() {
    b.h.remote.updateErrors.clear();
    b.h.remote.rpcErrors.clear();
  }

  Future<void> reopenStep() async {
    if (blocked) {
      block(); // 남은 횟수를 채운다
    }
    switch (r.nextInt(12)) {
      case 0 || 1:
        await save('content');
      case 2 || 3:
        other('tasks', 'x', 'content');
      case 4:
        log.add('pull');
        await b.h.engine.pull();
      case 5 || 6:
        await switchMode();
      case 7:
        log.add('보내기 막힘');
        release();
        await pumpEventQueue(times: 12);
        blocked = true;
        block();
      case 8:
        log.add('online');
        blocked = false;
        unblock();
        release();
        await b.online();
      case 9:
        release();
        await pumpEventQueue(times: 30);
        await restart();
      case 10:
        await lateResponse();
      case 11:
        await save('title');
    }
  }

  Future<void> step() async {
    if (reopen) {
      return reopenStep();
    }
    final kind = await b.h.store.getRow('tasks', 'x');
    switch (r.nextInt(14)) {
      case 0 || 1 || 2:
        await save(r.nextBool() ? 'title' : 'content');
      case 3:
        final i = 'i${r.nextInt(2)}';
        final item = await b.h.store.getRow('checklist_items', i);
        if (item != null) {
          log.add('check $i');
          await b.h.engine.setChecklistItemChecked(
            i,
            checked: item['is_checked'] != true,
          );
        }
      case 4:
        log.add('priority');
        await b.h.engine.updateTask('x', {
          'priority': [0, 1, 3, 5][r.nextInt(4)],
        });
      case 5 || 6 when items:
        await rename('i${r.nextInt(2)}');
      case 5 when switching:
        shown.add('${kind!['content']}');
        for (final it in await b.h.store.allRows('checklist_items')) {
          shown.add('${it['title']}');
        }
        if (r.nextBool()) {
          b.h.remote.rpcLoseResponses = 1;
        }
        log.add('switch ${kind['kind']} lose=${b.h.remote.rpcLoseResponses}');
        if (kind['kind'] == 'text') {
          await b.h.engine.switchToChecklist('x');
        } else {
          await b.h.engine.switchToText('x');
        }
      case 5 || 6:
        log.add('status ${kind!['status']}');
        if (kind['status'] == 'open') {
          await b.h.engine.completeTask('x');
        } else {
          await b.h.engine.reopenTask('x');
        }
      case 7:
        log.add('net error');
        b.h.remote.rpcErrors.add(const RemoteException.network());
      case 8:
        if (r.nextBool()) {
          log.add('late response');
          b.h.remote.applyThenHangUpdates = 1;
        } else {
          log.add('lose update');
          lose = 1;
        }
      case 9 when !alone:
        other('tasks', 'x', r.nextBool() ? 'title' : 'content');
      case 10 when items && !alone:
        final i = 'i${r.nextInt(2)}';
        if (r.nextBool()) {
          if (b.h.remote.serverRow('checklist_items', i)!['deleted_at'] ==
              null) {
            other('checklist_items', i, 'title');
          }
        } else {
          log.add('other deletes $i');
          b.other('checklist_items', i, {'deleted_at': b.h.remote.nowText});
        }
      case 10 when !alone:
        other('tasks', 'x', r.nextBool() ? 'title' : 'content');
      case 11:
        log.add('pull');
        await b.h.engine.pull();
      case 12 || 13:
        await lateResponse();
    }
  }

  Future<String?> run() async {
    b = await ConflictBed.start(
      kind: items
          ? 'checklist'
          : switching
          ? 'text'
          : (r.nextBool() ? 'checklist' : 'text'),
    );
    b.h.remote.afterUpdate = (table, row) {
      for (final field in ['title', 'content']) {
        final key = '${row['id']}/$field';
        if (!server.containsKey(key)) {
          continue;
        }
        final now = '${row[field] ?? ''}', old = server[key]!;
        if (now != old) {
          if (old.startsWith('남') && !shown.contains(old)) {
            mustHold.add(old);
          }
          if (row['deleted_at'] == null) {
            history.add(now);
            if (reopen) {
              history.addAll(now.split('\n'));
            }
          }
          server[key] = now;
        }
      }
      if (lose > 0) {
        lose--;
        throw const RemoteException.network('lost');
      }
    };
    if (reopen) {
      // 늘 보내지 못한 글이 있는 채로 시작한다.
      blocked = true;
      block();
      await save('content');
    }
    for (var i = 0; i < _steps; i++) {
      await step();
      if (r.nextBool()) {
        await pumpEventQueue(times: r.nextInt(12));
      }
      if (reopen) {
        continue; // 아래의 저절로 생기는 연결·다시 켜기는 `reopenStep` 이 정한다
      }
      if (r.nextInt(4) == 0) {
        log.add('release');
        release();
      }
      if (r.nextInt(6) == 0) {
        log.add('online');
        release();
        await b.online();
      }
      if (r.nextInt(14) == 0) {
        release();
        await b.h.engine.idle();
        await restart();
      }
    }
    blocked = false;
    unblock();
    b.h.remote.rpcLoseResponses = 0;
    lose = 0;
    release();
    for (var i = 0; i < 4; i++) {
      await b.online();
      release();
    }
    final bad = await judge();
    await b.dispose();
    return bad == null ? null : '$bad\n    ${log.join(' / ')}';
  }

  Future<String?> judge() async {
    final held = <String>{
      for (final e in await b.h.store.queueEntries())
        if (e.status == queueHeld)
          for (final m in (e.payload['held']! as Map).entries)
            if (m.key != 'table' && m.key != 'id') ...'${m.value}'.split('\n'),
    };
    final remote = b.h.remote.serverTaskById('x')!;
    final keep = <String>{
      ...held,
      for (final v in [remote['content'], remote['title']]) ...'$v'.split('\n'),
      for (final i in b.h.remote.tables['checklist_items']!)
        if (i['deleted_at'] == null) '${i['title']}',
    };
    final pending = [
      for (final e in await b.h.store.queueEntries())
        if (e.isPending) e.kind,
    ];
    if (pending.isNotEmpty) {
      return '대기열 남음: $pending';
    }
    for (final t in mustHold) {
      if (!keep.contains(t)) {
        return '남의 글이 안내 없이 덮임: $t';
      }
      if (held.contains(t) && b.kinds.isEmpty) {
        return '남의 글을 보관만 하고 안내 없음: $t';
      }
    }
    for (final t in lastMine.values) {
      if (!keep.contains(t) && !history.contains(t)) {
        return '내 글이 없어짐: $t';
      }
    }
    final local = await b.h.localTask('x');
    for (final f in ['title', 'content', 'status', 'priority', 'kind']) {
      if ('${local![f] ?? ''}' != '${remote[f] ?? ''}') {
        return '로컬과 서버 다름: $f ${local[f]} / ${remote[f]}';
      }
    }
    if (alone) {
      if (held.isNotEmpty) {
        return '거짓 보관: $held';
      }
      if (b.kinds.isNotEmpty) {
        return '거짓 안내: ${b.kinds}';
      }
      for (final e in lastMine.entries) {
        final [id, field] = e.key.split('/');
        final row = id == 'x'
            ? remote
            : b.h.remote.serverRow('checklist_items', id)!;
        if (id == 'x' && field == 'content' && row['kind'] != 'text') {
          continue;
        }
        if (row['deleted_at'] == null && row[field] != e.value) {
          return '내 마지막 글이 짐: ${e.value} server=${row[field]}';
        }
      }
    }
    return null;
  }
}
