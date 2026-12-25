import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 5A 계약 4.6 · A48 (spec §1·§4.1·§7.4): 설정의 「Pro 사용」 스위치.
void main() {
  const description = '시험용 전환입니다. 실제 결제는 일어나지 않습니다.';
  const offline = '연결되어 있을 때 바꿀 수 있습니다.';

  Future<AppTestBed> openSettings(WidgetTester tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    bed.harness.remote.installSetPlan();
    await tester.runAsync(() async {
      bed.harness.remote.addList(
        serverList(
          id: SyncHarness.inboxId,
          changedAt: '2026-11-10T08:00:00.000000+00:00',
        ),
      );
      bed.harness.remote.tables['entitlements']!.add(
        tableRow(
          'entitlements',
          'e1',
          changedAt: '2026-11-10T08:00:07.000000+00:00',
          extra: {'plan': 'free'},
        ),
      );
    });
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);
    await tester.tap(semantics('설정'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    return bed;
  }

  bool switchValue(WidgetTester tester) =>
      tester.widget<Switch>(find.byType(Switch)).value;

  testWidgets(
    '§4.1 A48 설명이 보이고, 누르면 Pro 가 켜지고 다시 누르면 꺼진다 (접근성 이름 「Pro 사용」, toggled)',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      final bed = await openSettings(tester);
      expect(find.text(description), findsOneWidget);
      expect(switchValue(tester), isFalse);
      expect(
        tester.getSemantics(semantics('Pro 사용')),
        isSemantics(label: 'Pro 사용', hasToggledState: true, isToggled: false),
      );

      await tester.tap(semantics('Pro 사용'));
      await settle(tester);
      expect(switchValue(tester), isTrue);
      expect(
        tester.getSemantics(semantics('Pro 사용')),
        isSemantics(isToggled: true),
      );
      expect(bed.harness.remote.tables['entitlements']!.single['plan'], 'pro');
      expect(find.text(offline), findsNothing);

      await tester.tap(semantics('Pro 사용'));
      await settle(tester);
      expect(switchValue(tester), isFalse);
      expect(bed.harness.remote.tables['entitlements']!.single['plan'], 'free');
      await closeApp(tester, bed);
      semanticsHandle.dispose();
    },
  );

  testWidgets('§4.1 A48 오프라인이면 스위치는 그대로이고 안내가 보인다. 다시 눌러 성공하면 안내가 사라진다', (
    tester,
  ) async {
    final bed = await openSettings(tester);
    bed.harness.remote.rpcErrors.add(const RemoteException.network('offline'));

    await tester.tap(semantics('Pro 사용'));
    await settle(tester);
    expect(switchValue(tester), isFalse);
    expect(find.text(offline), findsOneWidget);

    await tester.tap(semantics('Pro 사용'));
    await settle(tester);
    expect(switchValue(tester), isTrue);
    expect(find.text(offline), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§4.1 A48 다른 곳에서 바꾼 plan 은 당겨온 뒤 스위치에 보인다', (tester) async {
    final bed = await openSettings(tester);
    bed.harness.remote.rpcHandlers['set_plan']!({'p_new_plan': 'pro'});

    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester);

    expect(switchValue(tester), isTrue);
    await closeApp(tester, bed);
  });
}
