import 'package:flutter/widgets.dart' show EditableText, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 「저장 후 추가」: 이전 할 일 바로 뒤에 같은 목록·모드로 새 상세를 연다 (spec §5.3 F4, B §4.4 더 보기, 4B-2 A9·A10, V16, D-69).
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

  Future<List<JsonRow>> localTasks(WidgetTester tester, AppTestBed bed) async =>
      (await tester.runAsync(() => bed.harness.localTasks()))!;

  Iterable<JsonRow> blanks(List<JsonRow> rows) =>
      rows.where((r) => r['title'] == '' && r['deleted_at'] == null);

  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('가운데 팝업(900)', Size(900, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    group('§5.3 저장 후 추가 $frame', () {
      testWidgets(
        '§5.3 4·6 「저장 후 추가」 → 이전 할 일 바로 뒤에 같은 목록의 빈 새 행이 생기고 새 상세의 제목 칸에 커서가 간다',
        (tester) async {
          final bed = await openDetailApp(tester, size: size);
          await openRow(tester, '장보기');
          await saveAndAdd(tester);

          final fresh = blanks(await localTasks(tester, bed)).toList();
          expect(fresh, hasLength(1));
          expect(fresh.single['list_id'], SyncHarness.inboxId);
          expect(fresh.single['kind'], 'text');
          expect(fresh.single['sort_order'], 1.5, reason: '장보기(1)와 책 반납(2) 사이');
          expect(detailRoot, findsOneWidget);
          final titleEditable = find.descendant(
            of: semantics('상세 제목'),
            matching: find.byType(EditableText),
          );
          expect(
            tester.widget<EditableText>(titleEditable).focusNode.hasFocus,
            isTrue,
            reason: '제목 칸에 커서',
          );
          await closeApp(tester, bed);
        },
      );

      testWidgets('§5.3 4 노트에서 「저장 후 추가」 하면 새 행도 노트이다', (tester) async {
        final bed = await openDetailApp(tester, size: size);
        await openRow(tester, '메모');
        await saveAndAdd(tester);
        expect(blanks(await localTasks(tester, bed)).single['kind'], 'note');
        await closeApp(tester, bed);
      });

      testWidgets('§5.3 2 이전 상세의 쓰다 만 글은 새 행을 만들기 전에 저장된다', (tester) async {
        final bed = await openDetailApp(tester, size: size);
        await openRow(tester, '장보기');
        await tester.enterText(detailTitleField, '장보기 고침');
        await saveAndAdd(tester);
        final rows = await localTasks(tester, bed);
        expect(rows.firstWhere((r) => r['id'] == 't1')['title'], '장보기 고침');
        await closeApp(tester, bed);
      });
    });
  }

  group('§5.3 저장 후 추가 한도 (Q118 H-m, Q125)', () {
    Future<AppTestBed> openBigList(WidgetTester tester, int count) async {
      final bed = await openChecklistApp(
        tester,
        size: const Size(1400, 900),
        seed: (b) {
          b.harness.remote.addList(listRow('l-big', '업무'));
          for (var i = 0; i < count; i++) {
            b.harness.remote.addTask(
              taskIn('b$i', 'l-big', title: '일$i', sortOrder: 1.0 + i),
            );
          }
        },
      );
      await tester.tap(menuLine('업무'));
      await settle(tester);
      return bed;
    }

    testWidgets(
      '§5.3 1 ITEM-159 98 개 개인 목록 + 1 은 한도 안내만 나오고 새 행도 없고 상세는 그대로다 (H-m)',
      (tester) async {
        final bed = await openBigList(tester, 98);
        await openRow(tester, '일0');
        await saveAndAdd(tester);
        expect(
          find.textContaining('할일의 개수 제한에 도달했습니다'),
          findsOneWidget,
          reason: '한도 안내 문구',
        );
        expect(detailRoot, findsOneWidget);
        final rows = await localTasks(tester, bed);
        expect(blanks(rows), isEmpty);
        expect(rows.where((r) => r['list_id'] == 'l-big'), hasLength(98));
        await closeApp(tester, bed);
      },
    );

    testWidgets('§5.3 1 97 개 개인 목록 + 1 은 통과해 새 상세가 열린다 (경계)', (tester) async {
      final bed = await openBigList(tester, 97);
      await openRow(tester, '일0');
      await saveAndAdd(tester);
      expect(find.textContaining('할일의 개수 제한'), findsNothing);
      expect(
        blanks(
          await localTasks(tester, bed),
        ).where((r) => r['list_id'] == 'l-big'),
        hasLength(1),
      );
      await closeApp(tester, bed);
    });

    testWidgets(
      '§5.3 Q125 A10 「전체」 보기에서 연 상세: 서버 T5 가 새 행을 거절하면 한도 안내가 뜬 뒤 상세가 닫히고 새 행은 남지 않는다',
      (tester) async {
        final bed = await openBigList(tester, 3);
        await tester.tap(menuLine('전체'));
        await settle(tester);
        await openRow(tester, '일0');
        bed.harness.remote.insertErrors.add(
          const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'),
        );
        await saveAndAdd(tester);
        await settle(tester, rounds: 10);
        expect(detailRoot, findsOneWidget, reason: '안내를 보여 주는 동안 상세는 남는다');
        expect(
          find.descendant(
            of: semantics('상세 안내'),
            matching: find.textContaining('할일의 개수 제한에 도달했습니다'),
          ),
          findsOneWidget,
          reason: '상세의 안내 줄에 한도 문구',
        );
        await advanceApp(tester, bed, const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester, rounds: 10);
        expect(detailRoot, findsNothing, reason: '안내 뒤에 닫힌다');
        expect(blanks(await localTasks(tester, bed)), isEmpty);
        await closeApp(tester, bed);
      },
    );
  });
}
