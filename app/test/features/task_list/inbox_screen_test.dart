import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/fake_probe_auth.dart';
import '../../support/quick_add_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

Future<AppTestBed> openInbox(WidgetTester tester, {void Function(AppTestBed bed)? seed}) async {
  final bed = AppTestBed(signedInUserId: 'user-a');
  await tester.runAsync(() async {
    bed.harness.remote.addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'));
    seed?.call(bed);
  });
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return bed;
}

void main() {
  testWidgets('§5.11.2 받은편지함: 삭제 표시가 있는 할 일은 보이지 않고 나머지 제목이 순서대로 보인다', (tester) async {
    final bed = await openInbox(tester, seed: (bed) {
      bed.harness.remote
        ..addTask(serverTask(id: 'a', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '둘째', sortOrder: 2))
        ..addTask(serverTask(id: 'b', changedAt: '2026-11-10T09:00:02.000000+00:00', title: '삭제된 것', sortOrder: 1, deletedAt: '2026-11-10T09:00:00.000000+00:00'))
        ..addTask(serverTask(id: 'c', changedAt: '2026-11-10T09:00:03.000000+00:00', title: '첫째', sortOrder: 0));
    });

    expect(find.text('기본함'), findsNWidgets(2), reason: '넓은 화면(800)은 메뉴 줄과 화면 제목에 둘 다 있다');
    expect(find.text('삭제된 것'), findsNothing);
    final first = tester.getTopLeft(find.text('첫째')).dy;
    final second = tester.getTopLeft(find.text('둘째')).dy;
    expect(first, lessThan(second), reason: 'sort_order 오름차순');
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 제목을 입력해 추가하면 서버 응답을 기다리지 않고 바로 목록에 보이고 입력 칸이 빈다', (tester) async {
    final bed = await openInbox(tester);
    final gate = Completer<void>();
    bed.harness.remote.insertGate = gate; // 서버가 응답하지 않는다

    await openQuickAdd(tester);
    await typeAndSend(tester, '장보기');

    expect(find.text('장보기'), findsOneWidget, reason: '서버 응답 전에 이미 보인다');
    expect(tester.widget<TextField>(quickAddField).controller!.text, isEmpty, reason: '저장하면 창은 열린 채 칸이 빈다');
    expect(bed.harness.remote.serverTasks, isEmpty);
    final entries = await tester.runAsync(bed.harness.store.queueEntries);
    expect(entries!.single.kind, queueInsertTask);

    gate.complete();
    await settle(tester);
    expect(bed.harness.remote.serverTasks, hasLength(1));
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 엔터로도 추가된다', (tester) async {
    final bed = await openInbox(tester);

    await openQuickAdd(tester);
    await quickAddText(tester, '엔터로 추가');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);

    expect(find.text('엔터로 추가'), findsOneWidget);
    expect(bed.harness.remote.serverTasks.single['title'], '엔터로 추가');
    await closeApp(tester, bed);
  });

  testWidgets('spec §5.2 · 00 §10 · Q34 공백만 있거나 빈 입력이면 아무것도 만들지 않는다 (입력은 그대로 둔다)', (tester) async {
    final bed = await openInbox(tester);

    await openQuickAdd(tester);
    await sendQuickAdd(tester);
    await typeAndSend(tester, '   ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle(tester);

    expect(bed.harness.remote.insertCalls, 0);
    final tasks = await tester.runAsync(bed.harness.localTasks);
    expect(tasks, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('spec §2 S1 · 00 §10 · Q30 한글 제목이 그대로(한 번만) 들어간다, 앞뒤 공백을 자르지 않는다', (tester) async {
    final bed = await openInbox(tester);

    await openQuickAdd(tester);
    await typeAndSend(tester, ' 안녕하세요 ');

    final tasks = await tester.runAsync(bed.harness.localTasks);
    expect(tasks, hasLength(1));
    expect(tasks!.single['title'], ' 안녕하세요 ');
    expect(find.text(' 안녕하세요 '), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('spec §2 S1 · 00 §8.1 · Q30 로컬에 받은편지함 행이 아직 없으면 「+」가 비활성이고 N 키로도 빠른 추가가 열리지 않는다', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    // 서버에 받은편지함 목록이 아직 없는 상태 (첫 로그인 직후 당겨오기 전)
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    expect(tester.widget<FloatingActionButton>(find.byType(FloatingActionButton)).onPressed, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await settle(tester);
    expect(find.byType(TextField), findsNothing);
    expect(bed.harness.remote.insertCalls, 0);
    await closeApp(tester, bed);
  });

  // 1T 예외: 삭제는 spec §5.11.7 과 다르게 즉시 R4 (6단계에서 00 §8.5 로 교체 예정).
  testWidgets('§5.2 R4 삭제 버튼을 누르면 확인 대화상자·되돌리기 안내 없이 그 행이 곧바로 사라지고 대기열에 trash_tasks 1건이 생긴다', (tester) async {
    final bed = await openInbox(tester, seed: (bed) {
      bed.harness.remote.addTask(serverTask(id: 'a', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '지울 할 일'));
    });
    final gate = Completer<void>();
    bed.harness.remote.trashGate = gate;
    expect(find.text('지울 할 일'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(tester);

    expect(find.text('지울 할 일'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    final entries = await tester.runAsync(bed.harness.store.queueEntries);
    expect(entries!.single.kind, queueTrashTasks);
    expect(entries.single.rowIds, ['a']);

    gate.complete();
    await settle(tester);
    expect(bed.harness.remote.serverTaskById('a')!['deleted_at'], isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 영구 오류가 나면 동기화 오류 줄에 서버 오류 코드가 보이고 없으면 안 보인다', (tester) async {
    final bed = await openInbox(tester);
    expect(find.byKey(const Key('sync-error')), findsNothing);
    expect(semanticsStarting('동기화 오류'), findsNothing);

    bed.harness.remote.insertErrors.add(const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'));
    await openQuickAdd(tester);
    await typeAndSend(tester, '한도 초과');

    expect(find.text('LIMIT_EXCEEDED'), findsOneWidget);
    expect(semanticsStarting('동기화 오류'), findsOneWidget);
    expect(find.text('한도 초과'), findsOneWidget, reason: '사용자가 만든 글은 그대로 보인다');
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 · criteria.md 웹 테스트 준비: 받은편지함 접근성 이름들', (tester) async {
    final bed = await openInbox(tester, seed: (bed) {
      bed.harness.remote.addTask(serverTask(id: 'a', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '장보기'));
    });

    expect(semantics('받은편지함 화면'), findsOneWidget);
    expect(semantics('할 일 목록'), findsOneWidget);
    expect(semantics('빠른 추가 열기'), findsOneWidget);
    expect(semantics('새 할 일 제목'), findsNothing, reason: '빠른 추가를 열기 전에는 입력 칸이 없다');
    expect(semantics('장보기 삭제'), findsOneWidget);
    // 행 본문의 이름은 제목뿐이고 삭제 버튼은 별도 노드다.
    expect(semantics('장보기'), findsOneWidget);
    expect(find.text('장보기'), findsOneWidget);

    await openQuickAdd(tester);
    expect(semantics('빠른 추가'), findsOneWidget);
    expect(semantics('새 할 일 제목'), findsOneWidget);
    expect(semantics('할 일 추가'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.2 앱이 /dev 와 /reset-password 경로를 연다 (/dev 는 0단계 확인 화면 회귀, /reset-password 는 정식 재설정 화면)', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(navigator.pushNamed('/dev'));
    await settle(tester);
    expect(find.text('한글 입력'), findsOneWidget);
    navigator.pop();
    await settle(tester);
    unawaited(navigator.pushNamed('/reset-password'));
    await settle(tester);
    // 4A-1: /dev 는 0단계 확인 화면 그대로이고 /reset-password 는 정식 재설정 화면이 되었다 (계약 10.4).
    expect(find.textContaining('연결 값이 없다'), findsNothing, reason: '0단계 확인 화면이 아니다');
    expect(semantics('목록으로'), findsOneWidget, reason: '로그인 세션만 있고 재설정 이벤트가 없다');
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.2 인증 연결이 있는 앱(auth+services)에서도 /dev 의 「Supabase 로그인·재설정」 확인 화면이 연결 값이 있는 것으로 열린다 (평가 1회차 회귀)', (tester) async {
    final bed = AppTestBed(signedInUserId: 'user-a');
    await tester.pumpWidget(TodoApp(auth: FakeLinkAuth(), services: bed.services));
    await settle(tester);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(navigator.pushNamed('/dev'));
    await settle(tester);
    await tester.tap(find.text('Supabase 로그인·재설정'));
    await settle(tester);

    expect(find.textContaining('연결 값이 없다'), findsNothing, reason: '확인 화면 컨트롤러가 있어 로그인·로그아웃이 된다');
    expect(find.text('로그아웃'), findsOneWidget);
    await closeApp(tester, bed);
  });
}
