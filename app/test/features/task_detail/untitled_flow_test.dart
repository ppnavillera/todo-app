import 'package:flutter/material.dart' show TextField;
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 저장 전 검증은 없다: 제목 없이 본문만 있어도, 1000 자 제목도 그대로 저장된다 (spec §5.2 저장 전 검증 [추정], ITEM-143, 4B-2 A14).
void main() {
  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Future<void> saveAndAdd(WidgetTester tester) async {
    await tapAt(tester, semantics('상세 더보기'));
    await tapAt(tester, semantics('더 보기'));
    await tapAt(tester, semantics('저장 후 추가'));
  }

  Future<void> closeByEscape(WidgetTester tester) async {
    await pressEscape(tester);
    await settle(tester, rounds: 10);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await settle(tester);
  }

  testWidgets(
    '§5.2 A14 새 할 일에 제목은 비우고 본문만 넣고 닫으면 지워지지 않고 「제목 없음」으로 남고, 다시 열면 본문 그대로다',
    (tester) async {
      final bed = await openDetailApp(tester);
      await openRow(tester, '장보기');
      await saveAndAdd(tester);
      await tester.enterText(detailBodyField, '메모만');
      await closeByEscape(tester);
      final rows = (await tester.runAsync(() => bed.harness.localTasks()))!;
      final saved = rows.singleWhere((r) => r['content'] == '메모만');
      expect(saved['title'], '');
      expect(saved['deleted_at'], isNull);
      expect(
        semantics('제목 없음 열기'),
        findsOneWidget,
        reason: '목록에서 「제목 없음」으로 보인다',
      );
      await openRow(tester, '제목 없음');
      expect(
        tester.widget<TextField>(detailBodyField).controller!.text,
        '메모만',
        reason: '다시 열어도 본문 그대로',
      );
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.2 A14 1000 자 제목은 잘리지 않고 저장된다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    final long = List.filled(1000, '가').join();
    await tester.enterText(detailTitleField, long);
    await closeByEscape(tester);
    final row = (await tester.runAsync(() => bed.harness.localTask('t1')))!;
    expect((row['title'] as String).length, 1000);
    expect(bed.harness.remote.serverTaskById('t1')!['title'], long);
    await closeApp(tester, bed);
  });
}
