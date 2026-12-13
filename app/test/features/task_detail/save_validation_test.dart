@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 저장 전 검증 없음 (spec §5.2 [추정], 00 §10, 4B-1 계약 A15 — ITEM-143 은 4B-2 에서 판정, 여기서는 저장 경로 단위만).
void main() {
  Duration d(int milliseconds) => Duration(milliseconds: milliseconds);

  test('§5.2 [추정] validateTitleBeforeSave 는 false 다 (빈 제목·긴 제목을 막지 않는다)', () {
    expect(validateTitleBeforeSave, isFalse);
  });

  test('§5.2 validateTitleBeforeSave 를 읽는 곳은 정책 파일과 상세의 저장 경로뿐이다', () {
    final readers = <String>[
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File &&
            entity.path.endsWith('.dart') &&
            entity.readAsStringSync().contains('validateTitleBeforeSave'))
          entity.path,
    ]..sort();
    expect(readers, [
      'lib/core/rules/policies/policies.dart',
      'lib/features/task_detail/task_detail_view.dart',
    ]);
  });

  testWidgets('§5.2 A15 제목이 빈 채 본문만 있는 변경이 그대로 나간다 (title: \'\')', (
    tester,
  ) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await tester.enterText(detailTitleField, '');
    await tester.enterText(detailBodyField, '본문만 남김');
    await advanceApp(tester, bed, d(200));
    await settle(tester);
    final call = bed.harness.remote.updateCalls.single;
    expect(call.changes['title'], '');
    expect(call.changes['content'], '본문만 남김');
    expect(bed.harness.remote.serverTaskById('t1')!['title'], '');
    await closeApp(tester, bed);
  });

  testWidgets('§5.2 A15 1000자 제목도 그대로 나간다 (길이를 막지 않는다)', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    final long = '가' * 1000;
    await tester.enterText(detailTitleField, long);
    await advanceApp(tester, bed, d(200));
    await settle(tester);
    expect(bed.harness.remote.updateCalls.single.changes['title'], long);
    expect(
      (bed.harness.remote.updateCalls.single.changes['title']! as String)
          .length,
      1000,
    );
    await closeApp(tester, bed);
  });

  testWidgets(
    '§5.2 A15 제목이 빈 행은 회색 「제목 없음」으로 보이고 접근성 이름은 「제목 없음 열기」다 (저장되는 값이 아니다)',
    (tester) async {
      final bed = await openDetailApp(
        tester,
        seed: (bed) => bed.harness.remote.addTask(
          taskIn('t4', SyncHarness.inboxId, title: '', sortOrder: 4),
        ),
      );
      expect(semantics('제목 없음 열기'), findsOneWidget);
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(TaskRowTile),
          matching: find.text('제목 없음'),
        ),
      );
      expect(
        text.style?.color,
        isNot(const Color(0xFF222222)),
        reason: '본문색이 아니라 회색',
      );
      expect(
        bed.harness.remote.serverTaskById('t4')!['title'],
        '',
        reason: '저장된 값은 빈 문자열 그대로',
      );
      await openRow(tester, '제목 없음');
      expect(
        tester.widget<TextField>(detailTitleField).controller!.text,
        '',
        reason: '상세 제목 칸은 비어 있다',
      );
      await closeApp(tester, bed);
    },
  );
}
