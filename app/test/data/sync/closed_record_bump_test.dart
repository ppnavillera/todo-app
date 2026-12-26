import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/schedule/schedule_save.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 부모 완료보다 앞에 선 내 쓰기가 할 일 version 을 올려도, 닫기를 빼면 로컬이 다시 열린다 (§5.9.7, §5.5, 00 §8.3).
/// 경로 번호는 `harness/contracts/sprint-5A-wire.md` 의 표(P1~P13)다.
///
/// 모양: `x` > `c` > `g`. 오프라인에서 `g` 에 무엇을 하고 `x` 를 완료한다. 다른 기기가 `c` 에 반복을 켠다.
/// 앞의 쓰기만 들어가고 `x` 의 완료는 다시 끊긴 뒤(그 사이 당겨옴) 연결이 돌아온다.
void main() {
  late SyncHarness h;
  late tz.Location seoul;
  var offline = false;
  var holdCompletion = false;

  setUpAll(() {
    ensureTimeZoneDatabase();
    seoul = tz.getLocation('Asia/Seoul');
  });

  const daily = <String, Object?>{
    'start_local': '2027-03-08T09:00:00',
    'due_local': null,
    'is_all_day': false,
    'time_zone': 'Asia/Seoul',
    'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1',
    'repeat_basis': 'preset',
    'repeat_first_date': '2027-03-08T09:00:00',
    'next_occurrence_at': '2027-03-09T00:00:00+00:00',
  };

  /// 서버 RPC 를 끊을 수 있게 감싼다.
  void guardRpcs() {
    for (final name in [...h.remote.rpcHandlers.keys]) {
      final handler = h.remote.rpcHandlers[name]!;
      h.remote.rpcHandlers[name] = (args) {
        if (offline ||
            (holdCompletion &&
                name == 'set_task_status' &&
                args['p_task_id'] == 'x')) {
          throw const RemoteException.network();
        }
        return handler(args);
      };
    }
  }

  void installTagRpcs() {
    h.remote.rpcHandlers['rename_tag'] = (args) {
      final from = args['p_name']! as String;
      final to = args['p_new_name']! as String;
      for (final row in [
        ...h.remote.tables['tags']!,
        ...h.remote.tables['tasks']!,
      ]) {
        final tags = row['tags'];
        final isTag = row['name'] == from;
        if (!isTag && !(tags is List && tags.contains(from))) {
          continue;
        }
        if (isTag) {
          row['name'] = to;
        } else {
          row['tags'] = [for (final t in tags! as List) t == from ? to : t];
        }
        row
          ..['version'] = (row['version']! as int) + 1
          ..['changed_at'] = h.remote.nowText;
      }
      return null;
    };
  }

  Future<void> settle() async {
    await h.engine.idle();
    await h.engine.pull();
    await h.engine.idle();
  }

  /// [before] 는 `g` 의 서버 열, [prepare] 는 당겨오기 전의 서버 준비.
  Future<void> setUpTree({
    Map<String, Object?> before = const {},
    void Function()? prepare,
  }) async {
    offline = false;
    holdCompletion = false;
    h = await detailEngineHarness();
    h.remote.installRepeatScope();
    installTagRpcs();
    for (final (id, parent) in [('x', null), ('c', 'x'), ('g', 'c')]) {
      h.remote.addTask({
        ...serverTask(
          id: id,
          changedAt: '2026-11-10T08:30:00.000000+00:00',
          title: id,
        ),
        'content': '',
        'kind': 'text',
        'parent_id': parent,
        'status': 'open',
        'completed_at': null,
        'progress': 0,
        'tags': <String>[],
        'reminders': <String>[],
        'ex_dates': <String>[],
        if (id == 'g') ...before,
      });
    }
    prepare?.call();
    await settle();
    guardRpcs();
  }

  void goOffline() {
    offline = true;
    for (final id in ['x', 'g', 'gi1', 'gi2']) {
      h.remote.rejectUpdateFor[id] = const RemoteException.network();
    }
  }

  Map<String, Object?> server(String id) => h.remote.serverTaskById(id)!;

  Future<Map<String, Object?>> local(String id) async =>
      (await h.localTask(id))!;

  Future<void> completeX() async {
    h.clock.advance(const Duration(seconds: 1));
    await h.engine.completeTask('x');
    await h.engine.idle();
  }

  void childBecomesRepeating() {
    h.clock.advance(const Duration(minutes: 1));
    final row = server('c');
    row
      ..addAll(daily)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = h.remote.nowText;
  }

  Future<void> send() async {
    h.clock.advance(const Duration(minutes: 5));
    await h.engine.flush(force: true);
    await settle();
  }

  /// 겹침 구간을 벗어나게 다른 변경을 하나 당겨온다.
  Future<void> moveCursor() async {
    h.clock.advance(const Duration(minutes: 10));
    h.remote.addTask({
      ...serverTask(id: 'zz', changedAt: h.remote.nowText, title: '다른 것'),
      'content': '',
      'status': 'open',
    });
    await settle();
  }

  /// 앞의 쓰기만 들어가고 완료는 끊긴 뒤, 연결이 돌아온다. `g` 는 서버와 로컬 모두 열려 있다.
  Future<void> replayAndExpectOpen() async {
    childBecomesRepeating();
    offline = false;
    holdCompletion = true;
    h.remote.rejectUpdateFor.clear();
    await send();
    await moveCursor();
    holdCompletion = false;
    await send();
    await moveCursor();
    await send();

    expect(await h.store.queueEntries(), isEmpty);
    expect(server('g')['status'], 'open', reason: '서버');
    expect((await local('g'))['status'], 'open', reason: '로컬');
    expect((await local('g'))['completed_at'], isNull);
    expect((await local('c'))['status'], 'open');
    expect((await local('x'))['status'], 'completed');
    await h.dispose();
  }

  test('P1 §8.3 g 의 제목 수정 → x 완료', () async {
    await setUpTree();
    goOffline();
    await h.engine.updateTask('g', {'title': '새'});
    await completeX();

    await replayAndExpectOpen();
  });

  test('P2 §8.3 g 의 수정이 다른 기기의 변경과 합쳐져도 로컬은 서버와 같다', () async {
    await setUpTree();
    goOffline();
    await h.engine.updateTask('g', {'title': '새'});
    await completeX();
    serverEdit(h, 'tasks', 'g', {'priority': 5});

    await replayAndExpectOpen();
  });

  test('P3 §8.3 g 의 수정이 반영되고 응답만 잃은 뒤', () async {
    await setUpTree();
    goOffline();
    await h.engine.updateTask('g', {'title': '새'});
    await completeX();
    serverEdit(h, 'tasks', 'g', {'title': '새'});

    await replayAndExpectOpen();
  });

  Future<void> checklist() async {
    await setUpTree(before: {'kind': 'checklist'});
    await addServerItem(h, 'gi1', 'g', order: 1);
    await addServerItem(h, 'gi2', 'g', order: 2);
  }

  test('P4 §5.9.7 g 의 항목 체크(R9) → x 완료 (재16)', () async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await completeX();

    await replayAndExpectOpen();
  });

  test('P4 §5.9.7 g 의 항목을 두 번 체크 → x 완료', () async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await h.engine.setChecklistItemChecked('gi1', checked: false);
    await h.engine.setChecklistItemChecked('gi2', checked: true);
    await completeX();

    await replayAndExpectOpen();
  });

  test('P4 §8.3 다른 기기가 g 의 제목을 바꾼 응답이어도 로컬은 다시 열린다', () async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await completeX();
    serverEdit(h, 'tasks', 'g', {'title': '남의 제목'});

    await replayAndExpectOpen();
  });

  test('P4 §8.3 다른 기기가 g 를 완료했으면 그 완료는 다시 열지 않는다', () async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await completeX();
    serverEdit(h, 'tasks', 'g', {
      'status': 'completed',
      'completed_at': '2026-11-10T08:59:00.000000+00:00',
    });
    childBecomesRepeating();
    offline = false;
    holdCompletion = true;
    h.remote.rejectUpdateFor.clear();
    await send();
    await moveCursor();
    holdCompletion = false;
    await send();
    await moveCursor();

    expect(server('g')['status'], 'completed');
    expect((await local('g'))['status'], 'completed');
    await h.dispose();
  });

  test('P5 §8.3 g 의 항목 체크가 반영되고 응답만 잃은 뒤', () async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await completeX();
    final check = h.remote.rpcHandlers['set_checklist_item_checked']!;
    var lose = true;
    h.remote.rpcHandlers['set_checklist_item_checked'] = (args) {
      final result = check(args);
      if (lose) {
        lose = false;
        throw const RemoteException.network('response lost');
      }
      return result;
    };
    offline = false;
    holdCompletion = true;
    await send();

    await replayAndExpectOpen();
  });

  test('P6 §5.9.7 g 를 되돌리고(R1) x 완료', () async {
    await setUpTree(
      before: {
        'status': 'completed',
        'completed_at': '2026-11-10T08:00:00.000000+00:00',
      },
    );
    goOffline();
    await h.engine.reopenTask('g');
    await completeX();

    await replayAndExpectOpen();
  });

  test('P7 §5.9.7 c 완료(g 도 닫힘) → g 되돌리기 → x 완료', () async {
    await setUpTree();
    goOffline();
    await h.engine.completeTask('c');
    await h.engine.reopenTask('c');
    await h.engine.reopenTask('g');
    await completeX();

    await replayAndExpectOpen();
  });

  test('P8 §5.5 g 를 체크리스트로 전환(R10, 본문 비우기) → x 완료', () async {
    await setUpTree(before: {'content': '우유'});
    goOffline();
    await h.engine.switchToChecklist('g');
    await completeX();

    await replayAndExpectOpen();
  });

  Future<void> skipThenStopRepeating() async {
    await h.engine.skipRepeat('g', seen: await local('g'), deviceZone: seoul);
    final seen = await local('g');
    await h.engine.saveSchedule(
      'g',
      seen: seen,
      draft: scheduleDraftFromRow(
        seen,
      ).withRepeat(null, null, today: DateTime.utc(2027, 3, 1)),
      appZoneName: 'Asia/Seoul',
      deviceZone: seoul,
    );
    await h.engine.idle();
  }

  test('P9 §5.9.3 g 건너뛰기(R3) → 반복 지우기 → x 완료', () async {
    await setUpTree(before: daily);
    goOffline();
    await skipThenStopRepeating();
    await completeX();

    await replayAndExpectOpen();
  });

  test('P10 §8.3 태그 이름 바꾸기(R12) → x 완료', () async {
    await setUpTree(
      before: {
        'tags': ['집'],
      },
      prepare: () => h.remote.tables['tags']!.add(
        tableRow(
          'tags',
          'tag1',
          changedAt: '2026-11-10T08:30:00.000000+00:00',
          extra: {'name': '집'},
        ),
      ),
    );
    goOffline();
    await h.engine.renameTag('집', '우리집');
    await completeX();

    await replayAndExpectOpen();
  });

  test('P11 §8.3 g 건너뛰기가 반영되고 응답만 잃은 뒤', () async {
    await setUpTree(before: daily);
    goOffline();
    await skipThenStopRepeating();
    await completeX();
    final skip = h.remote.rpcHandlers['apply_repeat_scope']!;
    var lose = true;
    h.remote.rpcHandlers['apply_repeat_scope'] = (args) {
      final result = skip(args);
      if (lose) {
        lose = false;
        throw const RemoteException.network('response lost');
      }
      return result;
    };
    offline = false;
    holdCompletion = true;
    await send();

    await replayAndExpectOpen();
  });

  test('P12 §8.3 g 되돌리기가 반영되고 응답만 잃은 뒤', () async {
    await setUpTree(
      before: {
        'status': 'completed',
        'completed_at': '2026-11-10T08:00:00.000000+00:00',
      },
    );
    goOffline();
    await h.engine.reopenTask('g');
    await completeX();
    serverEdit(h, 'tasks', 'g', {'status': 'open', 'completed_at': null});

    await replayAndExpectOpen();
  });

  test('P13 §8.3 남은 것 출신의 g 를 다시 넣으며 차이를 보낸 뒤', () async {
    await setUpTree();
    goOffline();
    // `g` 를 「남은 것 출신」의 넣기로 만든다: 서버에는 옛 제목으로 이미 있다.
    final row = await local('g');
    await h.store.enqueue(
      kind: queueInsertTask,
      rowIds: ['g'],
      payload: {
        ...jsonDecode(
              jsonEncode({
                for (final key in [
                  'id',
                  'list_id',
                  'parent_id',
                  'status',
                  'sort_order',
                  'kind',
                ])
                  if (row[key] != null) key: row[key],
              }),
            )
            as Map<String, Object?>,
        'title': '새',
        '_from_kept': true,
      },
    );
    await completeX();

    await replayAndExpectOpen();
  });

  // 다음 당겨오기가 서버 행을 다시 주기 전(끊긴 채)에도 닫기를 뺀 그 자리에서 다시 열려 보인다: 완료의 기록이 내 쓰기를
  // 따라 올라가 있어야 한다.

  Future<void> expectOpenBeforeNextPull() async {
    childBecomesRepeating();
    offline = false;
    holdCompletion = true;
    h.remote.rejectUpdateFor.clear();
    await h.engine.flush(force: true); // 앞의 쓰기는 들어가고, 반복을 알아 닫기를 뺀 완료는 끊긴다
    await h.engine.idle();

    expect((await local('g'))['status'], 'open');
    expect((await local('c'))['status'], 'open');
    await h.dispose();
  }

  test('P4 §5.9.7 항목 체크(R9) 뒤 닫기를 빼면 다음 당겨오기 전에도 g 가 열려 보인다', () async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await completeX();

    await expectOpenBeforeNextPull();
  });

  test('P10 §5.9.7 태그 이름 바꾸기(R12) 뒤 닫기를 빼면 다음 당겨오기 전에도 g 가 열려 보인다', () async {
    await setUpTree(
      before: {
        'tags': ['집'],
      },
      prepare: () => h.remote.tables['tags']!.add(
        tableRow(
          'tags',
          'tag1',
          changedAt: '2026-11-10T08:30:00.000000+00:00',
          extra: {'name': '집'},
        ),
      ),
    );
    goOffline();
    await h.engine.renameTag('집', '우리집');
    await completeX();

    await expectOpenBeforeNextPull();
  });

  test('§5.9.7 로컬과 같은 version 의 반복 행을 받아도 뒤의 닫기를 뺀다 (재19)', () async {
    await setUpTree();
    goOffline();
    await completeX();
    final row = server('c');
    h.clock.advance(const Duration(seconds: 1));
    row
      ..addAll(daily)
      ..['changed_at'] = h.remote.nowText;

    await settle();

    final completion = (await h.store.queueEntries()).single;
    expect((completion.payload['args']! as Map)['p_completed_child_ids'], isNull);
    expect((await local('c'))['status'], 'open');
    await h.dispose();
  });

  // ── 재20·재21 (`review-5a-wire.md` 재확인 6): 앞의 쓰기가 둘 이상이거나, 응답에 남의 값이 섞인 경우 ──

  const done = <String, Object?>{
    'status': 'completed',
    'completed_at': '2026-11-10T08:00:00.000000+00:00',
  };

  test('재21 §5.9.7 g 완료 → g 되돌리기 → x 완료', () async {
    await setUpTree();
    goOffline();
    await h.engine.completeTask('g');
    h.clock.advance(const Duration(seconds: 1));
    await h.engine.reopenTask('g');
    await completeX();

    await replayAndExpectOpen();
  });

  test('재21 §5.9.7 당겨오기가 g 를 지나간 뒤에 반복을 알아도 g 는 다시 열린다', () async {
    await setUpTree();
    goOffline();
    await h.engine.completeTask('g');
    h.clock.advance(const Duration(seconds: 1));
    await h.engine.reopenTask('g');
    await completeX();
    offline = false;
    holdCompletion = true;
    h.remote.rejectUpdateFor.clear();
    await send();
    await moveCursor(); // `g` 는 완료가 대기 중이라 넣지 않고 커서만 지나간다
    childBecomesRepeating();
    await moveCursor();
    holdCompletion = false;
    await send();
    await moveCursor();

    expect(await h.store.queueEntries(), isEmpty);
    expect(server('g')['status'], 'open');
    expect((await local('g'))['status'], 'open', reason: '로컬');
    await h.dispose();
  });

  test('재21 §5.9.7 완료된 g 의 제목 수정 → 되돌리기 → x 완료', () async {
    await setUpTree(before: done);
    goOffline();
    await h.engine.updateTask('g', {'title': '새'});
    await h.engine.reopenTask('g');
    await completeX();

    await replayAndExpectOpen();
  });

  test('재21 §5.9.7 마지막 항목 체크(g 완료) → 체크 해제(다시 열림) → x 완료', () async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await h.engine.setChecklistItemChecked('gi2', checked: true);
    h.clock.advance(const Duration(seconds: 1));
    await h.engine.setChecklistItemChecked('gi2', checked: false);
    expect((await local('g'))['status'], 'open');
    await completeX();

    await replayAndExpectOpen();
  });

  test('재21 §5.9.7 x 완료 → x·c·g 되돌리기 → x 다시 완료 (완료 기록 둘)', () async {
    await setUpTree();
    goOffline();
    await completeX();
    h.clock.advance(const Duration(seconds: 1));
    await h.engine.reopenTask('x');
    await h.engine.reopenTask('c');
    await h.engine.reopenTask('g');
    await completeX();

    await replayAndExpectOpen();
  });

  test('재21 §5.9.7 기록을 올린 뒤 다른 기기가 g 를 완료하면 그 완료는 남는다', () async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await completeX();
    offline = false;
    holdCompletion = true;
    h.remote.rejectUpdateFor.clear();
    await send();
    serverEdit(h, 'tasks', 'g', {
      'status': 'completed',
      'completed_at': '2026-11-10T09:30:00.000000+00:00',
    });
    childBecomesRepeating();
    await moveCursor();
    holdCompletion = false;
    await send();
    await moveCursor();

    expect(server('g')['status'], 'completed');
    expect((await local('g'))['status'], 'completed');
    expect((await local('g'))['completed_at'], server('g')['completed_at']);
    await h.dispose();
  });

  /// `g` 의 항목 체크는 들어가고 `x` 의 완료는 끊긴 채, 다른 기기가 `g` 의 제목을 바꿨다. 이어서 여기서 제목을 고친다:
  /// 남의 제목을 보지 못한 채 고친 것이면 서버의 남의 제목이 남고 안내해야 한다.
  Future<void> editAfterOthersTitle({
    required bool repeat,
    required bool editWhileHeld,
  }) async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await completeX();
    serverEdit(h, 'tasks', 'g', {'title': '남의 제목'});
    if (repeat) childBecomesRepeating();
    offline = false;
    holdCompletion = true;
    h.remote.rejectUpdateFor.clear();
    await send();
    await moveCursor();
    if (!editWhileHeld) {
      holdCompletion = false;
      await send();
      await moveCursor();
    }
    final shown = (await local('g'))['title'];
    final notices = <SyncNoticeKind>[];
    final sub = h.engine.notices.listen((n) => notices.add(n.kind));
    await h.engine.updateTask('g', {'title': '내 제목'});
    holdCompletion = false;
    await send();
    await moveCursor();
    await send();

    if (shown == '남의 제목') {
      expect(server('g')['title'], '내 제목');
    } else {
      expect(server('g')['title'], '남의 제목', reason: '보지 못한 글을 덮지 않는다');
      expect(notices, contains(SyncNoticeKind.changedElsewhere));
    }
    expect((await local('g'))['title'], server('g')['title']);
    await sub.cancel();
    await h.dispose();
  }

  test(
    '재20 00 §8.3 남의 제목이 섞인 R9 응답 뒤에 고쳐도 말없이 덮지 않는다 (반복)',
    () => editAfterOthersTitle(repeat: true, editWhileHeld: false),
  );

  test(
    '재20 00 §8.3 완료가 대기 중일 때 고쳐도 말없이 덮지 않는다',
    () => editAfterOthersTitle(repeat: false, editWhileHeld: true),
  );

  test('재20 00 §8.3 남의 제목이 섞인 R9 응답 뒤에는 로컬 제목도 서버와 같아진다', () async {
    await checklist();
    goOffline();
    await h.engine.setChecklistItemChecked('gi1', checked: true);
    await completeX();
    serverEdit(h, 'tasks', 'g', {'title': '남의 제목'});
    childBecomesRepeating();
    offline = false;
    holdCompletion = true;
    h.remote.rejectUpdateFor.clear();
    await send();
    await moveCursor();
    holdCompletion = false;
    await send();
    await moveCursor();

    expect((await local('g'))['title'], server('g')['title']);
    await h.dispose();
  });
}
