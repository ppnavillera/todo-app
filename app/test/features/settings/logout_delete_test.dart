import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_services.dart';
import 'package:todo_app/app/home_shell.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/app/sync_session.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 설정 화면의 로그아웃과 삭제 대기 (6A D5, 결A12).
Future<void> _press(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await settle(tester, rounds: 10);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester, rounds: 10);
}

/// 둘을 지우고 설정 화면으로 간다. 설정 화면이 뜨면 최근 묶음(책 반납)은 확정되고 앞의 것(장보기)은 대기한다.
Future<(AppTestBed, SyncSession)> _deleteTwoThenSettings(
  WidgetTester tester,
) async {
  final bed = await openDetailApp(tester, size: const Size(900, 900));
  final session = ProviderScope.containerOf(
    tester.element(find.byType(HomeShell)),
  ).read(syncSessionProvider);
  await _press(tester, semantics('장보기 삭제'));
  await _press(tester, semantics('책 반납 삭제'));
  await _press(tester, semantics('설정'));
  expect(_deletedAt(bed, 't2'), isNotNull);
  expect(_deletedAt(bed, 't1'), isNull);
  return (bed, session);
}

Object? _deletedAt(AppTestBed bed, String id) =>
    bed.harness.remote.serverTaskById(id)!['deleted_at'];

Finder get _logout => find.text(str.logoutButton);

void main() {
  testWidgets('§5.11.7 D5 로그아웃하면 남은 묶음을 보낸 뒤에 끊는다', (tester) async {
    final (bed, _) = await _deleteTwoThenSettings(tester);
    await _press(tester, _logout);
    expect(bed.auth.signOutCalls, 1);
    expect(_deletedAt(bed, 't1'), isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('§1 D5 로그아웃 확인에서 「취소」면 확정하지 않는다', (tester) async {
    final (bed, session) = await _deleteTwoThenSettings(tester);
    session.checklistAddDrafts['t3'] = '남은 글';
    await _press(tester, _logout);
    await _press(tester, semantics(str.a11yLogoutUnsavedCancel));
    expect(bed.auth.signOutCalls, 0);
    expect(_deletedAt(bed, 't1'), isNull);
    expect(session.actions.hiddenIds, {'t1'});
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(_deletedAt(bed, 't1'), isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('§1 D5 지운 할 일의 「항목 추가」 글만 남았으면 묻지 않고 로그아웃한다', (tester) async {
    final (bed, session) = await _deleteTwoThenSettings(tester);
    session.checklistAddDrafts['t1'] = '지운 것의 글';
    await _press(tester, _logout);
    expect(find.text(str.logoutUnsavedTitle), findsNothing);
    expect(bed.auth.signOutCalls, 1);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 D5 보내기가 끝나지 않아도 시간이 지나면 로그아웃한다', (tester) async {
    final (bed, _) = await _deleteTwoThenSettings(tester);
    final gate = Completer<void>();
    bed.harness.remote.trashGate = gate;
    await _press(tester, _logout);
    expect(bed.auth.signOutCalls, 0, reason: '한 번 보내기를 기다린다');
    await tester.pump(const Duration(milliseconds: logoutSendTimeoutMs));
    await settle(tester, rounds: 10);
    expect(bed.auth.signOutCalls, 1);
    gate.complete();
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 D5 세션이 만료되면 대기 묶음이 대기열에 든 뒤 닫힌다', (tester) async {
    final (bed, _) = await _deleteTwoThenSettings(tester);
    final store = bed.harness.store;
    var queued = <Object?>[];
    final watch = store.watchQueue().listen((_) async {
      final entries = await store.queueEntries();
      final ids = [
        for (final e in entries)
          if (e.payload['task_ids'] != null)
            ...(e.payload['task_ids']! as List),
      ];
      if (ids.isNotEmpty) {
        queued = ids;
      }
    });
    await tester.runAsync(bed.auth.signOut); // 화면을 거치지 않고 끊긴다
    await settle(tester, rounds: 12);
    expect(queued, ['t1']);
    expect(_deletedAt(bed, 't1'), isNull, reason: '끊긴 뒤에는 보내지 않는다');
    unawaited(watch.cancel());
    await closeApp(tester, bed);
  });
}
