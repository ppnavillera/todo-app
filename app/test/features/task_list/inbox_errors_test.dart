import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';

import '../../support/app_harness.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 로컬 저장소 가짜: 켜 두면 쓰기 트랜잭션이 던지고, 지정한 읽기 스트림이 오류를 낸다 (스프린트 3 단계 1, 1T 권장 수정 1).
class FailingStore extends DriftLocalStore {
  FailingStore() : super(AppDatabase(NativeDatabase.memory()));

  bool failWrites = false;
  bool failInboxStream = false;
  bool failTaskStream = false;
  bool failSyncErrorStream = false;

  @override
  Future<T> transaction<T>(Future<T> Function() action) {
    if (failWrites) {
      throw StateError('저장소 오류');
    }
    return super.transaction(action);
  }

  @override
  Stream<LocalList?> watchInbox() => failInboxStream ? Stream.error(StateError('읽기 오류')) : super.watchInbox();

  @override
  Stream<List<LocalTask>> watchTasks(String listId) =>
      failTaskStream ? Stream.error(StateError('읽기 오류')) : super.watchTasks(listId);

  @override
  Stream<String?> watchSyncError() => failSyncErrorStream ? Stream.error(StateError('읽기 오류')) : super.watchSyncError();
}

Future<(AppTestBed, FailingStore)> open(WidgetTester tester, {void Function(FailingStore s)? before, bool withTask = false}) async {
  final store = FailingStore();
  before?.call(store);
  final bed = AppTestBed(signedInUserId: 'user-a', harness: SyncHarness.create(store: store));
  await tester.runAsync(() async {
    bed.harness.remote.addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'));
    if (withTask) {
      bed.harness.remote.addTask(serverTask(id: 't1', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '지울 글'));
    }
  });
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return (bed, store);
}

void main() {
  testWidgets('3단계 1 · 1T 권장 수정 1 · spec §5.2: 만들기가 저장소 오류로 던져도 예외로 번지지 않고 저장 오류 줄이 보이며 입력 글은 남는다', (tester) async {
    final (bed, store) = await open(tester);
    store.failWrites = true;

    await tester.enterText(find.byType(TextField), '장보기');
    await tester.tap(find.widgetWithText(FilledButton, '추가'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(semanticsStarting('저장 오류'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, '장보기');
    store.failWrites = false;
    await closeApp(tester, bed);
  });

  testWidgets('3단계 1 · 1T 권장 수정 1 · spec §5.11.7: 삭제가 저장소 오류로 던져도 예외로 번지지 않고 저장 오류 줄이 보인다', (tester) async {
    final (bed, store) = await open(tester, withTask: true);
    expect(find.text('지울 글'), findsOneWidget);
    store.failWrites = true;

    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(semanticsStarting('저장 오류'), findsOneWidget);
    store.failWrites = false;
    await closeApp(tester, bed);
  });

  for (final (name, set) in <(String, void Function(FailingStore))>[
    ('watchInbox', (s) => s.failInboxStream = true),
    ('watchTasks', (s) => s.failTaskStream = true),
    ('watchSyncError', (s) => s.failSyncErrorStream = true),
  ]) {
    testWidgets('3단계 1 · 1T 권장 수정 1 · B-flutter §4.3: $name 스트림이 오류를 내도 화면이 죽지 않고 저장 오류 줄이 보인다', (tester) async {
      final (bed, _) = await open(tester, before: set);

      expect(tester.takeException(), isNull);
      expect(semanticsStarting('저장 오류'), findsWidgets);
      await closeApp(tester, bed);
    });
  }
}
