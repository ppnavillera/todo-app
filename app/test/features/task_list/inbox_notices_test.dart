import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/storage_mode.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/fake_send_lock.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 받은편지함 임시 화면의 안내·표시 (스프린트 3 단계 7, 문구는 Q61 임시): `동기화 안내` 줄, `오프라인 사용 불가` 표시,
/// 보이지 않는 `동기화 보내기 담당/대기 탭` 노드.
Future<AppTestBed> openWith(WidgetTester tester, SyncHarness harness) async {
  final bed = AppTestBed(signedInUserId: 'user-a', harness: harness);
  await tester.runAsync(() async {
    harness.remote
      ..addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'))
      ..addTask(serverTask(id: 'x', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '고칠 글', version: 1));
  });
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return bed;
}

SyncHarness memoryHarness() => SyncHarness.create(
      store: DriftLocalStore(AppDatabase(NativeDatabase.memory()), mode: LocalStorageMode(inMemory: true)),
    );

void main() {
  testWidgets('00 §8.3 다른 기기에서 먼저 바뀐 필드를 고치면 `동기화 안내` 줄에 「다른 기기에서 바뀜」이 보이고 `동기화 오류` 줄은 없다', (tester) async {
    final bed = await openWith(tester, SyncHarness.create());
    expect(semanticsStarting('동기화 안내'), findsNothing);
    // 다른 기기가 먼저 priority 를 3 으로 올렸다 (아직 당겨오지 않았다). 화면이 DB 를 지켜보는 중이라 settle 로 돌린다.
    bed.harness.remote.serverTaskById('x')!
      ..['priority'] = 3
      ..['version'] = 2
      ..['changed_at'] = bed.harness.remote.nowText;
    unawaited(bed.harness.engine.updateTask('x', {'priority': 1}));
    await settle(tester, rounds: 12);

    expect(semanticsStarting('동기화 안내'), findsOneWidget);
    expect(find.text('다른 기기에서 바뀜'), findsOneWidget);
    expect(semanticsStarting('동기화 오류'), findsNothing);
    expect(tester.takeException(), isNull);
    await closeApp(tester, bed);
  });

  testWidgets('B-flutter §4.3 Q62 메모리 모드에서 보내기가 실패하면 `동기화 안내` 줄에 「저장하지 못했습니다」(Q61 임시)가 보이고 만든 글이 사라진다', (tester) async {
    final bed = await openWith(tester, memoryHarness());
    await tester.runAsync(() async => bed.harness.remote.insertErrors.add(const RemoteException.network()));

    await tester.enterText(find.byType(TextField), '저장 못 할 글');
    await tester.tap(find.widgetWithText(FilledButton, '추가'));
    await settle(tester);

    expect(semanticsStarting('동기화 안내'), findsOneWidget);
    expect(find.text('저장하지 못했습니다'), findsOneWidget);
    expect(find.text('저장 못 할 글'), findsNothing, reason: '로컬이 되돌아갔다');
    await closeApp(tester, bed);
  });

  testWidgets('B-flutter §4.3 저장소가 비영속이면 `오프라인 사용 불가` 표시가 있고 영속이면 없다', (tester) async {
    final memory = await openWith(tester, memoryHarness());
    expect(semantics('오프라인 사용 불가'), findsOneWidget);
    expect(find.text('오프라인 사용 불가'), findsOneWidget);
    await closeApp(tester, memory);

    final persistent = await openWith(tester, SyncHarness.create());
    expect(semantics('오프라인 사용 불가'), findsNothing);
    expect(find.text('오프라인 사용 불가'), findsNothing);
    await closeApp(tester, persistent);
  });

  testWidgets('00 §8.1 Q33 Q63 웹 영속 모드(탭 사이 잠금)에서만 보내기 담당/대기 노드가 있고 한 탭은 담당, 다른 탭은 대기다', (tester) async {
    final arbiter = FakeLockArbiter();
    // 다른 탭이 이미 권한을 쥐고 있다: 이 화면의 엔진은 대기 탭이다.
    final holder = arbiter.lockFor('todo-send-queue:user-a')..acquire(onGranted: () {}, onRevoked: () {});
    final waiting = await openWith(tester, SyncHarness.create(sendLock: arbiter.lockFor('todo-send-queue:user-a')));
    expect(semantics('동기화 보내기 대기 탭'), findsOneWidget);
    expect(semantics('동기화 보내기 담당 탭'), findsNothing);

    await tester.runAsync(holder.release);
    await settle(tester);
    expect(semantics('동기화 보내기 담당 탭'), findsOneWidget, reason: '이어받아 담당 탭이 됐다');
    expect(semantics('동기화 보내기 대기 탭'), findsNothing);
    await closeApp(tester, waiting);
  });

  testWidgets('B-flutter §4.3 Q63 (4) 메모리 모드와 안드로이드(조율하지 않는 잠금)에는 담당/대기 노드 자체가 없다', (tester) async {
    final memory = await openWith(tester, SyncHarness.create(
      store: DriftLocalStore(AppDatabase(NativeDatabase.memory()), mode: LocalStorageMode(inMemory: true)),
      sendLock: FakeLockArbiter().lockFor('todo-send-queue:user-a'),
    ));
    expect(semantics('동기화 보내기 담당 탭'), findsNothing);
    expect(semantics('동기화 보내기 대기 탭'), findsNothing);
    await closeApp(tester, memory);

    final plain = await openWith(tester, SyncHarness.create());
    expect(semantics('동기화 보내기 담당 탭'), findsNothing);
    expect(semantics('동기화 보내기 대기 탭'), findsNothing);
    await closeApp(tester, plain);
  });
}
