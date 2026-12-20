import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/layout.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/features/menu/menu_panel.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';

/// 상세 화면의 폭별 모양과 닫기·끌기 (spec §2 S7, B-flutter §4.4, 4B-1 계약 A8·A9·A9b·A10, 단계 2).
/// 위젯 테스트의 기준 데이터는 `openDetailApp` 의 t1 「장보기」·t2 「책 반납」·t3 「메모」(노트).
void main() {
  group('B-flutter §4.4 상세 폭 기준 (S7)', () {
    test('B §4.4 폭 기준값: 패널은 1200 이상, 팝업은 600~1199, 시트는 599 이하', () {
      expect(detailPanelMinWidth, 1200);
      expect(isDetailPanelLayout(1199), isFalse);
      expect(isDetailPanelLayout(1200), isTrue);
      expect(isWideLayout(599), isFalse);
      expect(isWideLayout(600), isTrue);
    });

    test('B §4.4 Q110 [추정] 패널은 열었을 때만 나타난다 (detailPanelOnlyWhenOpen)', () {
      expect(detailPanelOnlyWhenOpen, isTrue);
    });
  });

  group('§2 S7 폭 500: 아래 시트', () {
    testWidgets(
      'S7 B §4.4 폭 500: 제목 영역(`{제목} 열기`)을 누르면 아래 시트가 열리고 화면 아래에 붙으며 뒤 화면은 그대로 있다',
      (tester) async {
        final bed = await openDetailApp(tester);
        expect(detailRoot, findsNothing);
        await openRow(tester, '장보기');

        expect(detailRoot, findsOneWidget);
        expect(find.byType(TaskDetailView), findsOneWidget);
        final rect = tester.getRect(find.byType(TaskDetailView));
        expect(rect.bottom, closeTo(900, 1), reason: '시트는 화면 아래에 붙는다');
        expect(rect.width, 500);
        expect(rect.height, lessThan(900), reason: '처음에는 전체 화면이 아니라 시트');
        expect(rect.height, closeTo(900 * detailSheetHeightFraction, 2));
        expect(
          semantics('상세 닫기'),
          findsNothing,
          reason: '시트에는 ← 가 없다 (가림막·Esc·뒤로가기·아래로 끌기로 닫는다)',
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets('S7 A8 접기·체크 상자·완료 처리는 상세를 열지 않는다', (tester) async {
      final bed = await openDetailApp(tester);
      await tester.tap(semantics('책 반납 완료'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 300));
      await settle(tester);
      expect(detailRoot, findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('S7 A8 닫기 길 ①: 가림막을 누르면 닫히고 같은 목록으로 돌아온다', (tester) async {
      final bed = await openDetailApp(tester);
      await openRow(tester, '장보기');
      expect(detailRoot, findsOneWidget);
      await tester.tapAt(const Offset(250, 100)); // 시트 위 가림막
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(detailRoot, findsNothing);
      expect(semantics('장보기 열기'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('S7 A8 닫기 길 ②: Escape 로 닫힌다', (tester) async {
      final bed = await openDetailApp(tester);
      await openRow(tester, '장보기');
      await pressEscape(tester);
      expect(detailRoot, findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('S7 A8 닫기 길 ③: 안드로이드 뒤로가기(시스템 뒤로)로 닫힌다', (tester) async {
      final bed = await openDetailApp(tester);
      await openRow(tester, '장보기');
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(detailRoot, findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('S7 A8 노트도 같은 열기로 열린다 (할 일·체크리스트·노트 모두 같은 경로)', (tester) async {
      final bed = await openDetailApp(tester);
      await openRow(tester, '메모');
      expect(detailRoot, findsOneWidget);
      await closeApp(tester, bed);
    });
  });

  group('§2 S7 A9b 폭 500: 시트를 위로 끌면 전체 화면, 아래로 끌면 시트·닫힘', () {
    Future<void> drag(
      WidgetTester tester,
      double dy, {
      PointerDeviceKind kind = PointerDeviceKind.touch,
    }) async {
      final strip = find.byKey(const Key('detail-drag-strip'));
      expect(strip, findsOneWidget);
      final gesture = await tester.startGesture(
        tester.getCenter(strip),
        kind: kind,
      );
      const steps = 8;
      for (var i = 0; i < steps; i++) {
        await gesture.moveBy(Offset(0, dy / steps));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
    }

    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      testWidgets(
        'S7 A9b ${kind.name}: 위로 끌면 전체 화면(← 도구 막대), 전체 화면에서 아래로 끌면 시트로 돌아오고, 시트에서 아래로 끌면 닫힌다',
        (tester) async {
          final bed = await openDetailApp(tester);
          await openRow(tester, '장보기');
          final sheetHeight = tester
              .getRect(find.byType(TaskDetailView))
              .height;

          await drag(tester, -200, kind: kind);
          expect(
            tester.getRect(find.byType(TaskDetailView)).height,
            greaterThan(sheetHeight),
            reason: '전체 화면으로 커진다',
          );
          expect(semantics('상세 닫기'), findsOneWidget, reason: '전체 화면은 ← 도구 막대');
          expect(detailRoot, findsOneWidget, reason: '같은 할 일 상세가 그대로 열려 있다');

          await drag(tester, 200, kind: kind);
          expect(
            tester.getRect(find.byType(TaskDetailView)).height,
            closeTo(sheetHeight, 2),
            reason: '시트로 돌아온다',
          );
          expect(semantics('상세 닫기'), findsNothing);

          await drag(tester, 200, kind: kind);
          expect(detailRoot, findsNothing, reason: '시트에서 아래로 끌면 닫힌다');
          await closeApp(tester, bed);
        },
      );
    }

    testWidgets(
      'S7 A9b 상태 표시줄이 있는 기기(윗 안전 영역 100): 전체 화면의 끌기 띠는 안전 영역 아래에 있어 거기서 아래로 끌면 시트로 돌아온다',
      (tester) async {
        tester.view.padding = const FakeViewPadding(top: 100);
        tester.view.viewPadding = const FakeViewPadding(top: 100);
        final bed = await openDetailApp(tester);
        await openRow(tester, '장보기');
        final sheetHeight = tester.getRect(find.byType(TaskDetailView)).height;
        await drag(tester, -200);
        final strip = find.byKey(const Key('detail-drag-strip'));
        expect(
          tester.getTopLeft(strip).dy,
          greaterThanOrEqualTo(100),
          reason: '띠가 상태 표시줄 밑에 가리지 않는다',
        );
        expect(tester.getTopLeft(find.byType(TaskDetailView)).dy, 100);
        await drag(tester, 200);
        expect(
          tester.getRect(find.byType(TaskDetailView)).height,
          closeTo(sheetHeight, 2),
          reason: '시트로 돌아온다',
        );
        await closeApp(tester, bed);
      },
    );

    testWidgets('S7 A9b 전체 화면에서 ← 로 닫을 수 있다', (tester) async {
      final bed = await openDetailApp(tester);
      await openRow(tester, '장보기');
      await drag(tester, -200);
      await tester.tap(semantics('상세 닫기'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(detailRoot, findsNothing);
      await closeApp(tester, bed);
    });
  });

  group('§2 S7 폭 600~1199: 가운데 팝업', () {
    for (final width in [600.0, 900.0, 1199.0]) {
      testWidgets('S7 B §4.4 폭 ${width.toInt()}: 가운데 팝업이 열리고 ← 로 닫는다', (
        tester,
      ) async {
        final bed = await openDetailApp(tester, size: Size(width, 900));
        await openRow(tester, '장보기');
        expect(find.byType(Dialog), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
        final rect = tester.getRect(find.byType(TaskDetailView));
        expect(rect.center.dx, closeTo(width / 2, 2), reason: '가운데');
        expect(rect.width, lessThan(width));
        expect(find.byType(MenuPanel), findsOneWidget, reason: '메뉴는 뒤에 그대로');
        await tester.tap(semantics('상세 닫기'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        expect(detailRoot, findsNothing);
        await closeApp(tester, bed);
      });
    }

    testWidgets('S7 A8 팝업은 바깥(가림막)을 누르거나 Esc 로도 닫힌다', (tester) async {
      final bed = await openDetailApp(tester, size: const Size(900, 900));
      await openRow(tester, '장보기');
      await tester.tapAt(const Offset(5, 5));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(detailRoot, findsNothing);
      await openRow(tester, '장보기');
      await pressEscape(tester);
      expect(detailRoot, findsNothing);
      await closeApp(tester, bed);
    });
  });

  group('§2 S7 폭 1200 이상: 오른쪽 패널 (열었을 때만, D-62)', () {
    for (final width in [1200.0, 1400.0]) {
      testWidgets(
        'S7 B §4.4 폭 ${width.toInt()}: 열기 전에는 패널이 없고(빈 셋째 단 없음), 열면 오른쪽 셋째 단이며 닫으면 사라진다',
        (tester) async {
          final bed = await openDetailApp(tester, size: Size(width, 900));
          expect(
            find.byType(TaskDetailView),
            findsNothing,
            reason: '열기 전에는 패널이 없다',
          );
          final listWidthBefore = tester
              .getSize(find.byKey(const Key('list-column')))
              .width;

          await openRow(tester, '장보기');
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(BottomSheet), findsNothing);
          final panel = tester.getRect(find.byType(TaskDetailView));
          expect(panel.right, closeTo(width, 1), reason: '오른쪽에 붙는다');
          expect(panel.width, detailPanelWidth);
          expect(
            find.byType(MenuPanel),
            findsOneWidget,
            reason: '메뉴·목록·상세 셋째 단',
          );
          expect(
            tester.getSize(find.byKey(const Key('list-column'))).width,
            lessThan(listWidthBefore),
            reason: '목록 폭이 패널만큼 줄어든다',
          );

          await tester.tap(semantics('상세 닫기'));
          await settle(tester);
          expect(find.byType(TaskDetailView), findsNothing);
          expect(
            tester.getSize(find.byKey(const Key('list-column'))).width,
            listWidthBefore,
          );
          await closeApp(tester, bed);
        },
      );
    }

    testWidgets('S7 A9 패널을 연 채 다른 행을 누르면 패널이 그 할 일로 바뀐다', (tester) async {
      final bed = await openDetailApp(tester, size: const Size(1400, 900));
      await openRow(tester, '장보기');
      expect(find.text('우유'), findsOneWidget, reason: '장보기의 본문');
      await tester.tap(semantics('책 반납 열기'));
      await settle(tester);
      expect(find.byType(TaskDetailView), findsOneWidget);
      expect(find.text('우유'), findsNothing);
      final field = tester.widget<TextField>(detailTitleField);
      expect(field.controller!.text, '책 반납');
      await closeApp(tester, bed);
    });

    for (final width in [1200.0, 1400.0]) {
      testWidgets(
        'S7 A8 폭 ${width.toInt()}: 행을 눌러 패널을 연 직후(패널 안을 누르지 않고) Esc 를 누르면 닫힌다',
        (tester) async {
          final bed = await openDetailApp(tester, size: Size(width, 900));
          await openRow(tester, '장보기');
          await pressEscape(tester);
          expect(find.byType(TaskDetailView), findsNothing);
          await openRow(tester, '장보기');
          await tester.tap(semantics('책 반납 열기'));
          await settle(tester);
          await pressEscape(tester);
          expect(find.byType(TaskDetailView), findsNothing);
          await closeApp(tester, bed);
        },
      );
    }

    testWidgets('S7 A8 패널 위에 ⋮ 메뉴가 떠 있을 때의 Esc 는 메뉴만 닫고 패널은 남는다', (
      tester,
    ) async {
      final bed = await openDetailApp(tester, size: const Size(1400, 900));
      await openRow(tester, '장보기');
      await tester.tap(semantics('상세 더보기'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await pressEscape(tester);
      expect(find.byType(TaskDetailView), findsOneWidget);
      expect(find.text('노트로 변환'), findsNothing);
      await pressEscape(tester);
      expect(find.byType(TaskDetailView), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('S7 A8 패널은 Esc 로도 닫힌다', (tester) async {
      final bed = await openDetailApp(tester, size: const Size(1400, 900));
      await openRow(tester, '장보기');
      await tester.tap(detailTitleField);
      await pressEscape(tester);
      expect(find.byType(TaskDetailView), findsNothing);
      await closeApp(tester, bed);
    });
  });

  group('§2 S7 A10 골격의 영역과 접근성 이름', () {
    testWidgets(
      'S7 A10 할 일: 도구 막대(목록 이름)·날짜 줄(「날짜 및 주의사항」)·제목·본문 칸이 있고, 「제목 없음 열기」·하위 할 일 추가 줄은 없다',
      (tester) async {
        final bed = await openDetailApp(tester);
        await openRow(tester, '장보기');
        expect(find.text('기본함'), findsWidgets);
        expect(find.text('날짜 및 주의사항'), findsOneWidget);
        expect(semantics('상세 제목'), findsWidgets);
        expect(semantics('상세 본문'), findsWidgets);
        expect(
          tester.widget<TextField>(detailTitleField).controller!.text,
          '장보기',
        );
        expect(
          tester.widget<TextField>(detailBodyField).controller!.text,
          '우유',
        );
        // 하위 할 일 칸의 「+ 하위 할일 추가」 줄은 있다 (§5.5, 4B-2). 「제목 없음 열기」 줄(하위)은 없다.
        expect(find.text('하위 할일 추가'), findsOneWidget);
        expect(semantics('하위 제목 없음 열기'), findsNothing);
        // 4B-3: 입력 막대에 📎 가 하나 있다 (⋮ 시트는 닫혀 있다).
        expect(find.byIcon(Icons.attach_file), findsOneWidget);
        await closeApp(tester, bed);
      },
    );

    testWidgets('S7 A10 노트는 날짜 줄이 없다', (tester) async {
      final bed = await openDetailApp(tester);
      await openRow(tester, '메모');
      expect(find.text('날짜 및 주의사항'), findsNothing);
      expect(semantics('상세 제목'), findsWidgets);
      await closeApp(tester, bed);
    });

    testWidgets('S7 A10 하위 할 일은 있는 것만 읽기 전용으로 보인다 (눌러도 아무 일 없는 버튼이 아님)', (
      tester,
    ) async {
      final bed = await openDetailApp(
        tester,
        seed: (bed) {
          bed.harness.remote.addTask(
            taskIn('t4', 'list-inbox', title: '조사', parentId: 't1'),
          );
        },
      );
      await openRow(tester, '장보기');
      expect(
        find.descendant(
          of: find.byType(TaskDetailView),
          matching: find.text('조사'),
        ),
        findsOneWidget,
      );
      // 하위 줄은 이제 `하위 조사 열기` 단추 하나다 (§5.5 H-l, 4B-2): 제목 글자 노드는 남고, 줄 전체가 그 이름의 단추다.
      expect(semantics('하위 조사 열기'), findsOneWidget);
      await closeApp(tester, bed);
    });
  });
}
