import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/schedule/schedule_save.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/detail_engine.dart';
import '../../support/rows.dart';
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
///
/// `plan`·`plan-one` 은 날짜·반복·알림·완료·건너뛰기·하위 할 일이다 (`x` > `c` > `g`, `g` 는 체크리스트):
/// - 끝나면 대기열이 비고 모든 할 일·항목이 로컬과 서버에서 같아야 한다.
/// - 내가 보지 못한 남의 일정(시작·마감·반복)은 덮지 않는다. 남의 제목을 덮었으면 그 할 일의 안내가 있어야 한다. 알림은
///   필드 단위로 나중 값이 이긴다 (00 §8.3).
/// - 내 기기가 반복인 것을 받은 할 일은 그 뒤의 쓰기가 닫지 않는다. 내가 뒤에 켠 반복은 빼고 본다.
/// - 같은 행의 쓰기가 겹치도록 조작의 3분의 2 는 한 할 일에 몬다. 끊김(대기열에 쌓임)과 늦은 응답(수정·RPC)을 함께 만든다.
/// - 내가 마지막으로 고친 제목·일정은 서버에 들어간 적이 있거나, 보관됐거나, 그 할 일의 안내가 있어야 한다.
/// - 기기가 하나면 반복 할 일이 다음 회차 없이 닫히지 않고 (§5.9.7), RPC 응답을 잃은 적이 없으면 안내가 없다. 잃은 뒤의 안내는
///   허용한다: 항목 체크(R9)는 목표 상태 판정이 없고, 가짜 서버는 되돌리기가 조상을 열지 않는다.
/// - 보호를 넓게 볼 때는 `--plain-name plan --dart-define=FUZZ_SEEDS=1200`.
const _seeds = int.fromEnvironment('FUZZ_SEEDS', defaultValue: 40);
const _steps = 14;
const _planSteps = 16;

void main() {
  setUpAll(ensureTimeZoneDatabase);

  for (final mode in [
    'one',
    'text',
    'items',
    'switch',
    'reopen',
    'plan-one',
    'plan',
  ]) {
    test('§8.3·§5.9 무작위 순서 · $mode', () async {
      final bad = <int, String>{};
      for (var seed = 0; seed < _seeds; seed++) {
        String? result;
        try {
          result = mode.startsWith('plan')
              ? await _PlanRun(seed, alone: mode == 'plan-one').run()
              : await _Run(seed, mode).run();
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
            '실패 ${bad.length}/$_seeds $byKind\n${[for (final e in shortest.take(int.fromEnvironment('FUZZ_SHOW', defaultValue: 4))) 'seed ${e.key}: ${e.value}'].join('\n')}',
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

/// 일정·완료·건너뛰기·하위 할 일의 무작위 순서.
class _PlanRun {
  _PlanRun(this.seed, {required this.alone}) : r = Random(seed);

  static const ids = ['x', 'c', 'g'];
  static const items = ['gi1', 'gi2'];

  /// 남의 값을 덮었는지 보는 열.
  static const watched = [
    'title',
    'status',
    'start_local',
    'due_local',
    'repeat_rule',
    'reminders',
  ];
  static const daily = 'RRULE:FREQ=DAILY;INTERVAL=1';

  final int seed;
  final bool alone;
  final Random r;
  late SyncHarness h;
  final notices = <SyncNotice>[];
  final log = <String>[];

  /// 남이 마지막으로 쓴 값 (`id/열` → 값). 내 쓰기가 덮으면 빠진다.
  final others = <String, String>{};

  /// 내 화면에 한 번이라도 보인 값 (`id/열/값`).
  final shown = <String>{};
  final overwritten = <String>[];
  final overwrittenSchedule = <String>[];
  final closedSeries = <String>[];

  /// 내 기기가 반복인 것을 이미 받은 할 일. 그 뒤에 보내는 닫기는 빼야 한다.
  final knownRepeating = <String>{};
  final closedKnownSeries = <String>[];

  /// 내가 마지막으로 고친 제목·일정 (`id/열` → 값)과 서버에 한 번이라도 들어간 값 (`id/열/값`).
  final mine = <String, String>{};
  final reached = <String>{};

  static String minute(Object? value) {
    final text = '${value ?? ''}';
    return text.length > 16 ? text.substring(0, 16) : text;
  }

  void noteReached() {
    for (final id in ids) {
      reached.add('$id/title/${server(id)['title']}');
      reached.add('$id/start_local/${minute(server(id)['start_local'])}');
    }
  }

  var n = 0;
  var engines = 0;
  var lose = 0;
  var lostRpc = false;

  /// 끊긴 동안에는 모든 쓰기가 실패해 대기열에 쌓인다.
  var offline = false;

  void goOffline() {
    log.add('offline');
    offline = true;
    for (final id in [...ids, ...items]) {
      h.remote.rejectUpdateFor[id] = const RemoteException.network();
    }
  }

  void reconnect() {
    offline = false;
    release();
    h.remote.rejectUpdateFor.clear();
  }

  static String text(Object? value) =>
      value is List ? value.join(',') : '${value ?? ''}';

  Map<String, Object?> server(String id) => h.remote.serverTaskById(id)!;

  Future<void> start() async {
    h = await detailEngineHarness();
    h.remote.installRepeatScope();
    for (final (id, parent) in [('x', null), ('c', 'x'), ('g', 'c')]) {
      h.remote.addTask({
        ...serverTask(id: id, changedAt: ConflictBed.at, title: id),
        'content': '',
        'kind': id == 'g' ? 'checklist' : 'text',
        'parent_id': parent,
        'status': 'open',
        'completed_at': null,
        'progress': 0,
        'start_local': null,
        'due_local': null,
        'is_all_day': false,
        'repeat_rule': null,
        'reminders': <String>[],
        'ex_dates': <String>[],
      });
    }
    await h.engine.pull();
    await h.engine.idle();
    await addServerItem(h, 'gi1', 'g', order: 1);
    await addServerItem(h, 'gi2', 'g', order: 2);
    h.engine.notices.listen(notices.add);
    // 내 쓰기가 서버에 들어갈 때마다 앞뒤를 견준다.
    var before = snapshot();
    for (final name in [...h.remote.rpcHandlers.keys]) {
      final handler = h.remote.rpcHandlers[name]!;
      h.remote.rpcHandlers[name] = (args) {
        if (offline) {
          throw const RemoteException.network();
        }
        final was = snapshot();
        final result = handler(args);
        compare(was, '$name ${args['p_task_id'] ?? args['p_item_id']}');
        before = snapshot();
        return result;
      };
    }
    h.remote.afterUpdate = (table, row) {
      compare(before, 'update ${row['id']}');
      before = snapshot();
      if (lose > 0) {
        lose--;
        throw const RemoteException.network('lost');
      }
    };
    _refresh = () => before = snapshot();
  }

  late void Function() _refresh;

  Map<String, String> snapshot() => {
    for (final id in ids)
      for (final field in watched) '$id/$field': text(server(id)[field]),
  };

  void compare(Map<String, String> before, String by) {
    noteReached();
    final now = snapshot();
    for (final MapEntry(:key, :value) in before.entries) {
      if (now[key] == value) {
        continue;
      }
      final [id, field] = key.split('/');
      if (others[key] == value && !shown.contains('$key/$value')) {
        // 함께 닫기(하위)와 마지막 항목 체크의 닫기는 서버가 version 을 보지 않는다 (§5.5, R9).
        if (const ['start_local', 'due_local', 'repeat_rule'].contains(field)) {
          // 일정 묶음은 못 본 남의 값을 안내와 함께라도 덮지 않는다 (00 §8.3, A20).
          overwrittenSchedule.add('$key $value → ${now[key]} ($by)');
        } else if (field == 'title' ||
            (field == 'status' && value == 'abandoned')) {
          // 못 본 남의 포기를 덮었으면 그 할 일의 안내가 있어야 한다 (00 §8.3, Q225).
          // 알림은 필드 단위로 나중 값이 이긴다 (00 §8.3).
          overwritten.add('$key $value → ${now[key]} ($by)');
        }
      }
      others.remove(key);
      if (field == 'status' &&
          now[key] != 'open' &&
          text(server(id)['repeat_rule']).isNotEmpty) {
        closedSeries.add('$id ($by)');
        if (knownRepeating.contains(id)) {
          closedKnownSeries.add('$id ($by)');
        }
      }
    }
  }

  Future<void> see() async {
    // 보낼 것이 남은 할 일의 로컬 반복은 내가 켠 것일 수 있다.
    final waiting = {for (final e in await h.store.queueEntries()) ...e.rowIds};
    for (final id in ids) {
      final row = (await h.localTask(id))!;
      for (final field in watched) {
        shown.add('$id/$field/${text(row[field])}');
      }
      if (!waiting.contains(id) &&
          text(row['repeat_rule']).isNotEmpty &&
          text(server(id)['repeat_rule']).isNotEmpty) {
        knownRepeating.add(id);
      }
    }
  }

  /// 다른 기기가 [id] 를 고친다.
  void other(String id, Map<String, Object?> fields) {
    h.clock.advance(const Duration(seconds: 1));
    final row = server(id);
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
    for (final field in watched) {
      if (fields.containsKey(field)) {
        others['$id/$field'] = text(row[field]);
      }
    }
    log.add('other $id $fields');
    if (fields.containsKey('repeat_rule')) {
      knownRepeating.remove(id);
    }
    _refresh();
  }

  /// 다른 할 일이 바뀌어 당겨오기 커서가 지나간다.
  Future<void> moveCursor() async {
    h.clock.advance(const Duration(minutes: 10));
    final dummy = h.remote.serverTaskById('zz');
    if (dummy == null) {
      h.remote.addTask({
        ...serverTask(id: 'zz', changedAt: h.remote.nowText, title: '다른 것'),
        'status': 'open',
      });
    } else {
      dummy
        ..['version'] = (dummy['version']! as int) + 1
        ..['changed_at'] = h.remote.nowText;
    }
    log.add('cursor');
    await h.engine.pull();
  }

  Future<void> schedule(String id) async {
    final row = (await h.localTask(id))!;
    // 고치기 시작할 때의 값은 화면에 보인 것이다.
    for (final field in watched) {
      shown.add('$id/$field/${text(row[field])}');
    }
    var draft = scheduleDraftFromRow(row);
    final today = DateTime.utc(2026, 11, 10);
    final day = DateTime.utc(2026, 11, 11 + r.nextInt(8));
    switch (r.nextInt(5)) {
      case 0 || 1:
        draft = draft.withDate(
          DateSpec(
            start: r.nextBool() ? day : day.add(const Duration(hours: 9)),
            isAllDay: false,
          ),
        );
      case 2:
        draft = draft.withRepeat(daily, 'preset', today: today);
      case 3:
        draft = draft.withRepeat(null, null, today: today);
      case 4:
        draft = ScheduleDraft();
    }
    log.add('schedule $id ${draft.date.start}');
    final before = minute(row['start_local']);
    await h.engine.saveSchedule(
      id,
      seen: row,
      draft: draft,
      appZoneName: 'Asia/Seoul',
      deviceZone: tz.getLocation('Asia/Seoul'),
    );
    final saved = minute((await h.localTask(id))!['start_local']);
    if (saved != before && saved.isNotEmpty) {
      mine['$id/start_local'] = saved;
    }
  }

  Future<void> restart() async {
    log.add('restart');
    final old = h;
    old.engine.dispose();
    final round = ++engines;
    var made = 0;
    h = SyncHarness.create(
      store: old.store,
      remote: old.remote,
      clock: old.clock,
      newId: () => 'r$round-${++made}',
    );
    h.engine.notices.listen(notices.add);
    release();
    await pumpEventQueue();
  }

  void release() {
    h.remote.applyThenHangUpdates = 0;
    h.remote.applyThenHangRpcs = 0;
    for (final c in h.remote.hung) {
      if (!c.isCompleted) {
        c.complete();
      }
    }
  }

  Future<void> online() async {
    h.clock.advance(const Duration(minutes: 5));
    await h.engine.flush(force: true);
    await h.engine.idle();
    await h.engine.pull();
    await h.engine.idle();
  }

  /// 조작이 한 할 일에 몰려야 같은 행의 쓰기가 겹친다.
  late final focus = ids[r.nextInt(3)];

  /// 무작위 낱개 조작으로는 드문 순서를 한 묶음으로 만든다: RPC 는 들어갔는데 응답이 늦고, 남의 변경을 당겨온 뒤 내가
  /// 고치고, 남이 또 고친 다음에 응답이 온다.
  Future<void> lateRpc(String id) async {
    final row = (await h.localTask(id))!;
    release();
    await h.engine.idle();
    h.remote.applyThenHangRpcs = 1;
    var target = id;
    if (text(row['repeat_rule']).isNotEmpty && r.nextBool()) {
      log.add('late skip $id');
      mine.remove('$id/start_local');
      await h.engine.skipRepeat(
        id,
        seen: row,
        deviceZone: tz.getLocation('Asia/Seoul'),
      );
    } else {
      // 닫힌 하위의 되돌리기가 아니라 부모 완료의 응답을 늦춘다.
      target = ids[ids.indexOf(id) + r.nextInt(ids.length - ids.indexOf(id))];
      final open = row['status'] == 'open';
      log.add('late ${open ? 'complete' : 'reopen'} $id');
      await (open ? h.engine.completeTask(id) : h.engine.reopenTask(id));
    }
    await pumpEventQueue();
    void theirs() => other(
      target,
      r.nextBool()
          ? {'title': '남${++n}'}
          : {
              'start_local': '2026-11-${20 + r.nextInt(8)}T00:00:00',
              'due_local': null,
              'is_all_day': true,
            },
    );
    if (!alone && r.nextBool()) {
      theirs();
    }
    h.clock.advance(const Duration(seconds: 1));
    await h.engine.pull();
    await see();
    if (r.nextBool()) {
      final typed = '내${++n}';
      log.add('title $target $typed');
      mine['$target/title'] = typed;
      final seen = (await h.localTask(target))!['title'];
      await h.engine.updateTask(
        target,
        {'title': typed},
        seen: {'title': seen},
      );
    } else {
      await schedule(target);
    }
    await pumpEventQueue();
    if (!alone && r.nextBool()) {
      theirs();
    }
    release();
    await pumpEventQueue();
  }

  Future<void> step() async {
    final id = r.nextInt(3) == 0 ? ids[r.nextInt(3)] : focus;
    final row = (await h.localTask(id))!;
    await see();
    switch (r.nextInt(25)) {
      case 23 || 24 when !offline:
        await lateRpc(id);
      case 21 || 22:
        // RPC 는 들어갔는데 응답이 늦다: 그 사이의 당겨오기·내 저장·남의 변경이 응답보다 먼저다.
        log.add('slow rpc');
        h.remote.applyThenHangRpcs = 1;
      case 18 || 19:
        // 서버는 반영했는데 응답이 늦다: 그 사이의 내 조작과 남의 변경이 응답 뒤에 처리된다.
        log.add('slow update');
        h.remote.applyThenHangUpdates = 1;
      case 20:
        log.add('response');
        release();
      case 0 || 1:
        await schedule(id);
      case 2:
        log.add('skip $id');
        mine.remove('$id/start_local'); // 건너뛰기가 내 날짜를 옮긴다
        await h.engine.skipRepeat(
          id,
          seen: row,
          deviceZone: tz.getLocation('Asia/Seoul'),
        );
      case 3 || 4:
        if (row['status'] == 'open') {
          log.add('complete $id');
          await h.engine.completeTask(id);
        } else {
          log.add('reopen $id');
          await h.engine.reopenTask(id);
        }
      case 5:
        final item = items[r.nextInt(2)];
        final now = (await h.store.getRow('checklist_items', item))!;
        log.add('check $item ${now['is_checked'] != true}');
        await h.engine.setChecklistItemChecked(
          item,
          checked: now['is_checked'] != true,
        );
      case 6:
        final value = r.nextBool() ? <String>[] : ['TRIGGER:-PT${++n}M'];
        log.add('reminders $id $value');
        await h.engine.updateTask(id, {'reminders': value});
      case 7:
        final typed = '내${++n}';
        log.add('title $id $typed');
        mine['$id/title'] = typed;
        await h.engine.updateTask(
          id,
          {'title': typed},
          seen: {'title': row['title']},
        );
      case 8 || 16 || 17 when !offline:
        goOffline();
      case 9:
        if (r.nextBool()) {
          log.add('lose rpc');
          h.remote.rpcLoseResponses = 1;
          lostRpc = true;
        } else {
          log.add('lose update');
          lose = 1;
        }
      case 10 || 11 when !alone:
        switch (r.nextInt(7)) {
          case 0:
            other(id, {'title': '남${++n}'});
          case 1:
            final day = 20 + r.nextInt(8);
            other(id, {
              'start_local': '2026-11-${day}T00:00:00',
              'due_local': null,
              'is_all_day': true,
            });
          case 2:
            final on = text(server(id)['repeat_rule']).isEmpty;
            if (on && server(id)['status'] == 'open') {
              other(id, {
                'start_local': '2026-11-12T09:00:00',
                'repeat_rule': daily,
                'repeat_basis': 'preset',
                'repeat_first_date': '2026-11-12T09:00:00',
              });
            } else {
              other(id, {'repeat_rule': null, 'repeat_basis': null});
            }
          case 3:
            final open = server(id)['status'] == 'open';
            if (!open || text(server(id)['repeat_rule']).isEmpty) {
              other(id, {
                'status': open ? 'completed' : 'open',
                'completed_at': open ? h.remote.nowText : null,
              });
            }
          case 4:
            other(id, {
              'reminders': ['TRIGGER:-P${++n}D'],
            });
          case 5:
            other(id, {'priority': 5});
          case 6:
            // 앱에는 포기를 누르는 화면이 아직 없다 (6단계): 다른 클라이언트의 것이다.
            if (text(server(id)['repeat_rule']).isEmpty) {
              other(id, {'status': 'abandoned', 'completed_at': null});
            }
        }
      case 12:
        log.add('pull');
        await h.engine.pull();
      case 13:
        await moveCursor();
      case 14 || 15:
        log.add('online');
        reconnect();
        await online();
    }
  }

  Future<String?> run() async {
    await start();
    for (var i = 0; i < _planSteps; i++) {
      await step();
      if (r.nextBool()) {
        await pumpEventQueue(times: r.nextInt(12));
      }
      await see();
      if (r.nextInt(14) == 0) {
        release();
        await h.engine.idle();
        await restart();
      }
    }
    h.remote.rpcErrors.clear();
    h.remote.rpcLoseResponses = 0;
    h.remote.rejectUpdateFor.clear();
    lose = 0;
    reconnect();
    for (var i = 0; i < 3; i++) {
      await online();
      release();
    }
    await moveCursor();
    await online();
    final bad = await judge();
    await h.dispose();
    return bad == null ? null : '$bad\n    ${log.join(' / ')}';
  }

  Future<String?> judge() async {
    final pending = [
      for (final e in await h.store.queueEntries())
        if (e.isPending) e.payload['name'] ?? e.kind,
    ];
    if (pending.isNotEmpty) {
      return '대기열 남음: $pending';
    }
    for (final id in ids) {
      final local = (await h.localTask(id))!;
      for (final field in [...watched, 'is_all_day']) {
        final a = local[field], b = server(id)[field];
        if (field == 'start_local' || field == 'due_local'
            ? !sameScheduleValue(field, a, b)
            : text(a) != text(b)) {
          return '로컬과 서버 다름: $id/$field $a / $b';
        }
      }
    }
    for (final id in items) {
      final local = (await h.store.getRow('checklist_items', id))!;
      final remote = h.remote.serverRow('checklist_items', id)!;
      if (local['is_checked'] != remote['is_checked']) {
        return '로컬과 서버 다름: $id/is_checked';
      }
    }
    if (overwrittenSchedule.isNotEmpty) {
      return '남의 일정이 덮임: ${overwrittenSchedule.first}';
    }
    if (closedKnownSeries.isNotEmpty) {
      return '받은 반복 할 일이 닫힘: ${closedKnownSeries.first}';
    }
    for (final entry in overwritten) {
      final id = entry.split('/').first;
      if (!notices.any((n) => n.rowId == id)) {
        return '남의 값이 안내 없이 덮임: $entry';
      }
    }
    final held = [
      for (final e in await h.store.queueEntries())
        if (e.status == queueHeld) '${e.payload['held']}',
    ].join();
    for (final MapEntry(:key, :value) in mine.entries) {
      final [id, _] = key.split('/');
      if (!reached.contains('$key/$value') &&
          !held.contains(value) &&
          !notices.any((n) => n.rowId == id)) {
        return '내 값이 안내 없이 없어짐: $key $value';
      }
    }
    if (alone) {
      if (notices.isNotEmpty && !lostRpc) {
        return '거짓 안내: ${[for (final e in notices) e.kind]}';
      }
      if (closedSeries.isNotEmpty) {
        return '반복 할 일이 닫힘: ${closedSeries.first}';
      }
    }
    return null;
  }
}
