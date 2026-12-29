import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';
import 'package:todo_app/features/task_list/task_row.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 우선순위 고르기와 상단 고정 (spec §4.5, §5.11.12, 4B-1 계약 ITEM-150·153, A24·A26).
void main() {
  Finder inDetail(String text) => find.descendant(
    of: find.byType(TaskDetailView),
    matching: find.text(text),
  );

  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await settle(tester);
  }

  Future<void> openMore(WidgetTester tester) =>
      tapAt(tester, semantics('상세 더보기'));

  group('§4.5 우선순위 (ITEM-150)', () {
    testWidgets('깃발을 누르면 위에서부터 높음·중간·낮음·없음 네 줄이 나오고 지금 값에만 ✓ 가 있다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('우선순위'));
      final tops = [
        for (final name in ['높음', '중간', '낮음', '없음'])
          tester.getTopLeft(find.text(name)).dy,
      ];
      expect([...tops]..sort(), tops, reason: '5·3·1·0 순서로 위에서 아래');
      expect(find.byIcon(Icons.check), findsOneWidget);
      // ✓ 는 지금 값(없음) 줄에 있다
      final check = tester.getCenter(find.byIcon(Icons.check)).dy;
      expect((check - tops.last).abs() < 30, isTrue);
      expect(semantics('우선순위 높음'), findsOneWidget);
      expect(semantics('우선순위 없음'), findsOneWidget);
      handle.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('「중간」을 고르면 바로 저장되고 깃발·체크 상자 색이 바뀐다', (tester) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('우선순위'));
      await tapAt(tester, find.text('중간'));
      expect(bed.harness.remote.serverTaskById('t1')!['priority'], 3);
      final flag = tester.widget<Icon>(find.byIcon(Icons.flag));
      expect(flag.color, priorityColorOf(3));
      final box = tester.widget<TaskCheckBox>(
        find.descendant(
          of: find.byType(TaskDetailView),
          matching: find.byType(TaskCheckBox),
        ),
      );
      expect(box.color, priorityColorOf(3));
      await closeApp(tester, bed);
    });

    testWidgets('고른 뒤 다시 열면 ✓ 가 그 줄로 옮겨 있다', (tester) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await tapAt(tester, semantics('우선순위'));
      await tapAt(tester, find.text('높음'));
      await tapAt(tester, semantics('우선순위'));
      final high = tester.getTopLeft(find.text('높음')).dy;
      final check = tester.getCenter(find.byIcon(Icons.check)).dy;
      expect((check - high).abs() < 30, isTrue);
      await tapAt(tester, find.text('없음'));
      expect(bed.harness.remote.serverTaskById('t1')!['priority'], 0);
      await closeApp(tester, bed);
    });

    testWidgets('접근성: 깃발 이름 「우선순위」, 값은 고른 단계 글자', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      expect(tester.getSemantics(semantics('우선순위')).value, '없음');
      await tapAt(tester, semantics('우선순위'));
      await tapAt(tester, find.text('낮음'));
      expect(tester.getSemantics(semantics('우선순위')).value, '낮음');
      handle.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('§5.1 A11 보관된 목록이면 우선순위 고르기는 편집 막기 토스트, 값은 그대로', (
      tester,
    ) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      final row = bed.harness.remote.tables['lists']!.firstWhere(
        (JsonRow r) => r['id'] == 'list-inbox',
      );
      row
        ..['is_closed'] = true
        ..['version'] = (row['version']! as int) + 1
        ..['changed_at'] = bed.harness.remote.nowText;
      await tester.runAsync(() => bed.harness.engine.pull());
      await settle(tester);
      await tapAt(tester, semantics('우선순위'));
      await tapAt(tester, find.text('높음'));
      expect(inDetail('보관된 목록의 작업은 편집할 수 없습니다.'), findsOneWidget);
      expect(bed.harness.remote.serverTaskById('t1')!['priority'], 0);
      await closeApp(tester, bed);
    });

    testWidgets(
      '§7.1 A11 당겨오기 전에 서버가 보관한 목록이면 우선순위는 서버 거절(LIST_CLOSED)로 되돌아오고 토스트가 뜬다',
      (tester) async {
        final bed = await openChecklistApp(tester);
        await openRow(tester, '장보기');
        // 서버는 이미 보관했지만 이 기기는 아직 모른다: 서버가 쓰기를 LIST_CLOSED 로 거절한다.
        bed.harness.remote.rejectUpdateFor['t1'] = const RemoteException(
          status: 403,
          message: 'LIST_CLOSED',
        );
        await tapAt(tester, semantics('우선순위'));
        await tapAt(tester, find.text('높음'));
        bed.harness.scheduler.advance(const Duration(milliseconds: 500));
        await settle(tester);
        expect(inDetail('보관된 목록의 작업은 편집할 수 없습니다.'), findsOneWidget);
        expect(tester.getSemantics(semantics('우선순위')).value, '없음');
        await closeApp(tester, bed);
      },
    );
  });

  group('§4.5 상단 고정 (ITEM-153)', () {
    testWidgets('⋮ 에는 「상단 고정」이 있고, 누르면 토스트 「상단 고정됨」이며 서버 pinned_at 이 들어간다', (
      tester,
    ) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      await openMore(tester);
      expect(find.text('상단 고정'), findsOneWidget);
      expect(find.text('상단 고정 해제'), findsNothing);
      await tapAt(tester, find.text('상단 고정'));
      expect(inDetail('상단 고정됨'), findsOneWidget);
      expect(bed.harness.remote.serverTaskById('t1')!['pinned_at'], isNotNull);
      await closeApp(tester, bed);
    });

    testWidgets(
      '고정된 뒤에는 ⋮ 의 줄이 「상단 고정 해제」로 바뀌고, 누르면 「상단 고정 해제」 토스트와 pinned_at 비움',
      (tester) async {
        final bed = await openChecklistApp(tester);
        await openRow(tester, '장보기');
        await openMore(tester);
        await tapAt(tester, find.text('상단 고정'));
        await openMore(tester);
        expect(find.text('상단 고정'), findsNothing);
        expect(find.text('상단 고정 해제'), findsOneWidget);
        await tapAt(tester, find.text('상단 고정 해제'));
        expect(inDetail('상단 고정 해제'), findsOneWidget);
        expect(bed.harness.remote.serverTaskById('t1')!['pinned_at'], isNull);
        await closeApp(tester, bed);
      },
    );

    testWidgets('하위 할 일이 있으면 자손(하위·손자)도 함께 고정되고 풀면 함께 풀린다 (Q112)', (
      tester,
    ) async {
      final bed = await openChecklistApp(
        tester,
        seed: (bed) => bed.harness.remote
          ..addTask(
            taskIn('t4', SyncHarness.inboxId, title: '하위', parentId: 't1'),
          )
          ..addTask(
            taskIn('t5', SyncHarness.inboxId, title: '손자', parentId: 't4'),
          ),
      );
      await openRow(tester, '장보기');
      await openMore(tester);
      await tapAt(tester, find.text('상단 고정'));
      for (final id in ['t1', 't4', 't5']) {
        expect(
          bed.harness.remote.serverTaskById(id)!['pinned_at'],
          isNotNull,
          reason: id,
        );
      }
      await openMore(tester);
      await tapAt(tester, find.text('상단 고정 해제'));
      for (final id in ['t1', 't4', 't5']) {
        expect(
          bed.harness.remote.serverTaskById(id)!['pinned_at'],
          isNull,
          reason: id,
        );
      }
      await closeApp(tester, bed);
    });

    testWidgets('§5.1 A11 휴지통의 할 일은 고정도 막힌다', (tester) async {
      final bed = await openChecklistApp(tester);
      await openRow(tester, '장보기');
      final row = bed.harness.remote.tables['tasks']!.firstWhere(
        (JsonRow r) => r['id'] == 't1',
      );
      row
        ..['deleted_at'] = bed.harness.remote.nowText
        ..['version'] = (row['version']! as int) + 1
        ..['changed_at'] = bed.harness.remote.nowText;
      await tester.runAsync(() => bed.harness.engine.pull());
      await settle(tester);
      await openMore(tester);
      await tapAt(tester, find.text('상단 고정'));
      expect(inDetail('휴지통의 작업은 편집할 수 없습니다.'), findsOneWidget);
      expect(bed.harness.remote.serverTaskById('t1')!['pinned_at'], isNull);
      await closeApp(tester, bed);
    });

    testWidgets(
      '⋮ 메뉴는 「상단 고정」·「계획 취소」·「삭제」·「노트로 변환」·「첨부」·「태그」와 별도 카드 「더 보기」뿐이다 (공유 등은 줄 자체가 없다)',
      (tester) async {
        final bed = await openChecklistApp(tester);
        await openRow(tester, '장보기');
        await openMore(tester);
        for (final name in [
          '상단 고정',
          '계획 취소',
          '삭제',
          '하위 할일 추가',
          '부모 작업 연결',
          '노트로 변환',
          '첨부',
          '태그',
          '더 보기',
        ]) {
          expect(
            find.descendant(
              of: find.byKey(const Key('detail-more-sheet')),
              matching: find.text(name),
            ),
            findsOneWidget,
            reason: name,
          );
        }
        // 시트 안의 누를 것은 이 아홉뿐이다 (줄마다 InkWell 하나).
        expect(
          find.descendant(
            of: find.byKey(const Key('detail-more-sheet')),
            matching: find.byType(InkWell),
          ),
          findsNWidgets(9),
        );
        await closeApp(tester, bed);
      },
    );
  });
}
