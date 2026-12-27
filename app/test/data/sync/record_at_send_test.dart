import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/detail_engine.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 뒤에 선 완료·삭제를 올릴 때 견주는 version 은 RPC 를 **보내기 시작할 때**의 것이다 (00 §8.3, Q224 합9). 넣을 때 적은 값은
/// 앞의 내 쓰기나 당겨온 변경을 따라가지 못해, 남의 글이 없는데도 내 완료·삭제가 취소됐다.
///
/// 끝의 무작위 둘은 완료·되돌리기·제목 수정(다른 기기가 있으면 태그 작업도) 뒤에 하위를 지운다: 내가 보지 못한 남의 제목은
/// 안내 없이 덮이거나 휴지통으로 가지 않고, 기기가 하나면 삭제가 안내 없이 들어간다. 넓게 볼 때는
/// `--dart-define=FUZZ_SEEDS=2000`.
const _seeds = int.fromEnvironment('FUZZ_SEEDS', defaultValue: 40);

void main() {
  const at = '2026-11-10T08:30:00.000000+00:00';
  late SyncHarness h;
  late List<SyncNotice> notices;

  Future<void> tree() async {
    h = await detailEngineHarness();
    // 진짜 서버처럼: 태그가 이미 없으면 NOT_FOUND (다시 보낸 호출).
    void retag(JsonRow args, List<String> Function(List<String>) change) {
      final tag = h.remote.tables['tags']!.where(
        (t) => t['name'] == args['p_name'],
      );
      if (tag.isEmpty) {
        throw const RemoteException(status: 404, message: 'NOT_FOUND');
      }
      for (final row in h.remote.tables['tasks']!) {
        final tags = (row['tags'] as List).cast<String>();
        if (tags.contains(args['p_name'])) {
          row['tags'] = change(tags);
          row['version'] = (row['version']! as int) + 1;
          row['changed_at'] = h.remote.nowText;
        }
      }
    }

    h.remote.rpcHandlers['rename_tag'] = (args) {
      retag(args, (_) => [args['p_new_name']! as String]);
      for (final tag in h.remote.tables['tags']!) {
        if (tag['name'] == args['p_name']) {
          tag['name'] = args['p_new_name'];
          tag['changed_at'] = h.remote.nowText;
        }
      }
      return null;
    };
    h.remote.rpcHandlers['delete_tag'] = (args) {
      retag(args, (_) => []);
      h.remote.tables['tags']!.removeWhere((t) => t['name'] == args['p_name']);
      return null;
    };
    for (final (id, parent) in [('p', null), ('k', 'p'), ('m', 'p')]) {
      h.remote.addTask({
        ...serverTask(id: id, changedAt: at, title: id),
        'parent_id': parent,
        'content': '',
        'kind': 'text',
        'status': 'open',
        'completed_at': null,
        'tags': ['a'],
      });
    }
    h.remote.tables['tags']!.add(
      tableRow('tags', 'tg', changedAt: at, extra: {'name': 'a'}),
    );
    await h.engine.pull();
    await h.engine.idle();
    notices = [];
    h.engine.notices.listen(notices.add);
  }

  /// 쓰기만 끊는다. 당겨오기는 된다.
  void offline() {
    final down = List.filled(200, const RemoteException.network());
    h.remote.rpcErrors.addAll(down);
    h.remote.updateErrors.addAll(down);
    h.remote.trashErrors.addAll(down);
  }

  void online() {
    h.remote.rpcErrors.clear();
    h.remote.updateErrors.clear();
    h.remote.trashErrors.clear();
  }

  Future<void> settle() async {
    for (var i = 0; i < 3; i++) {
      h.clock.advance(const Duration(minutes: 5));
      await h.engine.flush(force: true);
      await h.engine.idle();
      await h.engine.pull();
      await h.engine.idle();
    }
  }

  Map<String, Object?> server(String id) => h.remote.serverTaskById(id)!;

  Future<Map<String, Object?>> local(String id) async =>
      (await h.localTask(id))!;

  void other(String id, Map<String, Object?> fields) {
    h.clock.advance(const Duration(seconds: 1));
    serverEdit(h, 'tasks', id, fields);
  }

  Future<void> pull() async {
    h.clock.advance(const Duration(seconds: 1));
    await h.engine.pull();
    await h.engine.idle();
  }

  Future<void> idle() async {
    await h.engine.idle();
  }

  Future<void> typeTitle(String id, String title) async {
    final seen = (await local(id))['title'];
    await h.engine.updateTask(
      id,
      {'title': title},
      autosave: true,
      seen: {'title': seen},
    );
    await idle();
  }

  /// 제목 수정은 서버에 들어가고 응답만 잃는다.
  void loseNextUpdateResponse() {
    var lost = false;
    h.remote.afterUpdate = (table, row) {
      if (!lost) {
        lost = true;
        throw const RemoteException.network('response lost');
      }
    };
  }

  Future<void> complete(String id) async {
    await h.engine.completeTask(id);
    await idle();
  }

  Future<void> delete(String id) async {
    await h.engine.deleteTask(id);
    await idle();
  }

  Future<List<Object?>> held() async => [
    for (final e in await h.store.queueEntries())
      if (e.status == queueHeld) e.payload['held'],
  ];

  Future<void> expectCompleted(String id) async {
    expect(server(id)['status'], 'completed');
    expect((await local(id))['status'], 'completed');
    expect(notices, isEmpty);
    await h.dispose();
  }

  Future<void> expectDeleted(String id) async {
    expect(server(id)['deleted_at'], isNotNull);
    expect(notices, isEmpty);
    await h.dispose();
  }

  group('§8.3 합9 ㄱ 끊긴 채 하위 완료, 되돌리기, 부모 완료', () {
    test('§8.3 그 뒤 하위 삭제는 들어간다', () async {
      await tree();
      offline();
      await complete('k');
      await h.engine.reopenTask('k');
      await idle();
      await complete('p');
      await delete('k');
      online();
      await settle();

      await expectDeleted('k');
    });
  });

  // 「알려진 한계」 Q224 (docs/open-questions.md): 태그 작업 쪽(ㄴ 과 ㄷ 의 태그)은 고치지 않았다. 서버가 어느 할 일을 올렸는지
  // 답에 없어, 보낸 때의 version 으로 올리면 남이 먼저 태그를 뗀 할 일의 수정이 내 것으로 보인다. 그래서 태그 이름을 바꾼 뒤의
  // 완료·삭제는 취소하고 알린다 (글은 남는다). 아래 시험은 바라는 동작이 아니라 지금 동작을 적은 것이다. 6A-1 에서 서버를 고치면
  // 가짜 rename_tag 도 새 서버의 답에 맞추고, 기대를 「완료·삭제가 들어가고 안내가 없다」(expectCompleted·expectDeleted)로 바꾼다.
  // 가짜 서버를 쓰므로 서버만 고쳐서는 이 시험이 실패하지 않는다.
  Future<void> expectCancelled({
    required String title,
    required int? priority,
  }) async {
    final rows = {'서버': server('k'), '로컬': await local('k')};
    for (final MapEntry(key: where, value: row) in rows.entries) {
      expect(row['status'], 'open', reason: where);
      expect(row['deleted_at'], isNull, reason: where);
      expect(row['title'], title, reason: where);
      expect(row['priority'], priority, reason: where);
      expect(row['tags'], ['b'], reason: where);
    }
    expect(
      [for (final n in notices) (n.kind, n.table, n.rowId)],
      [(SyncNoticeKind.changedElsewhere, 'tasks', 'k')],
    );
    expect((await h.store.queueEntries()).where((e) => e.isPending), isEmpty);
    await h.dispose();
  }

  group('§8.3 합9 ㄴ 제목 수정의 응답을 잃음, 태그 이름 바꾸기', () {
    for (final (name, then) in [('완료', complete), ('삭제', delete)]) {
      test('§8.3 [알려진 한계 Q224] 그 뒤 $name 는 취소되고 알린다 (글은 남음)', () async {
        await tree();
        loseNextUpdateResponse();
        h.remote.rpcErrors.addAll(
          List.filled(200, const RemoteException.network()),
        );
        h.remote.trashErrors.addAll(
          List.filled(200, const RemoteException.network()),
        );
        await typeTitle('k', '내 제목');
        await h.engine.renameTag('a', 'b');
        await idle();
        await then('k');
        online();
        await settle();

        await expectCancelled(
          title: '내 제목',
          priority: server('p')['priority'] as int?,
        );
      });
    }
  });

  group('§8.3 합9 ㄷ 끊긴 채 태그 작업·부모 완료, 남의 우선순위를 당겨옴', () {
    for (final (rpc, run) in [
      ('태그 이름 바꾸기', () => h.engine.renameTag('a', 'b')),
      ('부모 완료', () => h.engine.completeTask('p')),
    ]) {
      for (final (name, then, check) in [
        if (rpc == '태그 이름 바꾸기') ('완료', complete, expectCompleted),
        ('삭제', delete, expectDeleted),
      ]) {
        for (final tries in [1, 3]) {
          // 태그 이름 바꾸기 뒤는 「알려진 한계」 Q224 (위 expectCancelled 의 주석), 부모 완료 뒤는 들어간다.
          final cancelled = rpc == '태그 이름 바꾸기';
          final what = cancelled
              ? '[알려진 한계 Q224] $rpc 뒤 $name 는 취소되고 알린다 (글은 남음)'
              : '$rpc 뒤 $name';
          test('§8.3 $what (끊긴 동안 $tries번 시도)', () async {
            await tree();
            offline();
            await run();
            await idle();
            for (var i = 1; i < tries; i++) {
              await h.engine.flush(force: true);
              await idle();
            }
            other('k', {'priority': 5});
            await pull();
            await then('k');
            online();
            await settle();

            if (cancelled) {
              await expectCancelled(title: 'k', priority: 5);
            } else {
              expect(server('k')['priority'], 5);
              await check('k');
            }
          });
        }
      }
    }
  });

  group('§8.3 합9 남의 글이 있으면 여전히 취소하고 알린다', () {
    Future<void> expectKept() async {
      expect(server('k')['deleted_at'], isNull);
      expect((await local('k'))['deleted_at'], isNull);
      final texts = await held();
      expect(
        server('k')['title'] == '남의 제목' || '$texts'.contains('남의 제목'),
        isTrue,
        reason: '서버 ${server('k')['title']}, 보관 $texts',
      );
      expect(notices, isNotEmpty);
      await h.dispose();
    }

    test('§8.3 태그 작업, 내 제목 수정, 남의 제목을 당겨옴(가려짐), 삭제', () async {
      await tree();
      offline();
      await h.engine.renameTag('a', 'b');
      await idle();
      await typeTitle('k', '내 제목');
      other('k', {'title': '남의 제목'});
      await pull();
      await delete('k');
      online();
      await settle();

      await expectKept();
    });

    test('§8.3 내 제목 수정, 태그 작업, 남의 제목을 당겨옴(가려짐), 삭제', () async {
      await tree();
      offline();
      await typeTitle('k', '내 제목');
      await h.engine.renameTag('a', 'b');
      await idle();
      other('k', {'title': '남의 제목'});
      await pull();
      await delete('k');
      online();
      await settle();

      await expectKept();
    });

    test('§8.3 태그 작업, 모드 전환, 남의 제목을 당겨옴, 삭제', () async {
      await tree();
      offline();
      await h.engine.renameTag('a', 'b');
      await idle();
      await h.engine.switchToChecklist('k');
      await idle();
      other('k', {'title': '남의 제목'});
      await pull();
      await delete('k');
      online();
      await settle();

      await expectKept();
    });

    // 태그 작업 전에 남이 그 태그를 뗐거나 새 이름으로 바꿨으면 서버는 k 를 올리지 않는다: k 의 version 이 하나 오른 것은 남의 수정이다.
    for (final (tagName, run, theirTags) in [
      ('태그 지우기', () => h.engine.deleteTag('a'), <String>[]),
      ('태그 이름 바꾸기', () => h.engine.renameTag('a', 'b'), <String>['b']),
    ]) {
      Future<void> untagged() async {
        await tree();
        offline();
        await run();
        await idle();
        other('k', {'tags': theirTags});
        await pull();
      }

      test('§8.3 $tagName, 남이 k 의 태그를 바꿈, 제목 수정과 삭제, 남이 또 고침', () async {
        await untagged();
        await typeTitle('k', '내 제목');
        await delete('k');
        other('k', {'title': '남의 제목'});
        online();
        await settle();

        expect(server('k')['title'], isNot(isEmpty));
        expect(server('k')['deleted_at'], isNull);
        expect((await local('k'))['deleted_at'], isNull);
        expect(notices, isNotEmpty);
        await h.dispose();
      });

      test('§8.3 $tagName, 남이 k 의 태그를 바꿈, 전환과 삭제, 남이 본문을 고침', () async {
        await untagged();
        await h.engine.switchToChecklist('k');
        await idle();
        await delete('k');
        other('k', {'content': '남의 본문'});
        online();
        await settle();

        expect(server('k')['deleted_at'], isNull);
        expect((await local('k'))['deleted_at'], isNull);
        expect(notices, isNotEmpty);
        await h.dispose();
      });

      test('§8.3 $tagName, 남이 태그를 바꾸며 제목도 고침(당겨오지 않음), 삭제', () async {
        await tree();
        offline();
        await run();
        await idle();
        other('k', {'tags': theirTags, 'title': '남의 제목'});
        await delete('k');
        online();
        await settle();

        await expectKept();
      });

      test('§8.3 $tagName, 남이 k 의 태그를 바꿈, 완료, 남이 포기', () async {
        await untagged();
        await complete('k');
        other('k', {'status': 'abandoned'});
        online();
        await settle();

        expect(server('k')['status'], 'abandoned');
        expect((await local('k'))['status'], 'abandoned');
        expect(notices, isNotEmpty);
        await h.dispose();
      });
    }

    // 앱을 올리기 전에 대기열에 넣은 삭제에는 「누를 때 가려짐」 표시가 없다. 보낼 때 가려져 있으면 올리지 않는다.
    test('§8.3 가려짐 표시가 없는 삭제, 부모 완료, 내 제목 수정, 남의 제목을 당겨옴', () async {
      await tree();
      offline();
      await complete('p');
      await typeTitle('k', '내 제목');
      other('k', {'title': '남의 제목'});
      await pull();
      await delete('k');
      final trash = (await h.store.queueEntries()).singleWhere(
        (e) => e.kind == queueTrashTasks,
      );
      await h.store.replaceQueueEntry(
        trash.seq,
        payload: {...trash.payload}..remove('hidden_ids'),
      );
      online();
      await settle();

      await expectKept();
    });

    // 누를 때 가려져 있던 삭제는, 가리던 수정이 먼저 보류에서 빠져 보낼 때 가려지지 않아도 올리지 않는다.
    test('§8.3 내 제목 수정, 부모 완료, 남의 제목을 당겨옴(가려짐), 삭제', () async {
      await tree();
      offline();
      await typeTitle('k', '내 제목');
      await complete('p');
      other('k', {'title': '남의 제목'});
      await pull();
      await delete('k');
      online();
      await settle();

      await expectKept();
    });

    test('§8.3 부모 완료 전에 남이 하위를 완료, 제목 수정과 삭제, 남이 또 고침', () async {
      await tree();
      offline();
      await complete('p');
      other('k', {
        'status': 'completed',
        'completed_at': '2026-11-10T07:00:00.000000Z',
      });
      await pull();
      await typeTitle('k', '내 제목');
      await delete('k');
      other('k', {'title': '남의 제목'});
      online();
      await settle();

      expect(server('k')['deleted_at'], isNull);
      expect((await local('k'))['deleted_at'], isNull);
      expect(notices, isNotEmpty);
      await h.dispose();
    });

    test('§8.3 태그 RPC 가 반영됐고 응답을 잃음, 삭제, 남이 제목을 고침, 다시 보냄', () async {
      await tree();
      h.remote.rpcLoseResponses = 1;
      h.remote.trashErrors.addAll(
        List.filled(200, const RemoteException.network()),
      );
      await h.engine.renameTag('a', 'b');
      await idle();
      await delete('k');
      other('k', {'title': '남의 제목'});
      await pull();
      online();
      await settle();

      await expectKept();
    });

    test('§8.3 부모 완료의 응답을 기다리는 사이 삭제, 남이 제목을 고침', () async {
      await tree();
      h.remote.applyThenHangRpcs = 1;
      await h.engine.completeTask('p');
      await pumpEventQueue();
      await h.engine.deleteTask('k');
      await pumpEventQueue();
      other('k', {'title': '남의 제목'});
      for (final hung in h.remote.hung) {
        hung.complete();
      }
      await settle();

      await expectKept();
    });

    // 응답이 오는 사이 당겨오면 삭제는 닫힌 뒤의 version 을 기대한다. 그 뒤 남이 고치면 다시 읽은 값이 둘 앞서 있다:
    // 보낸 때의 값과 견주지 않으면 그 삭제를 남의 수정 위로 올린다.
    test('§8.3 부모 완료의 응답을 기다리는 사이 당겨오고 삭제, 남이 제목을 고침', () async {
      await tree();
      h.remote.applyThenHangRpcs = 1;
      await h.engine.completeTask('p');
      await pumpEventQueue();
      h.clock.advance(const Duration(seconds: 1));
      unawaited(h.engine.pull());
      await pumpEventQueue();
      expect((await local('k'))['version'], server('k')['version']);
      await h.engine.deleteTask('k');
      await pumpEventQueue();
      other('k', {'title': '남의 제목'});
      for (final hung in h.remote.hung) {
        hung.complete();
      }
      await settle();

      await expectKept();
    });

    for (final (rpc, name, run) in [
      ('부모 완료', 'set_task_status', () => h.engine.completeTask('p')),
      ('태그 이름 바꾸기', 'rename_tag', () => h.engine.renameTag('a', 'b')),
    ]) {
      test('§8.3 $rpc 가 서버에 닿기 직전에 남이 하위 제목을 고침, 앞서 누른 삭제', () async {
        await tree();
        offline();
        await run();
        await idle();
        await delete('k');
        final handler = h.remote.rpcHandlers[name]!;
        h.remote.rpcHandlers[name] = (args) {
          other('k', {'title': '남의 제목'});
          return handler(args);
        };
        online();
        await settle();

        await expectKept();
      });
    }
  });

  Future<String?> randomRun(int seed, {required bool alone}) async {
    final r = Random(seed);
    final log = <String>[];
    await tree();
    var tag = 'a';
    var tagGone = false;
    var cut = false;
    var lostRpc = false;
    var n = 0;
    final mine = <String>{};
    final theirs = <String>{};
    final shown = <String>{};
    Set<String>? shownAtPress;
    final theirContents = <String>{};
    var abandoned = false;

    Future<void> look() async {
      await idle();
      final row = await local('k');
      shown.addAll([
        '${row['title']}',
        '${row['content']}',
        '${row['status']}',
      ]);
    }

    Future<void> step() async {
      switch (r.nextInt(13)) {
        case 0:
          cut = !cut;
          log.add(cut ? '끊김' : '연결');
          if (cut) {
            offline();
          } else {
            online();
            await h.engine.flush(force: true);
          }
        // 기기 하나에서는 태그 작업을 섞지 않는다: 태그 작업 뒤의 삭제는 아직 취소될 수 있다.
        case 1 when !tagGone && !alone:
          if (r.nextInt(4) == 0) {
            log.add('태그 지우기');
            tagGone = true;
            await h.engine.deleteTag(tag);
          } else {
            final next = '$tag+';
            log.add('태그 이름 $next');
            await h.engine.renameTag(tag, next);
            tag = next;
          }
        case 2 when shownAtPress == null:
          final title = '내${++n}';
          mine.add(title);
          log.add('제목 $title');
          await typeTitle('k', title);
        // 휴지통의 할 일은 다른 기기에도 없다.
        case 3 when !alone && server('k')['deleted_at'] == null:
          final title = '남${++n}';
          theirs.add(title);
          log.add('남 $title');
          other('k', {'title': title});
        case 4:
          log.add('pull');
          await pull();
        case 5 when shownAtPress == null:
          final open = (await local('k'))['status'] == 'open';
          log.add(open ? 'k 완료' : 'k 되돌리기');
          open
              ? await h.engine.completeTask('k')
              : await h.engine.reopenTask('k');
        case 6:
          final open = (await local('p'))['status'] == 'open';
          log.add(open ? 'p 완료' : 'p 되돌리기');
          open
              ? await h.engine.completeTask('p')
              : await h.engine.reopenTask('p');
        case 7:
          log.add('flush');
          h.clock.advance(const Duration(minutes: 5));
          await h.engine.flush(force: true);
        case 8 when !alone && !cut:
          log.add('응답 유실');
          lostRpc = true;
          h.remote.rpcLoseResponses = 1;
        case 9:
          log.add('수정 응답 유실');
          loseNextUpdateResponse();
        case 10 when !alone && server('k')['deleted_at'] == null:
          final content = '본${++n}';
          theirContents.add(content);
          log.add('남 $content');
          other('k', {'content': content});
        case 11 when !alone && server('k')['deleted_at'] == null:
          abandoned = true;
          log.add('남 포기');
          other('k', {'status': 'abandoned', 'completed_at': null});
        case 12 when !alone && server('k')['deleted_at'] == null:
          log.add('남 태그 뗌');
          other('k', {'tags': <String>[]});
      }
      await look();
    }

    Future<void> press() async {
      await look();
      shownAtPress = {...shown};
      log.add('k 삭제');
      await delete('k');
    }

    // 무작위만으로는 드문 처음: 끊긴 채 태그 작업을 눌렀는데 남이 이미 k 의 태그를 바꿔 두었다 (서버는 k 를 올리지 않는다).
    if (!alone && r.nextInt(3) == 0) {
      log.add('끊김');
      cut = true;
      offline();
      if (r.nextBool()) {
        log.add('태그 지우기 / 남이 k 에서 뗌');
        tagGone = true;
        await h.engine.deleteTag(tag);
        other('k', {'tags': <String>[]});
      } else {
        log.add('태그 이름 바꾸기 / 남이 k 에 새 이름');
        await h.engine.renameTag(tag, 'b');
        tag = 'b';
        other('k', {
          'tags': ['b'],
        });
      }
      await look();
      if (r.nextBool()) {
        log.add('pull');
        await pull();
        await look();
      }
    }

    final before = 2 + r.nextInt(8);
    for (var i = 0; i < before; i++) {
      await step();
    }
    await press();
    for (var i = 0; i < r.nextInt(4); i++) {
      await step();
    }
    online();
    h.remote.rpcLoseResponses = 0;
    await settle();

    String? judge(
      List<Object?> texts,
      List<QueueEntry> queue,
      Object? deleted,
    ) {
      if (queue.any((e) => e.isPending)) {
        return '대기열 남음';
      }
      final title = '${server('k')['title']}';
      final trashed = server('k')['deleted_at'] != null;
      if ((deleted != null) != trashed) {
        return '로컬과 서버 다름: deleted $deleted / $trashed';
      }
      if (trashed &&
          theirs.contains(title) &&
          !shownAtPress!.contains(title) &&
          !'$texts'.contains(title)) {
        return '보지 못한 남의 제목이 휴지통으로: $title';
      }
      final content = '${server('k')['content']}';
      if (trashed &&
          theirContents.contains(content) &&
          !shownAtPress!.contains(content) &&
          !'$texts'.contains(content)) {
        return '보지 못한 남의 본문이 휴지통으로: $content';
      }
      if (trashed &&
          abandoned &&
          server('k')['status'] == 'abandoned' &&
          !shownAtPress!.contains('abandoned')) {
        return '보지 못한 남의 포기가 휴지통으로';
      }
      // 남의 포기를 보지 못한 채 내 완료·되돌리기가 덮었으면 안내가 있어야 한다 (Q225).
      if (abandoned &&
          !shown.contains('abandoned') &&
          server('k')['status'] != 'abandoned' &&
          notices.isEmpty) {
        return '남의 포기를 안내 없이 덮음: ${server('k')['status']}';
      }
      for (final t in theirs) {
        if (!shown.contains(t) &&
            !'$texts'.contains(t) &&
            title != t &&
            t == theirs.last) {
          return '남의 마지막 제목이 없어짐: $t';
        }
      }
      if (alone && (!trashed || notices.isNotEmpty)) {
        return '거짓 취소: trashed=$trashed 안내=${notices.length} 유실=$lostRpc';
      }
      return null;
    }

    final bad = judge(
      await held(),
      await h.store.queueEntries(),
      (await local('k'))['deleted_at'],
    );
    await h.dispose();
    return bad == null ? null : '$bad\n    ${log.join(' / ')}';
  }

  for (final alone in [true, false]) {
    test('§8.3 무작위 순서 · 태그·완료·삭제 (${alone ? '기기 하나' : '다른 기기'})', () async {
      final bad = <int, String>{};
      for (var seed = 0; seed < _seeds; seed++) {
        try {
          final result = await randomRun(seed, alone: alone);
          if (result != null) {
            bad[seed] = result;
          }
        } on Object catch (e) {
          bad[seed] = '예외: $e';
        }
      }
      expect(
        bad,
        isEmpty,
        reason:
            '실패 ${bad.length}/$_seeds\n${[for (final e in bad.entries.take(6)) 'seed ${e.key}: ${e.value}'].join('\n')}',
      );
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
