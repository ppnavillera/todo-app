import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 00 §8.3 Q179: 다시 연 직후 첫 보내기에서 진 글의 안내가 화면까지 닿는다 (안내 스트림은 화면이 듣기 전 것을 버린다).
void main() {
  for (final wide in const [false, true]) {
    testWidgets(
      '§8.3 Q179 다시 연 직후의 「다른 기기에서 바뀜」이 ${wide ? '넓은' : '좁은'} 화면의 `동기화 안내` 줄에 보인다',
      (tester) async {
        tester.view.physicalSize = wide
            ? const Size(1400, 900)
            : const Size(400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final before = SyncHarness.create();
        late SyncHarness after;
        await tester.runAsync(() async {
          await before.seedInbox();
          before.remote.addTask(
            serverTask(
              id: 'x',
              changedAt: '2026-11-10T08:30:00.000000+00:00',
              title: '가',
            ),
          );
          await before.engine.pull();
          await before.engine.idle();
          before.remote.rejectUpdateFor['x'] = const RemoteException.network();
          await before.engine.updateTask('x', {'title': '친 글'}, autosave: true);
          await before.engine.idle();
          before.engine.dispose();
          before.remote.rejectUpdateFor.clear();
          final row = before.remote.serverTaskById('x')!;
          row
            ..['title'] = '남의 글'
            ..['version'] = 2
            ..['changed_at'] = before.remote.nowText;
          after = SyncHarness.create(
            store: before.store,
            remote: before.remote,
            clock: before.clock,
            scheduler: before.scheduler,
          );
        });
        final bed = AppTestBed(signedInUserId: 'user-a', harness: after);
        await tester.pumpWidget(TodoApp(services: bed.services));
        await settle(tester, rounds: 12);

        expect(after.remote.serverTaskById('x')!['title'], '남의 글');
        expect(semanticsStarting('동기화 안내'), findsOneWidget);
        expect(find.text('다른 기기에서 바뀜'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeApp(tester, bed);
      },
    );
  }
}
