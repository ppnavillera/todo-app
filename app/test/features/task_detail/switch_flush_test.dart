import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 닫을 때·다른 할 일로 바뀔 때 예약된 저장을 먼저 실행한다 (spec §5.2, Q108 [추정], 4B-1 계약 C9·A12).
void main() {
  Duration d(int milliseconds) => Duration(milliseconds: milliseconds);

  test(
    '§5.2 Q108 [추정] 정책: 닫을 때 예약된 저장을 바로 실행한다 (closeFlushesPendingAutosave)',
    () {
      expect(closeFlushesPendingAutosave, isTrue);
    },
  );

  testWidgets(
    '§5.2 C9 패널에서 A 를 고치다(예약 중) 다른 행 B 를 누르면, A 의 저장이 A 의 ID 로 먼저 나가고 B 의 값은 건드리지 않는다',
    (tester) async {
      final bed = await openDetailApp(tester, size: const Size(1400, 900));
      await openRow(tester, '장보기');
      await tester.enterText(detailTitleField, '장보기 바꿈');
      await tester.pump(); // 150ms 가 지나기 전
      expect(bed.harness.remote.updateCalls, isEmpty);

      await tester.tap(semantics('책 반납 열기'));
      await settle(tester);
      await settle(tester);

      final calls = bed.harness.remote.updateCalls;
      expect(calls.length, 1, reason: 'A 의 예약된 저장이 바뀌기 전에 나갔다');
      expect(calls.single.id, 't1');
      expect(calls.single.changes['title'], '장보기 바꿈');
      expect(
        tester.widget<TextField>(detailTitleField).controller!.text,
        '책 반납',
      );

      // 시간이 지나도 B 에 A 의 값이 저장되지 않는다.
      await advanceApp(tester, bed, d(6000));
      await settle(tester);
      expect(bed.harness.remote.updateCalls.length, 1);
      expect(bed.harness.remote.serverTaskById('t2')!['title'], '책 반납');
      expect(bed.harness.remote.serverTaskById('t1')!['title'], '장보기 바꿈');
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.2 Q108 닫으면(Esc) 예약된 저장이 시간을 기다리지 않고 바로 나간다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await tester.enterText(detailTitleField, '닫기 전에 친 제목');
    await tester.pump();
    expect(bed.harness.remote.updateCalls, isEmpty);
    await pressEscape(tester);
    await settle(tester);
    expect(detailRoot, findsNothing);
    expect(
      bed.harness.remote.updateCalls.single.changes['title'],
      '닫기 전에 친 제목',
    );
    expect(bed.harness.remote.serverTaskById('t1')!['title'], '닫기 전에 친 제목');
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 Q108 가림막을 눌러 시트를 닫아도 예약된 저장이 바로 나간다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await tester.enterText(detailBodyField, '우유 두 병');
    await tester.pump();
    await tester.tapAt(const Offset(250, 100));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    expect(detailRoot, findsNothing);
    expect(bed.harness.remote.updateCalls.single.changes['content'], '우유 두 병');
    await closeApp(tester, bed);
  });

  // 닫는 움직임이 끝나(화면이 치워져) 정리될 때까지 미루면 그만큼 로컬 반영이 늦는다. 프레임을 하나도 그리지 않고 본다.
  for (final (frame, size) in const [
    ('아래 시트', Size(500, 900)),
    ('가운데 창', Size(900, 900)),
  ]) {
    testWidgets(
      '§5.2 Q108 $frame: 시스템 뒤로가기로 닫으면 닫는 움직임을 기다리지 않고 바로 로컬에 쓴다 (원격 쓰기가 매달려 있어도)',
      (tester) async {
        final bed = await openDetailApp(tester, size: size);
        bed.harness.remote.hangUpdates = 100;
        await openRow(tester, '장보기');
        await tester.enterText(detailTitleField, '첫 값');
        await advanceApp(tester, bed, d(150)); // 첫 저장이 나가 원격에서 매달린다
        expect(bed.harness.remote.updateCalls, isNotEmpty);
        await tester.enterText(detailTitleField, '둘째 값');
        await tester.pump(); // 둘째 저장은 예약만 된 상태

        await tester.binding.handlePopRoute();
        await tester.runAsync(() => pumpEventQueue());

        expect(detailRoot, findsOneWidget, reason: '아직 닫는 움직임 전이다');
        final row = await tester.runAsync(() => bed.harness.localTask('t1'));
        expect(row!['title'], '둘째 값');

        await settle(tester); // 닫는 움직임이 시작되고
        await tester.pump(const Duration(milliseconds: 500)); // 끝난다
        await settle(tester);
        expect(detailRoot, findsNothing);
        await closeApp(tester, bed);
      },
    );
  }

  testWidgets('§5.2 예약된 저장이 없으면 닫아도 아무것도 보내지 않는다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await pressEscape(tester);
    expect(bed.harness.remote.updateCalls, isEmpty);
    await closeApp(tester, bed);
  });
}
