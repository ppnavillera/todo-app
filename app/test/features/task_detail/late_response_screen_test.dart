import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/sync/sync_notice.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 상세 화면에서의 「내 저장의 응답이 늦는 사이 남의 글이 당겨옴」 (00 §8.3, 3C C1). 결과는 「가」.
void main() {
  testWidgets('§8.3 본문 저장의 응답이 늦는 사이 남의 본문이 당겨지고 이어서 침: 내 글, 남의 글은 보관·안내', (
    tester,
  ) async {
    final bed = await openChecklistApp(
      tester,
      size: const Size(1400, 900),
      seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']),
    );
    await openRow(tester, '준비물');
    final notices = <SyncNoticeKind>[];
    bed.harness.engine.notices.listen((n) => notices.add(n.kind));
    final remote = bed.harness.remote;

    Future<void> type(String text) async {
      await tester.tap(detailBodyField);
      await tester.pump();
      await tester.enterText(detailBodyField, text);
      await tester.pump();
      await settle(tester);
      await advanceApp(tester, bed, const Duration(seconds: 3));
    }

    Future<void> pull() async {
      await tester.runAsync(bed.harness.engine.pull);
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
    }

    remote.applyThenHangUpdates = 1;
    await type('내 글 1');
    expect(remote.serverTaskById('c1')!['content'], '내 글 1');
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = remote.serverTaskById('c1')!;
    row
      ..['content'] = '남의 글'
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = remote.nowText;
    await pull();
    await type('내 글 1 그리고 2');
    remote.hung.single.complete();
    await settle(tester);
    await advanceApp(tester, bed, const Duration(seconds: 5));
    await pull();

    final kept = (await tester.runAsync(
      () async => [
        for (final e in await bed.harness.store.queueEntries())
          if (e.status == queueHeld) (e.payload['held']! as Map)['content'],
      ],
    ))!;
    expect(remote.serverTaskById('c1')!['content'], '내 글 1 그리고 2');
    expect(kept, ['남의 글']);
    expect(notices, [SyncNoticeKind.changedElsewhere]);
    await closeApp(tester, bed);
  });
}
