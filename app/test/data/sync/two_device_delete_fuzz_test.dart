import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/task_actions.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/conflict_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 두 기기 무작위 순서 시험의 삭제·되돌리기 편 (00 §8.3·§8.5, spec §5.11.7). 씨앗이 고정이다.
///
/// 할 일 `x` > `c` > `g` 와 따로 있는 `y`·`z` 를 두고 지우기 준비·↶·확정, 제목 고치기, 다른 기기의 고치기·복원, 당겨오기,
/// 끊김·응답 유실·늦은 응답, 완료, 다른 기기의 삭제, 다시 켜기를 섞는다. 끝나면:
/// - 대기열에 보관한 글만 남고, 모든 할 일의 제목·상태·휴지통 여부가 로컬과 서버에서 같다.
/// - 내가 확정하지 않은 할 일은 휴지통에 없다 (↶ 한 것, 다시 켜서 잃은 준비).
/// - 내가 지운 할 일이 휴지통에 있고 남의 제목을 담았으면, 지울 때 그 제목을 보았거나 안내가 있다.
/// - 내가 마지막에 쓴 제목은 서버에 올랐거나, 보관됐거나, 안내가 있다.
/// - 기기가 하나면 안내가 없고, 확정한 것은 모두 휴지통에 있다.
///
/// 「선택」 편은 선택 모드처럼 움직인다: 여러 개(대기 중인 것은 고를 수 없다)를 한 번에 지우고, 대기는 여럿이 쌓여 오래된
/// 것부터 확정되며 (§5.11.7 A13·A14), 일괄 완료·취소 완료와 그 ↶, 행 읽기 끊김을 섞는다. 행 읽기가 끊긴 판에서는 한
/// 기기라도 삭제가 안내와 함께 취소될 수 있다: 함께 닫은 하위의 새 version 을 읽지 못하면 뒤의 삭제가 충돌로 돌아온다
/// (`_applyRpcResult` 의 「읽기가 실패하면 그대로 두고」). 지워지지 않는 쪽이고 안내 없이는 안 된다.
const _seeds = int.fromEnvironment('FUZZ_SEEDS', defaultValue: 60);
const _steps = 16;
const _ids = ['x', 'c', 'g', 'y', 'z'];
const _parents = {'c': 'x', 'g': 'c'};

void main() {
  for (final (selection, alone) in [
    (false, true),
    (false, false),
    (true, true),
    (true, false),
  ]) {
    test('§8.3·§5.11.7 무작위 순서 · ${selection ? '선택 ' : ''}삭제 ${alone ? '한 기기' : '두 기기'}', () async {
      final bad = <int, String>{};
      for (var seed = 0; seed < _seeds; seed++) {
        String? result;
        try {
          result = await _Run(seed, alone: alone, selection: selection).run();
        } on Object catch (e, stack) {
          result = '예외: $e\n$stack';
        }
        if (result != null) {
          bad[seed] = result;
        }
      }
      final first = bad.entries.toList()
        ..sort((a, b) => a.value.length.compareTo(b.value.length));
      expect(
        bad,
        isEmpty,
        reason:
            '실패 ${bad.length}/$_seeds\n${[for (final e in first.take(int.fromEnvironment('FUZZ_SHOW', defaultValue: 3))) 'seed ${e.key}: ${e.value}'].join('\n')}',
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}

class _Run {
  _Run(this.seed, {required this.alone, required this.selection})
    : r = Random(seed);

  final bool selection;
  TaskActions? _actions;

  /// 화면의 일괄 동작. 새로 만들면 ↶ 가 없다.
  TaskActions get actions => _actions ??= TaskActions(
    engine: b.h.engine,
    store: b.h.store,
    clock: b.h.clock,
    scheduler: b.h.scheduler,
    track: (_) {},
  );

  /// 「선택」 편에서 화면에 보이지 않는 것 (대기 중인 삭제).
  bool hidden(String id) => plans.any((p) => p.rowIds.contains(id));

  final int seed;
  final bool alone;
  final Random r;
  late final ConflictBed b;

  final log = <String>[];
  bool readErrors = false;
  final plans = <DeletePlan>[];

  /// 확정한 삭제에 든 할 일.
  final confirmed = <String>{};

  /// 할 일 → 그것을 지운 삭제에서 고른 것 가운데 자기와 조상 (안내가 가리켜야 하는 뿌리).
  final rootsAtDelete = <String, Set<String>>{};

  /// 할 일 → 지우기 준비 때 화면에 보인 제목들.
  final seenAtDelete = <String, Set<String>>{};
  final lastMine = <String, String>{};

  /// 서버에 오른 적 있는 제목.
  final onServer = <String>{};

  /// 다른 기기가 휴지통에 넣은 것.
  final theirDeletes = <String>{};

  /// 휴지통에 간 뒤에 남이 쓴 제목: 지우면서 덮은 것이 아니다.
  final writtenInTrash = <String>{};
  var n = 0;
  var engines = 0;

  void recordServer() {
    for (final id in _ids) {
      final row = b.h.remote.serverTaskById(id);
      if (row != null) {
        onServer.add('${row['title']}');
      }
    }
  }

  Future<String?> run() async {
    b = await ConflictBed.start(kind: 'text');
    for (final id in _ids.skip(1)) {
      b.h.remote.addTask({
        ...serverTask(id: id, changedAt: ConflictBed.at, title: id),
        'parent_id': _parents[id],
      });
    }
    await b.h.engine.pull();
    await b.h.engine.idle();
    b.h.remote.afterUpdate = (table, row) => recordServer();
    for (var i = 0; i < _steps; i++) {
      await step();
      recordServer();
      if (r.nextBool()) {
        await pumpEventQueue(times: r.nextInt(12));
      }
    }
    return finish();
  }

  Future<void> step() async {
    final id = _ids[r.nextInt(_ids.length)];
    final row = await b.h.store.getRow('tasks', id);
    final live = row != null && row['deleted_at'] == null;
    switch (r.nextInt(selection ? 18 : 15)) {
      case 0 || 1:
        final ids = selection
            ? [
                for (final each in _ids)
                  if (r.nextBool() && !hidden(each)) each,
              ]
            : [id, if (r.nextBool()) _ids[r.nextInt(_ids.length)]];
        final plan = await b.h.engine.planDelete(ids);
        log.add('plan $ids -> ${plan?.rowIds}');
        if (plan != null) {
          if (selection) {
            // 삭제가 ↶ 를 가져간다 (§5.11.7).
            _actions = null;
          }
          plans.add(plan);
          for (final rowId in plan.rowIds) {
            (rootsAtDelete[rowId] ??= {}).addAll([
              rowId,
              ...chain(rowId).where(ids.contains),
            ]);
          }
          for (final rowId in plan.rowIds) {
            final shown = await b.h.store.getRow('tasks', rowId);
            (seenAtDelete[rowId] ??= {}).add('${shown?['title']}');
          }
        }
      case 2 when plans.isNotEmpty:
        final plan = plans.removeAt(selection ? 0 : r.nextInt(plans.length));
        log.add('confirm ${plan.rowIds}');
        await b.h.engine.confirmDelete(plan);
        confirmed.addAll(plan.rowIds);
      case 3 when plans.isNotEmpty:
        final plan = plans.removeLast();
        log.add('undo ${plan.rowIds}');
        b.h.engine.discardDelete(plan);
      case 4 || 5 when live && !plans.any((p) => p.rowIds.contains(id)):
        final title = '내$id${++n}';
        lastMine[id] = title;
        log.add('save $title');
        await b.h.engine.updateTask(id, {'title': title});
      case 6 when !alone && b.h.remote.serverTaskById(id) != null:
        final title = '남$id${++n}';
        log.add('other $title');
        if (b.h.remote.serverTaskById(id)!['deleted_at'] != null) {
          writtenInTrash.add(title);
        }
        b.other('tasks', id, {'title': title});
      case 7 when !alone && b.h.remote.serverTaskById(id) != null:
        if (b.h.remote.serverTaskById(id)!['deleted_at'] != null) {
          log.add('other restores $id');
          b.other('tasks', id, {'deleted_at': null});
        }
      case 8:
        log.add('pull');
        await b.h.engine.pull();
      case 9:
        if (r.nextBool()) {
          log.add('net error');
          b.h.remote.updateErrors.add(const RemoteException.network());
          b.h.remote.trashErrors.add(const RemoteException.network());
        } else {
          log.add('lose trash response');
          b.h.remote.loseTrashResponse = true;
        }
      case 10:
        log.add('online');
        b.h.remote.applyThenHangUpdates = 0; // 기다리는 동안 새로 걸리면 끝나지 않는다
        release();
        await b.online();
      case 12:
        log.add('next answer is late');
        b.h.remote.applyThenHangUpdates = 1;
      case 13 when live && !plans.any((p) => p.rowIds.contains(id)):
        log.add('complete $id');
        await b.h.engine.completeTask(id);
      case 14 when !alone && b.h.remote.serverTaskById(id) != null:
        if (b.h.remote.serverTaskById(id)!['deleted_at'] == null) {
          log.add('other deletes $id');
          // 서버처럼 자손까지.
          for (final each in _ids) {
            if (chain(each).contains(id) &&
                b.h.remote.serverTaskById(each)!['deleted_at'] == null) {
              theirDeletes.add(each);
              b.other('tasks', each, {'deleted_at': b.h.remote.nowText});
            }
          }
        }
      case 15:
        final ids = [
          for (final each in _ids)
            // 부모를 닫으면 하위도 닫힌다. 앱은 대기 중인 하위를 건너뛰는데(`keptFromClosing`) 이 시험은 준비를 엔진에
            // 바로 만들어 [actions] 가 모른다: 그런 부모는 고르지 않는다.
            if (r.nextBool() &&
                !_ids.any((id) => hidden(id) && chain(id).contains(each)))
              each,
        ];
        log.add('toggle $ids');
        await actions.toggleStatus(ids);
      case 16:
        log.add('undo toggle');
        await actions.undo();
      case 17:
        final count = 1 + r.nextInt(3);
        log.add('row read errors $count');
        readErrors = true;
        b.h.remote.fetchRowErrors.addAll([
          for (var k = 0; k < count; k++) const RemoteException.network(),
        ]);
      case 11:
        log.add('restart');
        _actions = null;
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
        plans.clear(); // 메모리의 준비는 사라진다
        await pumpEventQueue();
    }
  }

  void release() {
    for (final hung in b.h.remote.hung) {
      if (!hung.isCompleted) {
        hung.complete();
      }
    }
  }

  Future<String?> finish() async {
    b.h.remote.applyThenHangUpdates = 0;
    release();
    await pumpEventQueue(times: 20);
    for (final plan in plans) {
      confirmed.addAll(plan.rowIds);
    }
    await b.h.engine.confirmHeldDeletes();
    b.h.remote.updateErrors.clear();
    b.h.remote.trashErrors.clear();
    b.h.remote.fetchRowErrors.clear();
    b.h.remote.loseTrashResponse = false;
    for (var i = 0; i < 4; i++) {
      await b.online();
      recordServer();
    }
    String fail(String what) => '$what\n${log.join('\n')}';

    final entries = await b.h.store.queueEntries();
    if (entries.any((e) => e.status != queueHeld)) {
      return fail(
        '대기열 남음: ${[for (final e in entries) '${e.kind} ${e.status}']}',
      );
    }
    final noticed = {
      for (final notice in b.notices)
        if (notice.kind == SyncNoticeKind.changedElsewhere) notice.rowId,
    };
    final held = {
      for (final e in entries)
        if (e.status == queueHeld) (e.payload['held']! as Map)['title'],
    };
    for (final id in _ids) {
      final server = b.h.remote.serverTaskById(id)!;
      final local = await b.h.store.getRow('tasks', id);
      if (local == null) {
        return fail('로컬에 없음: $id');
      }
      final serverGone = server['deleted_at'] != null;
      if (local['title'] != server['title'] ||
          local['status'] != server['status'] ||
          (local['deleted_at'] != null) != serverGone) {
        return fail(
          '다름 $id: 로컬 ${local['title']}/${local['status']}/${local['deleted_at']} '
          '서버 ${server['title']}/${server['status']}/${server['deleted_at']}',
        );
      }
      // 서버는 자손을 함께 지운다: 확정한 조상이 있으면 된다.
      // 잃은 할 일 자신이나 그것을 지운 삭제의 뿌리를 가리키는 안내. 고르지 않은 조상의 안내는 치지 않는다.
      final told = {id, ...?rootsAtDelete[id]}.any(noticed.contains);
      if (serverGone &&
          !chain(id).any(confirmed.contains) &&
          !theirDeletes.contains(id)) {
        return fail('지우지 않은 것이 휴지통: $id');
      }
      final title = '${server['title']}';
      if (serverGone &&
          title.startsWith('남') &&
          !writtenInTrash.contains(title) &&
          !theirDeletes.contains(id) &&
          seenAtDelete[id] != null &&
          !seenAtDelete[id]!.contains(title) &&
          !told) {
        return fail('못 본 남의 글이 안내 없이 휴지통: $id $title');
      }
      final mine = lastMine[id];
      if (mine != null &&
          !onServer.contains(mine) &&
          !held.contains(mine) &&
          !told) {
        return fail('내 글이 없어짐: $id $mine');
      }
      if (alone && confirmed.contains(id) && !serverGone && !(readErrors && told)) {
        return fail('한 기기인데 지워지지 않음: $id');
      }
    }
    if (alone && !readErrors && noticed.isNotEmpty) {
      return fail('한 기기인데 안내: $noticed');
    }
    return null;
  }

  Iterable<String> chain(String id) sync* {
    for (String? at = id; at != null; at = _parents[at]) {
      yield at;
    }
  }
}
