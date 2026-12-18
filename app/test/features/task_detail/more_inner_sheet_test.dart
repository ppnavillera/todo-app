import 'package:flutter/widgets.dart' show Key, Size;
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// ⋮ 메뉴 바깥의 「더 보기」 줄과 안쪽 시트 (B §4.4 더 보기, spec §5.3 4, 4B-2 A8·A23·A24, V16, D-69).
void main() {
  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('가운데 팝업(900)', Size(900, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    group('B §4.4 더 보기 $frame', () {
      testWidgets(
        'B §4.4 §5.5 A23 ⋮ 메뉴에는 별도 카드로 「더 보기」가 있고, 「하위 할일 추가」·「부모 작업 연결」 줄이 「더 보기」 카드가 아닌 흰 카드에 있다',
        (tester) async {
          final bed = await openDetailApp(tester, size: size);
          await openRow(tester, '장보기');
          await tapAt(tester, semantics('상세 더보기'));
          expect(semantics('더 보기'), findsOneWidget);
          expect(
            find.byKey(const Key('detail-more-extra-card')),
            findsOneWidget,
          );
          final sheet = find.byKey(const Key('detail-more-sheet'));
          expect(
            find.descendant(of: sheet, matching: find.text('하위 할일 추가')),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(const Key('detail-more-extra-card')),
              matching: find.text('하위 할일 추가'),
            ),
            findsNothing,
          );
          expect(
            find.descendant(of: sheet, matching: find.text('부모 작업 연결')),
            findsOneWidget,
          );
          await closeApp(tester, bed);
        },
      );

      testWidgets(
        'B §4.4 V16 「더 보기」를 고르면 ⋮ 시트가 안쪽 시트로 갈아 끼워진다 (두 시트가 겹치지 않는다)',
        (tester) async {
          final bed = await openDetailApp(tester, size: size);
          await openRow(tester, '장보기');
          await tapAt(tester, semantics('상세 더보기'));
          await tapAt(tester, semantics('더 보기'));
          expect(
            find.byKey(const Key('detail-more-inner-sheet')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('detail-more-card')),
            findsNothing,
            reason: '⋮ 시트는 사라졌다',
          );
          expect(semantics('상단 고정'), findsNothing);
          expect(semantics('더 보기 메뉴'), findsOneWidget);
          expect(semantics('더 보기 닫기'), findsOneWidget);
          expect(semantics('저장 후 추가'), findsOneWidget);
          expect(detailRoot, findsOneWidget, reason: '상세는 그대로 있다');
          await closeApp(tester, bed);
        },
      );

      testWidgets(
        'B §4.4 안쪽 시트에는 「저장 후 추가」 한 줄만 있고 하위·부모 줄은 없다 (원본 화면 19b, D-69)',
        (tester) async {
          final bed = await openDetailApp(tester, size: size);
          await openRow(tester, '장보기');
          await tapAt(tester, semantics('상세 더보기'));
          await tapAt(tester, semantics('더 보기'));
          final card = find.byKey(const Key('detail-more-inner-card'));
          expect(card, findsOneWidget);
          expect(
            find.descendant(of: card, matching: find.text('저장 후 추가')),
            findsOneWidget,
          );
          for (final name in ['하위 할일 추가', '부모 작업 연결']) {
            expect(
              find.descendant(of: card, matching: find.text(name)),
              findsNothing,
              reason: name,
            );
          }
          await closeApp(tester, bed);
        },
      );

      testWidgets('B §4.4 V16 안쪽 시트의 왼쪽 ✕ 는 안쪽 시트만 닫고 상세는 남는다', (tester) async {
        final bed = await openDetailApp(tester, size: size);
        await openRow(tester, '장보기');
        await tapAt(tester, semantics('상세 더보기'));
        await tapAt(tester, semantics('더 보기'));
        await tapAt(tester, semantics('더 보기 닫기'));
        expect(find.byKey(const Key('detail-more-inner-sheet')), findsNothing);
        expect(detailRoot, findsOneWidget);
        await closeApp(tester, bed);
      });

      testWidgets('B §4.4 V16 안쪽 시트에서 Esc 는 안쪽만 닫고 상세는 남고, 다음 Esc 가 상세를 닫는다', (
        tester,
      ) async {
        final bed = await openDetailApp(tester, size: size);
        await openRow(tester, '장보기');
        await tapAt(tester, semantics('상세 더보기'));
        await tapAt(tester, semantics('더 보기'));
        await pressEscape(tester);
        expect(find.byKey(const Key('detail-more-inner-sheet')), findsNothing);
        expect(detailRoot, findsOneWidget, reason: '상세는 남는다');
        await pressEscape(tester);
        expect(detailRoot, findsNothing, reason: '다음 Esc 가 상세를 닫는다');
        await closeApp(tester, bed);
      });

      testWidgets('B §4.4 노트에서도 「더 보기」가 있다', (tester) async {
        final bed = await openDetailApp(tester, size: size);
        await openRow(tester, '메모');
        await tapAt(tester, semantics('상세 더보기'));
        expect(semantics('더 보기'), findsOneWidget);
        await closeApp(tester, bed);
      });
    });
  }
}
