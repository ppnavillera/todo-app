import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 텍스트 ↔ 체크리스트 모드 전환 (spec §5.4, Q106·Q107, 4B-1 계약 ITEM-144·145, A19).
void main() {
  Finder inDetail(String text) => find.descendant(
    of: find.byType(TaskDetailView),
    matching: find.text(text),
  );

  Future<void> typeBody(WidgetTester tester, String text) async {
    await tester.enterText(detailBodyField, text);
    await tester.pump();
    await settle(tester);
  }

  Future<void> tapName(WidgetTester tester, String name) async {
    await tester.tap(semantics(name));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
  }

  testWidgets('§5.4 A19 텍스트 → 체크리스트: 줄마다 항목이 되고 본문은 비며 서버에 R10 이 한 번 간다', (
    tester,
  ) async {
    final bed = await openChecklistApp(tester);
    await openRow(tester, '장보기');
    await typeBody(tester, '우유\n빵\n달걀');
    await tapName(tester, '체크리스트로 변환');

    expect(itemTitles(tester), ['우유', '빵', '달걀']);
    expect(semantics('항목 추가'), findsWidgets);
    expect(semantics('텍스트로 변환'), findsOneWidget);
    expect(semantics('체크리스트로 변환'), findsNothing);
    final local = await tester.runAsync(() => bed.harness.localTask('t1'));
    expect(local!['kind'], 'checklist');
    expect(local['content'], '');
    final server = bed.harness.remote.serverTaskById('t1')!;
    expect(server['kind'], 'checklist');
    expect(server['content'], '', reason: 'R10 성공 뒤 본문 비우기');
    expect(
      [
        for (final r in bed.harness.remote.tables['checklist_items']!)
          if (r['task_id'] == 't1') r['title'],
      ],
      ['우유', '빵', '달걀'],
    );
    await closeApp(tester, bed);
  });

  testWidgets('§5.4 A19 본문이 비었으면 항목 0개의 체크리스트가 된다', (tester) async {
    final bed = await openChecklistApp(tester);
    await openRow(tester, '책 반납');
    await tapName(tester, '체크리스트로 변환');
    expect(itemTitles(tester), isEmpty);
    expect(semantics('항목 추가'), findsWidgets);
    expect(bed.harness.remote.serverTaskById('t2')!['kind'], 'checklist');
    await closeApp(tester, bed);
  });

  testWidgets('§5.4 Q107 마크다운 표지가 있으면 확인 대화상자: 취소하면 아무것도 바뀌지 않는다', (
    tester,
  ) async {
    final bed = await openChecklistApp(tester);
    await openRow(tester, '장보기');
    await typeBody(tester, '# 장보기\n- 우유');
    await tapName(tester, '체크리스트로 변환');
    expect(find.text('검사 대상/항목'), findsOneWidget);
    expect(
      find.text('모드를 전환하면, 현재의 인쇄 형식은 더 이상 사용할 수 없습니다. 계속 진행하시겠습니까?'),
      findsOneWidget,
    );
    await tester.tap(find.text('취소'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    expect(find.text('검사 대상/항목'), findsNothing);
    expect(itemTitles(tester), isEmpty);
    expect(semantics('체크리스트로 변환'), findsOneWidget);
    expect(
      tester.widget<TextField>(detailBodyField).controller!.text,
      '# 장보기\n- 우유',
    );
    expect(bed.harness.remote.rpcCalls, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§5.4 Q107 확인 대화상자에서 「계속」을 누르면 바뀐다', (tester) async {
    final bed = await openChecklistApp(tester);
    await openRow(tester, '장보기');
    await typeBody(tester, '# 장보기\n- 우유');
    await tapName(tester, '체크리스트로 변환');
    await tester.tap(find.text('계속'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
    expect(find.text('검사 대상/항목'), findsNothing);
    expect(itemTitles(tester), ['# 장보기', '- 우유']); // 줄마다 한 항목, 표지는 그대로 (Q106)
    expect(bed.harness.remote.serverTaskById('t1')!['kind'], 'checklist');
    await closeApp(tester, bed);
  });

  testWidgets('§5.4 A19 체크리스트 → 텍스트: 확인 없이 항목 제목이 줄바꿈으로 이어진 본문이 된다', (
    tester,
  ) async {
    final bed = await openChecklistApp(
      tester,
      seed: (bed) => seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']),
    );
    await openRow(tester, '준비물');
    expect(itemTitles(tester), ['우유', '빵']);
    await tapName(tester, '텍스트로 변환');
    expect(find.text('검사 대상/항목'), findsNothing);
    expect(itemTitles(tester), isEmpty);
    expect(tester.widget<TextField>(detailBodyField).controller!.text, '우유\n빵');
    final local = await tester.runAsync(() => bed.harness.localTask('c1'));
    expect(local!['kind'], 'text');
    expect(local['content'], '우유\n빵');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.9 A19 무료 한도(20줄 → 항목 20개 초과)이면 안내 토스트, 본문·모드는 그대로', (
    tester,
  ) async {
    final bed = await openChecklistApp(tester);
    await openRow(tester, '장보기');
    final lines = [for (var i = 1; i <= 21; i++) '줄$i'].join('\n');
    await typeBody(tester, lines);
    await tapName(tester, '체크리스트로 변환');
    expect(
      inDetail(
        '죄송합니다. 하위 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 할일마다 최대 199개의 하위 할일을 추가하세요.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<TextField>(detailBodyField).controller!.text, lines);
    expect(itemTitles(tester), isEmpty);
    expect(bed.harness.remote.serverTaskById('t1')!['kind'], 'text');
    await closeApp(tester, bed);
  });

  testWidgets('§5.4 노트에는 모드 전환 단추가 없다 (노트 ↔ 체크리스트는 spec 에 없다)', (tester) async {
    final bed = await openChecklistApp(tester);
    await openRow(tester, '메모');
    expect(semantics('체크리스트로 변환'), findsNothing);
    expect(semantics('텍스트로 변환'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§5.1 A11 보관된 목록이면 모드 전환 시도는 편집 막기 토스트', (tester) async {
    final bed = await openChecklistApp(tester);
    await openRow(tester, '장보기');
    final row = bed.harness.remote.tables['lists']!.firstWhere(
      (r) => r['id'] == 'list-inbox',
    );
    row
      ..['is_closed'] = true
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(() => bed.harness.engine.pull());
    await settle(tester);
    await tapName(tester, '체크리스트로 변환');
    expect(inDetail('보관된 목록의 작업은 편집할 수 없습니다.'), findsOneWidget);
    expect(bed.harness.remote.rpcCalls, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets(
    '§5.4 §7.1 C7 R10 을 서버가 거절하면(로컬은 통과, 서버 한도 LIMIT_EXCEEDED) 모드·항목·본문이 모두 되돌아오고 안내 토스트가 뜬다',
    (tester) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      // 로컬 한도(19)는 통과하지만 서버는 더 낮은 한도(2)로 거절한다 (다른 기기의 요금제 변화 등).
      bed.harness.remote.installChecklistRpcs(checklistLimit: 2);
      await typeBody(tester, '가\n나\n다\n라');
      await tapName(tester, '체크리스트로 변환');
      await advanceApp(tester, bed, const Duration(milliseconds: 500));
      await settle(tester);

      expect(
        inDetail(
          '죄송합니다. 하위 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 할일마다 최대 199개의 하위 할일을 추가하세요.',
        ),
        findsOneWidget,
      );
      expect(semantics('체크리스트로 변환'), findsOneWidget, reason: '모드 단추가 되돌아왔다');
      expect(itemTitles(tester), isEmpty);
      expect(
        tester.widget<TextField>(detailBodyField).controller!.text,
        '가\n나\n다\n라',
        reason: '본문이 지워진 채로 남지 않는다',
      );
      final local = await tester.runAsync(() => bed.harness.localTask('t1'));
      expect(local!['kind'], 'text');
      expect(local['content'], '가\n나\n다\n라');
      final items = await tester.runAsync(
        () => bed.harness.store.allRows('checklist_items'),
      );
      expect(
        items!.where((r) => r['task_id'] == 't1' && r['deleted_at'] == null),
        isEmpty,
        reason: '유령 항목이 없다',
      );
      final server = bed.harness.remote.serverTaskById('t1')!;
      expect(server['kind'], 'text');
      expect(server['content'], '가\n나\n다\n라');
      await closeApp(tester, bed);
    },
  );
}
