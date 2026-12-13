import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 휴지통·닫힌 목록의 할 일 편집 막기 (spec §5.1 [확인], §7.1, 4B-1 계약 A11, ITEM-140).
void main() {
  /// 상세 안의 글자 (목록 쪽 「동기화 안내」 줄과 겹치지 않게).
  Finder inDetail(String text) => find.descendant(
    of: find.byType(TaskDetailView),
    matching: find.text(text),
  );

  Duration d(int milliseconds) => Duration(milliseconds: milliseconds);

  /// 서버 행을 먼저 바꿔 두고(다른 기기) 한 번 당겨온다. 상세는 열린 채 그대로다.
  Future<void> serverEdit(
    WidgetTester tester,
    AppTestBed bed,
    String table,
    String id,
    Map<String, Object?> fields,
  ) async {
    final row = bed.harness.remote.tables[table]!.firstWhere(
      (r) => r['id'] == id,
    );
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(() => bed.harness.engine.pull());
    await settle(tester);
  }

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.enterText(field, text);
    await tester.pump();
    await settle(tester);
  }

  const cases = <(String, String, String, String)>[
    ('t1', 'archive', '보관된 목록의 작업은 편집할 수 없습니다.', '할 일'),
    ('t3', 'archive', '보관된 목록의 메모는 편집할 수 없습니다.', '노트'),
    ('t1', 'trash', '휴지통의 작업은 편집할 수 없습니다.', '할 일'),
    ('t3', 'trash', '휴지통의 노트는 편집할 수 없습니다.', '노트'),
  ];

  for (final (id, how, text, kind) in cases) {
    testWidgets(
      '§5.1 A11 $kind·${how == 'archive' ? '보관된 목록' : '휴지통'}: 상세를 연 채 서버가 바뀐 뒤 당겨오면 상세는 남고, 제목을 치려 하면 「$text」 토스트이며 값은 안 바뀐다',
      (tester) async {
        final bed = await openDetailApp(tester);
        final title = id == 't1' ? '장보기' : '메모';
        await openRow(tester, title);
        if (how == 'archive') {
          await serverEdit(tester, bed, 'lists', 'list-inbox', {
            'is_closed': true,
          });
        } else {
          await serverEdit(tester, bed, 'tasks', id, {
            'deleted_at': bed.harness.remote.nowText,
          });
        }
        expect(detailRoot, findsOneWidget, reason: '당겨온 뒤에도 상세는 닫히지 않는다 (C8)');
        expect(semantics('상세 안내'), findsNothing);

        await type(tester, detailTitleField, '$title 고침');
        expect(inDetail(text), findsOneWidget);
        expect(semantics('상세 안내'), findsOneWidget);
        expect(
          tester.widget<TextField>(detailTitleField).controller!.text,
          title,
          reason: '값이 바뀌지 않는다',
        );

        await advanceApp(tester, bed, d(5000));
        expect(bed.harness.remote.updateCalls, isEmpty, reason: '저장도 부르지 않는다');
        await closeApp(tester, bed);
      },
    );
  }

  testWidgets('§5.1 A11 본문도 같은 토스트로 막힌다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await serverEdit(tester, bed, 'lists', 'list-inbox', {'is_closed': true});
    await type(tester, detailBodyField, '우유 두 병');
    expect(inDetail('보관된 목록의 작업은 편집할 수 없습니다.'), findsOneWidget);
    expect(tester.widget<TextField>(detailBodyField).controller!.text, '우유');
    await closeApp(tester, bed);
  });

  testWidgets('§5.1 검사 순서는 휴지통 → 닫힌 목록: 둘 다이면 휴지통 문구', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await serverEdit(tester, bed, 'lists', 'list-inbox', {'is_closed': true});
    await serverEdit(tester, bed, 'tasks', 't1', {
      'deleted_at': bed.harness.remote.nowText,
    });
    await type(tester, detailTitleField, '고침');
    expect(inDetail('휴지통의 작업은 편집할 수 없습니다.'), findsOneWidget);
    expect(inDetail('보관된 목록의 작업은 편집할 수 없습니다.'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.1 토스트는 noticeToastDuration 뒤에 저절로 사라진다', (tester) async {
    final bed = await openDetailApp(tester);
    await openRow(tester, '장보기');
    await serverEdit(tester, bed, 'lists', 'list-inbox', {'is_closed': true});
    await type(tester, detailTitleField, '고침');
    expect(semantics('상세 안내'), findsOneWidget);
    await tester.pump(noticeToastDuration + d(50));
    expect(semantics('상세 안내'), findsNothing);
    await closeApp(tester, bed);
  });

  for (final (title, text) in [
    ('장보기', '보관된 목록의 작업은 편집할 수 없습니다.'),
    ('메모', '보관된 목록의 메모는 편집할 수 없습니다.'),
  ]) {
    testWidgets(
      '§7.1 A11 당겨오기 전에 고친 값을 서버가 LIST_CLOSED 로 거절하면 로컬이 되돌아가고 「$text」 토스트가 뜬다',
      (tester) async {
        final bed = await openDetailApp(tester);
        await openRow(tester, title);
        // 서버만 목록을 닫았다 (아직 당겨오지 않았다): 화면은 편집할 수 있다고 안다.
        bed.harness.remote.updateErrors.add(
          const RemoteException(status: 403, message: 'LIST_CLOSED'),
        );
        await tester.enterText(detailTitleField, '$title 고침');
        await advanceApp(tester, bed, d(200));
        await settle(tester);
        await settle(tester);
        expect(
          inDetail(text),
          findsOneWidget,
          reason: '거절 코드가 할 일/노트 문구로 바뀐 토스트',
        );
        expect(
          tester.widget<TextField>(detailTitleField).controller!.text,
          title,
          reason: '로컬 값이 서버 값으로 돌아왔다',
        );
        await closeApp(tester, bed);
      },
    );
  }
}
