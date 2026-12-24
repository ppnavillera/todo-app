import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 서버가 거절해 화면에 남은 새 할 일의 상세에서 빠질 때 (00 §8.3, 3C C2. 계약 K10·K11): 닫는 길마다 고쳤으면 한 번 다시 보낸다.
const _limit = RemoteException(status: 422, message: 'LIMIT_EXCEEDED');

void main() {
  const panel = Size(1400, 900);

  Future<void> pause(WidgetTester tester) async {
    await settle(tester, rounds: 12);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester, rounds: 12);
  }

  /// 「남은 글」이 화면에 남은 상태로 앱을 연다.
  Future<(AppTestBed, String)> open(
    WidgetTester tester, {
    Size size = const Size(500, 1400),
  }) async {
    final bed = await openChecklistApp(
      tester,
      size: size,
      seed: (bed) => bed.harness.remote.installPurgeTasks(),
    );
    bed.harness.remote.insertErrors.add(_limit);
    late String id;
    unawaited(bed.harness.engine.createTask('남은 글').then((v) => id = v!));
    await pause(tester);
    return (bed, id);
  }

  Future<void> retitle(WidgetTester tester, String title) async {
    await tester.tap(detailTitleField);
    await tester.pump();
    await tester.enterText(detailTitleField, title);
    await tester.pump();
    await settle(tester);
  }

  final sheetWays = <String, Future<void> Function(WidgetTester)>{
    'Esc': (t) => pressEscape(t),
    '가림막': (t) => t.tapAt(const Offset(250, 40)),
    '뒤로가기': (t) => t.binding.handlePopRoute(),
    '끌어 닫기': (t) => t.drag(
      find.byKey(const Key('detail-drag-strip')),
      const Offset(0, 900),
    ),
  };
  for (final MapEntry(key: name, value: close) in sheetWays.entries) {
    testWidgets('§8.3 K10 시트를 $name 로 닫으면 고친 글로 한 번 다시 보낸다', (tester) async {
      final (bed, id) = await open(tester);
      await openRow(tester, '남은 글');
      final inserts = bed.harness.remote.insertCalls;
      await retitle(tester, '고친 글');
      expect(
        bed.harness.remote.insertCalls,
        inserts,
        reason: '자동 저장으로는 보내지 않는다',
      );
      await close(tester);
      await pause(tester);
      expect(detailRoot, findsNothing);
      expect(bed.harness.remote.insertCalls, inserts + 1);
      expect(bed.harness.remote.serverTaskById(id)!['title'], '고친 글');
      expect(semanticsStarting('동기화 오류'), findsNothing);
      await closeApp(tester, bed);
    });
  }

  testWidgets('§8.3 K11 고치지 않고 열었다 닫으면 보내지 않는다', (tester) async {
    final (bed, _) = await open(tester);
    await openRow(tester, '남은 글');
    final inserts = bed.harness.remote.insertCalls;
    await pressEscape(tester);
    await pause(tester);
    expect(bed.harness.remote.insertCalls, inserts);
    expect(semanticsStarting('동기화 오류'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 K10 패널에서 다른 행을 누르면 다시 보낸다', (tester) async {
    final (bed, id) = await open(tester, size: panel);
    await openRow(tester, '남은 글');
    await retitle(tester, '고친 글');
    await openRow(tester, '장보기');
    await pause(tester);
    expect(bed.harness.remote.serverTaskById(id)!['title'], '고친 글');
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 K10 앱이 가려지는 것만으로는 보내지 않고, 그 뒤에 닫을 때 보낸다', (tester) async {
    final (bed, id) = await open(tester, size: panel);
    await openRow(tester, '남은 글');
    final inserts = bed.harness.remote.insertCalls;
    await retitle(tester, '고친 글');
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await settle(tester);
    }
    await pause(tester);
    expect(bed.harness.remote.insertCalls, inserts);
    await pressEscape(tester);
    await pause(tester);
    expect(bed.harness.remote.insertCalls, inserts + 1);
    expect(bed.harness.remote.serverTaskById(id)!['title'], '고친 글');
    await closeApp(tester, bed);
  });
}
