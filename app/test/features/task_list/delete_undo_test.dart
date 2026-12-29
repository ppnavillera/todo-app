import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/swipe_steps.dart';

/// 목록의 삭제 대기와 ↶ (6A A10·A11·A13·A14, A6, §5.11.6·§5.11.7, 00 §8.5). 목록에서 빼는 것은 `delete_hidden_test.dart`.
void main() {
  Future<AppTestBed> open(
    WidgetTester tester, {
    Size size = const Size(500, 900),
  }) => openDetailApp(
    tester,
    size: size,
    seed: (bed) => bed.harness.remote.installSetTaskStatus(),
  );

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(semantics(label));
    await settle(tester, rounds: 10);
  }

  Object? deletedAt(AppTestBed bed, String id) =>
      bed.harness.remote.serverTaskById(id)!['deleted_at'];

  Finder undoButton() => find.bySemanticsLabel('되돌리기');

  testWidgets(
    '§5.11.7 A10 삭제를 누르면 ↶ 가 뜨고, 그동안 서버·로컬 행·대기열은 그대로다. 시간이 지나면 휴지통',
    (tester) async {
      final bed = await open(tester);
      await swipeDelete(tester, '장보기');
      expect(undoButton(), findsOneWidget);
      expect(deletedAt(bed, 't1'), isNull);
      await tester.runAsync(() async {
        expect((await bed.harness.localTask('t1'))!['deleted_at'], isNull);
        expect(await bed.harness.store.queueEntries(), isEmpty);
      });
      await advanceApp(tester, bed, undoNoticeDuration);
      expect(deletedAt(bed, 't1'), isNotNull);
      expect(undoButton(), findsNothing);
      expect(semantics('장보기 열기'), findsNothing);
      await closeApp(tester, bed);
    },
  );

  testWidgets('00 §8.5 A11 ↶ 를 누르면 서버 version 까지 그대로다', (tester) async {
    final bed = await open(tester);
    final version = bed.harness.remote.serverTaskById('t1')!['version'];
    await swipeDelete(tester, '장보기');
    await press(tester, '되돌리기');
    expect(undoButton(), findsNothing);
    await advanceApp(tester, bed, undoNoticeDuration * 2);
    expect(deletedAt(bed, 't1'), isNull);
    expect(bed.harness.remote.serverTaskById('t1')!['version'], version);
    expect(bed.harness.remote.trashCalls, 0);
    expect(semantics('장보기 열기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 A14 두 묶음: ↶ 는 최근 것만 되돌리고 앞 것은 제때 확정한다', (tester) async {
    final bed = await open(tester);
    await swipeDelete(tester, '장보기');
    await swipeDelete(tester, '책 반납');
    expect(semantics('장보기 열기'), findsNothing); // 대기 중인 줄은 뺀다
    await press(tester, '되돌리기');
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(deletedAt(bed, 't1'), isNotNull);
    expect(deletedAt(bed, 't2'), isNull);
    expect(bed.harness.remote.trashCalls, 1);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 A13 앱이 안 보이게 되면 최근 묶음만 바로 확정한다', (tester) async {
    final bed = await open(tester);
    await swipeDelete(tester, '장보기');
    await swipeDelete(tester, '책 반납');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await settle(tester, rounds: 10);
    await tester.runAsync(() async {
      expect((await bed.harness.localTask('t2'))!['deleted_at'], isNotNull);
      expect((await bed.harness.localTask('t1'))!['deleted_at'], isNull);
    });
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(deletedAt(bed, 't1'), isNotNull);
    expect(deletedAt(bed, 't2'), isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 A13 설정 화면을 열면 최근 묶음을 확정한다', (tester) async {
    final bed = await open(tester, size: const Size(900, 900));
    await swipeDelete(tester, '장보기');
    await press(tester, '설정');
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 10);
    expect(deletedAt(bed, 't1'), isNotNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A6 체크하면 글 없는 ↶ 가 뜨고, 누르면 다시 미완료다', (tester) async {
    final bed = await open(tester);
    await press(tester, '장보기 완료');
    expect(undoButton(), findsOneWidget);
    expect(find.text('작업이 완료되었습니다.'), findsNothing);
    await settle(tester, rounds: 10);
    expect(bed.harness.remote.serverTaskById('t1')!['status'], 'completed');
    await press(tester, '되돌리기');
    await settle(tester, rounds: 10);
    expect(bed.harness.remote.serverTaskById('t1')!['status'], 'open');
    expect(undoButton(), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 A14 삭제 대기 중에 다른 할 일을 완료해도 삭제는 제때 확정된다', (tester) async {
    final bed = await open(tester);
    await swipeDelete(tester, '장보기');
    await press(tester, '책 반납 완료');
    await press(tester, '되돌리기'); // 최근 것(완료)만
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(deletedAt(bed, 't1'), isNotNull);
    expect(bed.harness.remote.serverTaskById('t2')!['status'], 'open');
    await closeApp(tester, bed);
  });
}
