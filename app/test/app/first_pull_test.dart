import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../support/app_harness.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

/// Q79 (4A-1 계약 단계 2, A18·A19·A20): 이 기기에 그 계정의 기본함 행이 아직 없을 때의 틀, 실패 안내와 「다시 시도」, 로컬 먼저.
void main() {
  Finder addButton() => find.byType(FloatingActionButton);

  testWidgets('00 §8.1 Q79 기본함 행이 아직 없으면 제목 「기본함」 틀 + 「불러오는 중…」, 「+」는 비활성, 「설정」은 쓸 수 있고 「목록 불러옴」은 없다', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    final gate = bed.harness.remote.fetchGate = Completer<void>();
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    expect(semantics('받은편지함 화면'), findsOneWidget);
    expect(find.text('기본함'), findsOneWidget);
    expect(find.text('불러오는 중…'), findsOneWidget);
    expect(tester.widget<FloatingActionButton>(addButton()).onPressed, isNull);
    expect(semantics('설정'), findsOneWidget);
    expect(semantics('목록 불러옴'), findsNothing, reason: '그 목록의 로컬 데이터를 읽은 뒤에만 있다');
    expect(find.byKey(const Key('first-pull-failed')), findsNothing);
    expect(semantics('다시 시도'), findsNothing);

    gate.complete();
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 Q79 당겨오기가 끝나지 않는 동안에는 시간이 흘러도 실패로 판정하지 않는다 (시간 제한 없음)', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    final gate = bed.harness.remote.fetchGate = Completer<void>();
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);
    await tester.pump(const Duration(minutes: 5));
    await settle(tester);

    expect(find.text('불러오는 중…'), findsOneWidget);
    expect(find.byKey(const Key('first-pull-failed')), findsNothing);
    expect(semantics('다시 시도'), findsNothing);

    gate.complete();
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 Q79 · A18 첫 당겨오기가 실패하면 실패 안내와 「다시 시도」, 「+」는 비활성, 「설정」은 됨 → 「다시 시도」로 복구하면 목록과 「목록 불러옴」', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    await tester.runAsync(() async {
      bed.harness.remote.addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'));
      bed.harness.remote.addTask(serverTask(id: 'a', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '서버의 할 일'));
      bed.harness.remote.fetchErrors.add(const RemoteException.network());
    });
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    expect(find.byKey(const Key('first-pull-failed')), findsOneWidget);
    expect(find.text('목록을 불러오지 못했습니다.'), findsOneWidget);
    expect(find.text('불러오는 중…'), findsNothing);
    expect(semantics('다시 시도'), findsOneWidget);
    expect(tester.widget<FloatingActionButton>(addButton()).onPressed, isNull);
    expect(semantics('설정'), findsOneWidget);
    expect(semantics('목록 불러옴'), findsNothing);
    expect(bed.harness.engine.pullFailed, isTrue);

    await tester.tap(semantics('다시 시도'));
    await settle(tester);

    expect(find.byKey(const Key('first-pull-failed')), findsNothing);
    expect(semantics('다시 시도'), findsNothing);
    expect(find.text('서버의 할 일'), findsOneWidget);
    expect(semantics('목록 불러옴'), findsOneWidget);
    expect(tester.widget<FloatingActionButton>(addButton()).onPressed, isNotNull);
    expect(bed.harness.engine.pullFailed, isFalse);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 Q79 자동 재시도(기존)는 실패 안내가 보이는 동안에도 계속된다: 재시도 시간이 지나면 저절로 복구된다', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    await tester.runAsync(() async {
      bed.harness.remote.addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'));
      bed.harness.remote.fetchErrors.add(const RemoteException.network());
    });
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);
    expect(find.byKey(const Key('first-pull-failed')), findsOneWidget);

    await tester.runAsync(() async {
      bed.harness.scheduler.advance(const Duration(minutes: 1));
      await bed.harness.engine.idle();
    });
    await settle(tester);
    expect(find.byKey(const Key('first-pull-failed')), findsNothing);
    expect(semantics('목록 불러옴'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 Q79 · A20 로컬 행이 있으면 당겨오기가 끝나지 않아도 네트워크를 기다리지 않고 바로 그린다 (첫 프레임 뒤 pump 만으로)', (tester) async {
    final before = SyncHarness.create();
    await tester.runAsync(() async {
      await before.seedInbox();
      before.remote.addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '로컬에 있는 할 일'));
      await before.engine.pull();
      await before.engine.idle();
      before.engine.dispose();
    });
    final harness = SyncHarness.create(store: before.store, remote: before.remote, clock: before.clock);
    final gate = harness.remote.fetchGate = Completer<void>(); // 서버가 응답하지 않는다
    final bed = AppTestBed(signedInUserId: 'user-a', harness: harness);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    expect(find.text('로컬에 있는 할 일'), findsOneWidget);
    expect(semantics('목록 불러옴'), findsOneWidget);
    expect(find.text('불러오는 중…'), findsNothing);
    expect(tester.widget<FloatingActionButton>(addButton()).onPressed, isNotNull);
    gate.complete();
    await closeApp(tester, bed);
  });
}
