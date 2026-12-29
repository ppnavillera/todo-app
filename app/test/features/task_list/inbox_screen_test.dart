import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart' show advanceApp;
import '../../support/fake_probe_auth.dart';
import '../../support/quick_add_steps.dart';
import '../../support/rows.dart';
import '../../support/swipe_steps.dart';
import '../../support/sync_harness.dart';

Future<AppTestBed> openInbox(
  WidgetTester tester, {
  void Function(AppTestBed bed)? seed,
}) async {
  final bed = AppTestBed(signedInUserId: 'user-a');
  await tester.runAsync(() async {
    bed.harness.remote.addList(
      serverList(
        id: SyncHarness.inboxId,
        changedAt: '2026-11-10T08:00:00.000000+00:00',
      ),
    );
    seed?.call(bed);
  });
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return bed;
}

void main() {
  testWidgets('§5.11.2 받은편지함: 삭제 표시가 있는 할 일은 보이지 않고 나머지 제목이 순서대로 보인다', (
    tester,
  ) async {
    final bed = await openInbox(
      tester,
      seed: (bed) {
        bed.harness.remote
          ..addTask(
            serverTask(
              id: 'a',
              changedAt: '2026-11-10T09:00:01.000000+00:00',
              title: '둘째',
              sortOrder: 2,
            ),
          )
          ..addTask(
            serverTask(
              id: 'b',
              changedAt: '2026-11-10T09:00:02.000000+00:00',
              title: '삭제된 것',
              sortOrder: 1,
              deletedAt: '2026-11-10T09:00:00.000000+00:00',
            ),
          )
          ..addTask(
            serverTask(
              id: 'c',
              changedAt: '2026-11-10T09:00:03.000000+00:00',
              title: '첫째',
              sortOrder: 0,
            ),
          );
      },
    );

    expect(
      find.text('기본함'),
      findsNWidgets(2),
      reason: '넓은 화면(800)은 메뉴 줄과 화면 제목에 둘 다 있다',
    );
    expect(find.text('삭제된 것'), findsNothing);
    final first = tester.getTopLeft(find.text('첫째')).dy;
    final second = tester.getTopLeft(find.text('둘째')).dy;
    expect(first, lessThan(second), reason: 'sort_order 오름차순');
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 제목을 입력해 추가하면 서버 응답을 기다리지 않고 바로 목록에 보이고 입력 칸이 빈다', (
    tester,
  ) async {
    final bed = await openInbox(tester);
    final gate = Completer<void>();
    bed.harness.remote.insertGate = gate; // 서버가 응답하지 않는다

    await openQuickAdd(tester);
    await typeAndSend(tester, '장보기');

    expect(find.text('장보기'), findsOneWidget, reason: '서버 응답 전에 이미 보인다');
    expect(
      tester.widget<TextField>(quickAddField).controller!.text,
      isEmpty,
      reason: '저장하면 창은 열린 채 칸이 빈다',
    );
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

  testWidgets(
    'spec §5.2 · 00 §10 · Q34 공백만 있거나 빈 입력이면 아무것도 만들지 않는다 (입력은 그대로 둔다)',
    (tester) async {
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
    },
  );

  testWidgets(
    'spec §2 S1 · 00 §10 · Q30 한글 제목이 그대로(한 번만) 들어간다, 앞뒤 공백을 자르지 않는다',
    (tester) async {
      final bed = await openInbox(tester);

      await openQuickAdd(tester);
      await typeAndSend(tester, ' 안녕하세요 ');

      final tasks = await tester.runAsync(bed.harness.localTasks);
      expect(tasks, hasLength(1));
      expect(tasks!.single['title'], ' 안녕하세요 ');
      expect(find.text(' 안녕하세요 '), findsOneWidget);
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    'spec §2 S1 · 00 §8.1 · Q30 로컬에 받은편지함 행이 아직 없으면 「+」가 비활성이고 N 키로도 빠른 추가가 열리지 않는다',
    (tester) async {
      final bed = AppTestBed(signedInUserId: 'user-a');
      // 서버에 받은편지함 목록이 아직 없는 상태 (첫 로그인 직후 당겨오기 전)
      await tester.pumpWidget(TodoApp(services: bed.services));
      await settle(tester);

      expect(
        tester
            .widget<FloatingActionButton>(find.byType(FloatingActionButton))
            .onPressed,
        isNull,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await settle(tester);
      expect(find.byType(TextField), findsNothing);
      expect(bed.harness.remote.insertCalls, 0);
      await closeApp(tester, bed);
    },
  );

  // 행의 삭제 단추는 1T 임시다. 지운 줄을 숨기는 것은 6A 의 다음 단계라 여기서는 대기와 확정만 본다.
  testWidgets(
    '§5.11.7 삭제 버튼은 확인 창 없이 ↶ 를 띄우고, 유지 시간이 지나야 대기열에 trash_tasks 1건이 생긴다',
    (tester) async {
      final bed = await openInbox(
        tester,
        seed: (bed) {
          bed.harness.remote.addTask(
            serverTask(
              id: 'a',
              changedAt: '2026-11-10T09:00:01.000000+00:00',
              title: '지울 할 일',
            ),
          );
        },
      );
      final gate = Completer<void>();
      bed.harness.remote.trashGate = gate;
      expect(find.text('지울 할 일'), findsOneWidget);

      await swipeDelete(tester, '지울 할 일');
      await settle(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.bySemanticsLabel('되돌리기'), findsOneWidget);
      expect(await tester.runAsync(bed.harness.store.queueEntries), isEmpty);

      await advanceApp(tester, bed, undoNoticeDuration);
      expect(find.text('지울 할 일'), findsNothing);
      final entries = await tester.runAsync(bed.harness.store.queueEntries);
      expect(entries!.single.kind, queueTrashTasks);
      expect(entries.single.rowIds, ['a']);

      gate.complete();
      await settle(tester);
      expect(bed.harness.remote.serverTaskById('a')!['deleted_at'], isNotNull);
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    '§7.1 Q7 영구 오류(할 일 한도)가 나면 동기화 오류 줄에 「…최대 {읽은 Pro 한도}개…」 문구가 보이고 코드 글자는 없으며, 오류가 없으면 줄이 없다',
    (tester) async {
      final bed = await openInbox(
        tester,
        seed: (bed) {
          // Pro 한도는 읽은 plan_limits 값이다 (코드에 999 를 적지 않으므로 일부러 다른 값으로 둔다).
          bed.harness.remote.tables['plan_limits']!.add(
            tableRow(
              'plan_limits',
              'pro',
              changedAt: '2026-11-10T08:00:05.000000+00:00',
              extra: {'max_tasks_per_list': 500},
            ),
          );
        },
      );
      expect(find.byKey(const Key('sync-error')), findsNothing);
      expect(semanticsStarting('동기화 오류'), findsNothing);

      bed.harness.remote.insertErrors.add(
        const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
      );
      await openQuickAdd(tester);
      await typeAndSend(tester, '한도 초과');
      await settle(tester);

      expect(
        tester.widget<Text>(find.byKey(const Key('sync-error'))).data,
        '죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 500개의 할 일을 추가하세요.',
      );
      expect(
        find.text('LIMIT_EXCEEDED'),
        findsNothing,
        reason: '코드가 화면 글자에 없다',
      );
      expect(
        semanticsStarting('동기화 오류'),
        findsOneWidget,
        reason: '접근성 이름은 그대로',
      );
      expect(find.text('한도 초과'), findsOneWidget, reason: '사용자가 만든 글은 그대로 보인다');
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    '§7.1 Q61 영구 오류 중 결정된 문구가 없는 코드(VALIDATION)는 동기화 오류 줄에 「저장하지 못했습니다」가 보이고 코드 글자는 없다',
    (tester) async {
      final bed = await openInbox(tester);
      bed.harness.remote.insertErrors.add(
        const RemoteException(status: 400, message: 'VALIDATION'),
      );
      await openQuickAdd(tester);
      await typeAndSend(tester, '검증 실패');
      await settle(tester);

      expect(
        tester.widget<Text>(find.byKey(const Key('sync-error'))).data,
        '저장하지 못했습니다',
      );
      expect(find.text('VALIDATION'), findsNothing);
      expect(semanticsStarting('동기화 오류'), findsOneWidget);
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    '§7.1 Q7 영구 오류(보관된 목록)는 「보관된 목록의 작업은 편집할 수 없습니다.」, 휴지통은 「휴지통의 작업은 …」',
    (tester) async {
      for (final (code, text) in [
        ('LIST_CLOSED', '보관된 목록의 작업은 편집할 수 없습니다.'),
        ('IN_TRASH', '휴지통의 작업은 편집할 수 없습니다.'),
      ]) {
        final bed = await openInbox(tester);
        bed.harness.remote.insertErrors.add(
          RemoteException(status: 403, message: code),
        );
        await openQuickAdd(tester);
        await typeAndSend(tester, '거절 $code');
        await settle(tester);

        expect(
          tester.widget<Text>(find.byKey(const Key('sync-error'))).data,
          text,
          reason: code,
        );
        expect(find.text(code), findsNothing);
        await closeApp(tester, bed);
      }
    },
  );

  testWidgets('00 §8.1 · criteria.md 웹 테스트 준비: 받은편지함 접근성 이름들', (tester) async {
    final bed = await openInbox(
      tester,
      seed: (bed) {
        bed.harness.remote.addTask(
          serverTask(
            id: 'a',
            changedAt: '2026-11-10T09:00:01.000000+00:00',
            title: '장보기',
          ),
        );
      },
    );

    expect(semantics('받은편지함 화면'), findsOneWidget);
    expect(semantics('할 일 목록'), findsOneWidget);
    expect(semantics('빠른 추가 열기'), findsOneWidget);
    expect(
      semantics('새 할 일 제목'),
      findsNothing,
      reason: '빠른 추가를 열기 전에는 입력 칸이 없다',
    );
    expect(semantics('장보기 열기'), findsOneWidget);
    // 행 본문의 이름은 제목뿐이고 삭제 버튼은 별도 노드다.
    expect(semantics('장보기'), findsOneWidget);
    expect(find.text('장보기'), findsOneWidget);

    await openQuickAdd(tester);
    expect(semantics('빠른 추가'), findsOneWidget);
    expect(semantics('새 할 일 제목'), findsOneWidget);
    expect(semantics('할 일 추가'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets(
    '00 §8.2 앱이 /dev 와 /reset-password 경로를 연다 (/dev 는 0단계 확인 화면 회귀, /reset-password 는 정식 재설정 화면)',
    (tester) async {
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
      expect(
        find.textContaining('연결 값이 없다'),
        findsNothing,
        reason: '0단계 확인 화면이 아니다',
      );
      expect(
        semantics('목록으로'),
        findsOneWidget,
        reason: '로그인 세션만 있고 재설정 이벤트가 없다',
      );
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    '00 §8.2 인증 연결이 있는 앱(auth+services)에서도 /dev 의 「Supabase 로그인·재설정」 확인 화면이 연결 값이 있는 것으로 열린다 (평가 1회차 회귀)',
    (tester) async {
      final bed = AppTestBed(signedInUserId: 'user-a');
      await tester.pumpWidget(
        TodoApp(auth: FakeLinkAuth(), services: bed.services),
      );
      await settle(tester);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigator.pushNamed('/dev'));
      await settle(tester);
      await tester.tap(find.text('Supabase 로그인·재설정'));
      await settle(tester);

      expect(
        find.textContaining('연결 값이 없다'),
        findsNothing,
        reason: '확인 화면 컨트롤러가 있어 로그인·로그아웃이 된다',
      );
      expect(find.text('로그아웃'), findsOneWidget);
      await closeApp(tester, bed);
    },
  );
}
