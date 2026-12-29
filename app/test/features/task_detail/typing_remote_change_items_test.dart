import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 치던 체크 항목·상세의 모드 전환에서 남의 글·내 글을 지우지 않기 (00 §8.3, Q210, 사람 결정 2026-12-25).
void main() {
  Duration d(int milliseconds) => Duration(milliseconds: milliseconds);

  Future<void> other(
    WidgetTester tester,
    AppTestBed bed,
    String table,
    String id,
    Map<String, Object?> fields,
  ) async {
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = bed.harness.remote.serverRow(table, id)!;
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester);
  }

  List<SyncNotice> listen(AppTestBed bed) {
    final notices = <SyncNotice>[];
    bed.harness.engine.notices.listen(
      (n) => n.kind == SyncNoticeKind.changedElsewhere ? notices.add(n) : null,
    );
    return notices;
  }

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

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
    await settle(tester);
  }

  Future<AppTestBed> openChecklist(WidgetTester tester) async {
    final bed = await openChecklistApp(
      tester,
      size: const Size(1400, 900),
      seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']),
    );
    await openRow(tester, '준비물');
    return bed;
  }

  String itemTitle(AppTestBed bed, String id) =>
      '${bed.harness.remote.serverRow('checklist_items', id)!['title']}';

  testWidgets('§8.3 Q210 치던 항목이 아닌 항목·제목이 바뀌면 그대로 남는다', (tester) async {
    final bed = await openChecklist(tester);
    final notices = listen(bed);
    await type(tester, itemFields.first, '두유');
    await other(tester, bed, 'checklist_items', 'c1-i1', {'title': '호밀빵'});
    await other(tester, bed, 'tasks', 'c1', {'title': '남의 제목'});
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await advanceApp(tester, bed, d(5000));
    expect(itemTitle(bed, 'c1-i0'), '두유');
    expect(itemTitle(bed, 'c1-i1'), '호밀빵');
    expect(bed.harness.remote.serverTaskById('c1')!['title'], '남의 제목');
    expect(notices, isEmpty);
    await closeApp(tester, bed);
  });

  for (final (name, save) in [
    (
      'Enter',
      (WidgetTester tester) =>
          tester.testTextInput.receiveAction(TextInputAction.done),
    ),
    ('닫을 때', pressEscape),
  ]) {
    testWidgets('§8.3 Q210 같은 항목 · $name: 내 글, 남의 글 보관·안내 1번', (tester) async {
      final bed = await openChecklist(tester);
      final notices = listen(bed);
      await type(tester, itemFields.first, '두유');
      await other(tester, bed, 'checklist_items', 'c1-i0', {'title': '저지방 우유'});
      await save(tester);
      await advanceApp(tester, bed, d(5000));
      expect(itemTitle(bed, 'c1-i0'), '두유');
      expect(await held(tester, bed, 'title'), ['저지방 우유']);
      expect(notices, hasLength(1));
      await closeApp(tester, bed);
    });
  }

  testWidgets('§8.3 Q215 보내지 못한 항목 글이 version 충돌을 만나면: 내 글, 남의 글 보관·안내 1번', (
    tester,
  ) async {
    final bed = await openChecklist(tester);
    final notices = listen(bed);
    bed.harness.remote.rejectUpdateFor['c1-i0'] = const RemoteException.network();
    await type(tester, itemFields.first, '두유');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await advanceApp(tester, bed, d(500));
    // 당겨오지 않은 채 다른 기기가 고쳤다: 다시 보낼 때 version 충돌이 난다.
    final row = bed.harness.remote.serverRow('checklist_items', 'c1-i0')!;
    row
      ..['title'] = '저지방 우유'
      ..['version'] = (row['version']! as int) + 1;
    bed.harness.remote.rejectUpdateFor.clear();
    await advanceApp(tester, bed, const Duration(minutes: 10));
    await settle(tester, rounds: 12);
    expect(itemTitle(bed, 'c1-i0'), '두유');
    expect(await held(tester, bed, 'title'), ['저지방 우유']);
    expect(notices, hasLength(1));
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 같은 항목을 비워 지울 때도 남의 글을 보관한다', (tester) async {
    final bed = await openChecklist(tester);
    final notices = listen(bed);
    await type(tester, itemFields.first, '');
    await other(tester, bed, 'checklist_items', 'c1-i0', {'title': '저지방 우유'});
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await advanceApp(tester, bed, d(5000));
    expect(await held(tester, bed, 'title'), ['저지방 우유']);
    expect(notices, hasLength(1));
    await closeApp(tester, bed);
  });

  testWidgets('§5.4 Q210 저장 전 본문이 있는 채 글 모드로 바꿔도 항목이 본문에 남는다', (tester) async {
    final bed = await openChecklist(tester);
    await type(tester, detailBodyField, '메모');
    await tester.tap(semantics('텍스트로 변환'));
    await settle(tester);
    await advanceApp(tester, bed, d(5000));
    final content = '${bed.harness.remote.serverTaskById('c1')!['content']}';
    expect(content, '메모\n우유\n빵');
    expect(
      tester.widget<TextField>(detailBodyField).controller!.text,
      '메모\n우유\n빵',
    );
    await closeApp(tester, bed);
  });
}
