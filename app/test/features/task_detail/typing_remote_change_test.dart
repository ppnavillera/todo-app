import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/fake_journal_storage.dart';

/// 치는 중에 다른 기기의 값이 들어올 때 (spec §5.2, 00 §8.3, Q210, 사람 결정 2026-12-25).
///
/// - 안 친 칸은 함께 저장하지 않고 새 값을 바로 보인다.
/// - 앱을 켠 채 치는 같은 칸은 내 글이 이기고, 덮이는 글은 보관하고 「다른 기기에서 바뀜」 을 한 번 알린다.
void main() {
  Duration d(int milliseconds) => Duration(milliseconds: milliseconds);

  TextEditingController controller(WidgetTester tester, Finder field) =>
      tester.widget<TextField>(field).controller!;

  /// 다른 기기가 서버 행을 바꾼다. [pull] 이면 이 기기가 당겨온다.
  Future<void> other(
    WidgetTester tester,
    AppTestBed bed,
    Map<String, Object?> fields, {
    String table = 'tasks',
    String id = 't1',
    bool pull = true,
  }) async {
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = bed.harness.remote.serverRow(table, id)!;
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    if (pull) {
      await tester.runAsync(bed.harness.engine.pull);
      await settle(tester);
    }
  }

  Future<List<SyncNotice>> listen(AppTestBed bed) async {
    final notices = <SyncNotice>[];
    bed.harness.engine.notices.listen(
      (n) => n.kind == SyncNoticeKind.changedElsewhere ? notices.add(n) : null,
    );
    return notices;
  }

  /// 보관한 글 (`held`) 가운데 [field] 의 것.
  Future<List<Object?>> held(
    WidgetTester tester,
    AppTestBed bed,
    String field,
  ) async => (await tester.runAsync(
    () async => [
      for (final entry in await bed.harness.store.queueEntries())
        if (entry.status == queueHeld &&
            (entry.payload['held']! as Map).containsKey(field))
          (entry.payload['held']! as Map)[field],
    ],
  ))!;

  Map<String, Object?> server(AppTestBed bed, [String id = 't1']) =>
      bed.harness.remote.serverTaskById(id)!;

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
    await settle(tester);
  }

  Future<AppTestBed> open(WidgetTester tester, {JournalDisk? disk}) async {
    final bed = await openDetailApp(
      tester,
      seed: disk == null ? null : (b) => b.journalStorage = disk.open(),
    );
    await openRow(tester, '장보기');
    return bed;
  }

  // ── 치는 중에 다른 칸이 바뀜: 친 칸 × 바뀐 칸 × 저장 길 ────────────────

  final typedFields = <String, ({Finder Function() finder, String value})>{
    'title': (finder: () => detailTitleField, value: '장보기 내일'),
    'content': (finder: () => detailBodyField, value: '우유와 빵'),
  };
  final changedFields = <String, Object?>{
    'title': '남의 제목',
    'content': '남의 본문',
    'priority': 5,
    'tags': ['남의태그'],
  };
  final paths = <String, Future<void> Function(WidgetTester, AppTestBed)>{
    '자동 저장': (tester, bed) async => advanceApp(tester, bed, d(5000)),
    '닫을 때': (tester, bed) async => pressEscape(tester),
    '뒤로 갈 때': (tester, bed) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await settle(tester);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
    },
  };

  for (final MapEntry(key: typed, value: spec) in typedFields.entries) {
    for (final MapEntry(key: changed, value: theirs) in changedFields.entries) {
      if (changed == typed) {
        continue;
      }
      for (final MapEntry(key: path, value: run) in paths.entries) {
        testWidgets('§8.3 Q210 $typed 를 치는 중에 $changed 가 바뀜 · $path: '
            '남의 값이 남고 안내·보관이 없다', (tester) async {
          final bed = await open(tester);
          final notices = await listen(bed);
          final field = spec.finder();
          await type(tester, field, spec.value);
          controller(tester, field).selection = const TextSelection.collapsed(
            offset: 2,
          );
          await other(tester, bed, {changed: theirs});

          expect(controller(tester, field).text, spec.value, reason: '치던 글');
          expect(
            controller(tester, field).selection,
            const TextSelection.collapsed(offset: 2),
            reason: '커서',
          );
          if (changed == 'title' || changed == 'content') {
            final untouched = changed == 'title'
                ? detailTitleField
                : detailBodyField;
            expect(controller(tester, untouched).text, theirs);
          }

          await run(tester, bed);
          await advanceApp(tester, bed, d(5000));

          expect(server(bed)[typed], spec.value);
          expect(server(bed)[changed], theirs);
          expect(notices, isEmpty);
          expect(await held(tester, bed, changed), isEmpty);
          await closeApp(tester, bed);
        });
      }
    }
  }

  testWidgets('§8.3 Q210 제목을 치는 중에 목록이 옮겨져도 옮긴 목록이 남는다', (tester) async {
    final bed = await open(tester);
    await type(tester, detailTitleField, '장보기 내일');
    await other(tester, bed, {'list_id': 'list-other'});
    await advanceApp(tester, bed, d(5000));
    expect(server(bed)['title'], '장보기 내일');
    expect(server(bed)['list_id'], 'list-other');
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 안 친 본문이 줄바꿈 모양만 달라도 함께 보내지 않는다', (tester) async {
    final bed = await openDetailApp(
      tester,
      seed: (b) =>
          b.harness.remote.serverTaskById('t1')!['content'] = '우유\r\n빵',
    );
    await openRow(tester, '장보기');
    await type(tester, detailTitleField, '장보기 내일');
    await advanceApp(tester, bed, d(5000));
    expect(server(bed)['content'], '우유\r\n빵');
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 비운 본문은 「바꾼 것」이라 보낸다', (tester) async {
    final bed = await open(tester);
    await type(tester, detailBodyField, '');
    await advanceApp(tester, bed, d(5000));
    expect(server(bed)['content'], '');
    expect(server(bed)['title'], '장보기');
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 저장이 끝나기 전에 원래 글로 되돌려 쳐도 되돌린 글이 남는다', (tester) async {
    final bed = await open(tester);
    await tester.tap(detailTitleField);
    await tester.pump();
    await tester.enterText(detailTitleField, '장보기 내일');
    bed.harness.scheduler.advance(d(150)); // 저장을 시작만 한다
    await tester.enterText(detailTitleField, '장보기');
    bed.harness.scheduler.advance(d(5000));
    await settle(tester, rounds: 12);
    await advanceApp(tester, bed, d(5000));
    expect(server(bed)['title'], '장보기');
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 안 친 본문을 당겨온 뒤 그 글로 되돌려 쳐도 저장한다', (tester) async {
    final bed = await open(tester);
    await type(tester, detailTitleField, '장보기 내일');
    await other(tester, bed, {'content': '남의 본문'});
    await advanceApp(tester, bed, d(5000));
    await type(tester, detailBodyField, '우유');
    await advanceApp(tester, bed, d(5000));
    expect(server(bed)['content'], '우유');
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 제목을 치는 중에 본문을 당겨와도 치던 글 기록에는 제목만 있다', (tester) async {
    final disk = JournalDisk();
    final bed = await open(tester, disk: disk);
    await type(tester, detailTitleField, '장보기 내일');
    await other(tester, bed, {'content': '남의 본문'});
    await tester.enterText(detailTitleField, '장보기 모레');
    await tester.pump();
    expect([for (final k in disk.data.keys) k.split('|').last], ['title']);
    await advanceApp(tester, bed, d(5000));
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 저장한 뒤에도 그 칸에서 계속 치는 중이면 글이 갈아 끼워지지 않는다', (
    tester,
  ) async {
    final bed = await open(tester);
    final notices = await listen(bed);
    await type(tester, detailTitleField, '장보기 내');
    await advanceApp(tester, bed, d(5000));
    await other(tester, bed, {'title': '남의 제목'});
    expect(controller(tester, detailTitleField).text, '장보기 내');

    await tester.enterText(detailTitleField, '장보기 내일');
    await advanceApp(tester, bed, d(5000));
    expect(server(bed)['title'], '장보기 내일');
    expect(await held(tester, bed, 'title'), ['남의 제목']);
    expect(notices, hasLength(1));
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 더 치지 않고 칸을 벗어나면 새 값이 보인다', (tester) async {
    final bed = await open(tester);
    await type(tester, detailTitleField, '장보기 내');
    await advanceApp(tester, bed, d(5000));
    await other(tester, bed, {'title': '남의 제목'});
    await tester.tap(detailBodyField);
    await settle(tester);
    expect(controller(tester, detailTitleField).text, '남의 제목');
    expect(server(bed)['title'], '남의 제목');
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 커서만 둔 칸은 새 값이 바로 보인다', (tester) async {
    final bed = await open(tester);
    await tester.tap(detailTitleField);
    await tester.pump();
    await other(tester, bed, {'title': '남'});
    expect(controller(tester, detailTitleField).text, '남');
    await closeApp(tester, bed);
  });

  // ── 치는 같은 칸: 내 글이 이기고, 덮이는 글은 보관·안내 ──────────────

  for (final MapEntry(key: field, value: spec) in typedFields.entries) {
    for (final MapEntry(key: path, value: run) in paths.entries) {
      testWidgets(
        '§8.3 Q210 같은 $field · 당겨온 뒤 저장 · $path: 내 글, 남의 글 보관·안내 1번',
        (tester) async {
          final bed = await open(tester);
          final notices = await listen(bed);
          await type(tester, spec.finder(), spec.value);
          await other(tester, bed, {field: changedFields[field]});
          expect(controller(tester, spec.finder()).text, spec.value);
          await run(tester, bed);
          await advanceApp(tester, bed, d(5000));
          expect(server(bed)[field], spec.value);
          expect(await held(tester, bed, field), [changedFields[field]]);
          expect(notices, hasLength(1));
          await closeApp(tester, bed);
        },
      );
    }

    testWidgets(
      '§8.3 Q210 같은 $field · version 충돌 뒤 다시 적용: 내 글, 남의 글 보관·안내 1번',
      (tester) async {
        final bed = await open(tester);
        final notices = await listen(bed);
        await type(tester, spec.finder(), spec.value);
        await other(tester, bed, {field: changedFields[field]}, pull: false);
        await advanceApp(tester, bed, d(5000));
        expect(server(bed)[field], spec.value);
        expect(await held(tester, bed, field), [changedFields[field]]);
        expect(notices, hasLength(1));
        await closeApp(tester, bed);
      },
    );

    testWidgets('§8.3 Q210 같은 $field · 연속 자동 저장은 안내를 되풀이하지 않고, 새 글은 새로 보관한다', (
      tester,
    ) async {
      final bed = await open(tester);
      final notices = await listen(bed);
      await type(tester, spec.finder(), spec.value);
      await other(tester, bed, {field: changedFields[field]});
      for (var i = 1; i <= 3; i++) {
        await tester.enterText(spec.finder(), '${spec.value}$i');
        await advanceApp(tester, bed, d(5000));
      }
      expect(await held(tester, bed, field), [changedFields[field]]);
      expect(notices, hasLength(1));

      await other(tester, bed, {field: '또 남의 글'});
      for (var i = 4; i <= 5; i++) {
        await tester.enterText(spec.finder(), '${spec.value}$i');
        await advanceApp(tester, bed, d(5000));
      }
      expect(server(bed)[field], '${spec.value}5');
      expect(await held(tester, bed, field), [changedFields[field], '또 남의 글']);
      expect(notices, hasLength(2));
      await closeApp(tester, bed);
    });

    testWidgets('§8.3 Q210 같은 $field · 남의 글이 비었거나 내 글과 같으면 보관·안내가 없다', (
      tester,
    ) async {
      final bed = await open(tester);
      final notices = await listen(bed);
      await type(tester, spec.finder(), spec.value);
      await other(tester, bed, {field: ''});
      await advanceApp(tester, bed, d(5000));
      await tester.enterText(spec.finder(), '${spec.value}!');
      await other(tester, bed, {field: '${spec.value}!'});
      await advanceApp(tester, bed, d(5000));
      expect(await held(tester, bed, field), isEmpty);
      expect(notices, isEmpty);
      await closeApp(tester, bed);
    });
  }

  for (final wide in const [false, true]) {
    testWidgets(
      '§8.3 Q210 「다른 기기에서 바뀜」이 ${wide ? '넓은 화면에서는 패널 옆에 바로' : '좁은 화면에서는 상세를 닫으면'} 보인다',
      (tester) async {
        final bed = await openDetailApp(
          tester,
          size: wide ? const Size(1400, 900) : const Size(500, 900),
        );
        await openRow(tester, '장보기');
        await type(tester, detailTitleField, '장보기 내일');
        await other(tester, bed, {'title': '남의 제목'});
        await advanceApp(tester, bed, d(5000));
        if (!wide) {
          await pressEscape(tester);
        }
        expect(find.text('다른 기기에서 바뀜'), findsOneWidget);
        await closeApp(tester, bed);
      },
    );
  }

  testWidgets('§8.3 Q210 같은 본문을 비우는 저장도 남의 글을 보관한다', (tester) async {
    final bed = await open(tester);
    final notices = await listen(bed);
    await type(tester, detailBodyField, '');
    await other(tester, bed, {'content': '남의 본문'});
    await advanceApp(tester, bed, d(5000));
    expect(server(bed)['content'], '');
    expect(await held(tester, bed, 'content'), ['남의 본문']);
    expect(notices, hasLength(1));
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 끊긴 채 여러 번 저장한 뒤 충돌해도 안내는 1번이다', (tester) async {
    final bed = await open(tester);
    final notices = await listen(bed);
    bed.harness.remote.rejectUpdateFor['t1'] = const RemoteException.network();
    for (final text in const ['가', '가나', '가나다']) {
      await type(tester, detailTitleField, text);
      await advanceApp(tester, bed, d(5000));
    }
    await other(tester, bed, {'title': '남의 제목'}, pull: false);
    bed.harness.remote.rejectUpdateFor.clear();
    await advanceApp(tester, bed, const Duration(minutes: 10));
    await settle(tester, rounds: 12);
    expect(server(bed)['title'], '가나다');
    expect(await held(tester, bed, 'title'), ['남의 제목']);
    expect(notices, hasLength(1));
    await closeApp(tester, bed);
  });
}
