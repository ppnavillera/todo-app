import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 넓은 폭의 상세 (B-flutter §4.4: 태블릿·폴더블·가로 화면도 같은 폭 기준). 1200 이상의 오른쪽 패널은 아래 안전 영역·자판을 비우고
/// 안드로이드 뒤로가기로 닫히며, 600~1199 의 가운데 팝업은 가로 휴대폰에서 자판이 올라와도 넘치지 않고 고치는 칸이 보인다
/// (4B-3 검수 2회차 필수 수정 2~4). 기기 값: Pixel_6a 가로 914×411(밀도 420)·1200×540(밀도 320).
void main() {
  final tagBox = find.byKey(const Key('tag-field-box'));
  const barNames = ['태그 입력', '체크리스트로 변환', '첨부 추가'];

  void resetViewAfter(WidgetTester tester) {
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);
  }

  Future<void> rest(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  /// 자판이 뜬다. 실제 기기는 그동안 `padding.bottom` 이 0 이고 `viewPadding.bottom` 은 그대로다 (가짜 뷰는 이 계산을 대신하지 않는다).
  Future<void> raiseKeyboard(
    WidgetTester tester, {
    required double keyboard,
    double top = 0,
  }) async {
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    tester.view.padding = FakeViewPadding(top: top);
    await rest(tester);
  }

  group('§4.4 A38 오른쪽 패널(1200×540)의 아래 안전 영역과 자판', () {
    const size = Size(1200, 540);
    const navBar = 24.0;
    const keyboard = 261.0;

    Future<AppTestBed> open(WidgetTester tester) async {
      final bed = await openDetailApp(tester, size: size);
      tester.view.padding = const FakeViewPadding(bottom: navBar);
      tester.view.viewPadding = const FakeViewPadding(bottom: navBar);
      resetViewAfter(tester);
      await settle(tester);
      await openRow(tester, '장보기');
      return bed;
    }

    testWidgets('§4.4 A38 내비게이션 바가 있으면 입력 막대 단추가 그 위에 있고 눌린다', (tester) async {
      final bed = await open(tester);
      for (final label in barNames) {
        final rect = tester.getRect(semantics(label));
        expect(
          rect.bottom,
          closeTo(size.height - navBar, 0.5),
          reason: '「$label」 아래 끝: $rect',
        );
      }
      await tester.tapAt(tester.getCenter(semantics('첨부 추가')));
      await rest(tester);
      expect(semantics('파일'), findsOneWidget);
      await closeApp(tester, bed);
    });

    testWidgets('§4.4 A38 자판이 뜨면 막대는 자판 바로 위다 (아래 여백이 두 번 더해지지 않는다)', (
      tester,
    ) async {
      final bed = await open(tester);
      await raiseKeyboard(tester, keyboard: keyboard);
      for (final label in barNames) {
        expect(
          tester.getRect(semantics(label)).bottom,
          closeTo(size.height - keyboard, 0.5),
          reason: '「$label」',
        );
      }
      await closeApp(tester, bed);
    });

    testWidgets('§4.4 A38 태그 칸을 연 채 자판이 뜨면 칸이 자판 위에 있고 친 글이 보인다', (
      tester,
    ) async {
      final bed = await open(tester);
      await tester.tap(semantics('태그 입력'));
      await rest(tester);
      await raiseKeyboard(tester, keyboard: keyboard);
      await tester.enterText(
        find.descendant(of: tagBox, matching: find.byType(TextField)),
        '장보기태그',
      );
      await rest(tester);
      final box = tester.getRect(tagBox);
      expect(box.bottom, lessThanOrEqualTo(size.height - keyboard + 0.5));
      expect(box.top, greaterThanOrEqualTo(0));
      expect(find.text('장보기태그'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester, bed);
    });
  });

  group('§4.4 A8 오른쪽 패널(1400)의 안드로이드 뒤로가기', () {
    const size = Size(1400, 900);

    /// 앱을 나가려는 호출(`SystemNavigator.pop`) 수.
    List<String> watchExits(WidgetTester tester) {
      final exits = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.pop') {
            exits.add(call.method);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      return exits;
    }

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await rest(tester);
    }

    Future<AppTestBed> open(WidgetTester tester) => openDetailApp(
      tester,
      size: size,
      seed: (bed) => bed.harness.remote.addTask(
        taskIn('c1', SyncHarness.inboxId, title: '조사', parentId: 't1'),
      ),
    );

    testWidgets('§4.4 A8 패널이 열려 있으면 뒤로가기는 앱을 나가지 않고 패널을 닫는다', (tester) async {
      final bed = await open(tester);
      final exits = watchExits(tester);
      await openRow(tester, '장보기');
      expect(detailRoot, findsOneWidget);

      await back(tester);
      expect(detailRoot, findsNothing, reason: '패널이 닫힌다');
      expect(exits, isEmpty, reason: '앱을 나가지 않는다');

      await back(tester);
      expect(exits, hasLength(1), reason: '패널이 없으면 뒤로가기는 앱의 것이다');
      await closeApp(tester, bed);
    });

    testWidgets('§4.4 A8 태그 칸이 열려 있어도 뒤로가기는 패널을 닫는다', (tester) async {
      final bed = await open(tester);
      final exits = watchExits(tester);
      await openRow(tester, '장보기');
      await tester.tap(semantics('태그 입력'));
      await rest(tester);
      expect(tagBox, findsOneWidget);

      await back(tester);
      expect(detailRoot, findsNothing);
      expect(exits, isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§5.5 A27 하위로 들어가 있으면 뒤로가기는 한 단계씩 돌아간 뒤 패널을 닫는다', (
      tester,
    ) async {
      final bed = await open(tester);
      final exits = watchExits(tester);
      await openRow(tester, '장보기');
      await tester.tap(semantics('하위 조사 열기'));
      await rest(tester);
      expect(semantics('상세 뒤로'), findsOneWidget);

      await back(tester);
      expect(semantics('상세 뒤로'), findsNothing, reason: '부모로 돌아간다');
      expect(detailRoot, findsOneWidget, reason: '패널은 남는다');

      await back(tester);
      expect(detailRoot, findsNothing);
      expect(exits, isEmpty);
      await closeApp(tester, bed);
    });

    testWidgets('§4.4 A8 위에 창이 떠 있으면 뒤로가기는 그 창만 닫는다', (tester) async {
      final bed = await open(tester);
      final exits = watchExits(tester);
      await openRow(tester, '장보기');
      await tester.tap(semantics('상세 더보기'));
      await rest(tester);
      expect(semantics('첨부'), findsOneWidget);

      await back(tester);
      expect(semantics('첨부'), findsNothing, reason: '⋮ 시트만 닫힌다');
      expect(detailRoot, findsOneWidget);
      expect(exits, isEmpty);
      await closeApp(tester, bed);
    });
  });

  group('§4.4 A38 가로 휴대폰(914×411)의 가운데 팝업과 자판', () {
    const size = Size(914, 411);
    const statusBar = 24.0;
    const keyboard = 265.0;
    const visibleBottom = 411.0 - keyboard;

    Future<AppTestBed> open(WidgetTester tester) async {
      final bed = await openDetailApp(tester, size: size);
      tester.view.padding = const FakeViewPadding(top: statusBar);
      tester.view.viewPadding = const FakeViewPadding(top: statusBar);
      resetViewAfter(tester);
      await settle(tester);
      await openRow(tester, '장보기');
      return bed;
    }

    /// [field] 가 자판 위에서 눈에 보인다: 그 칸을 담은 스크롤 영역 안에 통째로 들어 있다.
    void expectVisible(WidgetTester tester, Finder field, String reason) {
      final rect = tester.getRect(field);
      expect(
        rect.top,
        greaterThanOrEqualTo(statusBar - 0.5),
        reason: '$reason $rect',
      );
      expect(
        rect.bottom,
        lessThanOrEqualTo(visibleBottom + 0.5),
        reason: '$reason $rect',
      );
      final scroll = find.ancestor(
        of: field,
        matching: find.byType(SingleChildScrollView),
      );
      if (scroll.evaluate().isNotEmpty) {
        final viewport = tester.getRect(scroll.first);
        expect(
          rect.top,
          greaterThanOrEqualTo(viewport.top - 0.5),
          reason: '$reason $rect / $viewport',
        );
        expect(
          rect.bottom,
          lessThanOrEqualTo(viewport.bottom + 0.5),
          reason: '$reason $rect / $viewport',
        );
      }
    }

    /// [editable] 에서 치는 자리(커서)가 자판 위, 그 칸을 담은 스크롤 영역 안에 있다.
    void expectCaretVisible(
      WidgetTester tester,
      Finder editable,
      String reason,
    ) {
      final state = tester.state<EditableTextState>(editable);
      final render = state.renderEditable;
      final caret = MatrixUtils.transformRect(
        render.getTransformTo(null),
        render.getLocalRectForCaret(state.textEditingValue.selection.extent),
      );
      final viewport = tester.getRect(
        find
            .ancestor(
              of: editable,
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      );
      expect(
        viewport.bottom,
        lessThanOrEqualTo(visibleBottom + 0.5),
        reason: '$reason $viewport',
      );
      expect(
        caret.top,
        greaterThanOrEqualTo(viewport.top - 1),
        reason: '$reason $caret / $viewport',
      );
      expect(
        caret.bottom,
        lessThanOrEqualTo(viewport.bottom + 1),
        reason: '$reason $caret / $viewport',
      );
    }

    for (final (name, finder) in [
      ('제목', () => detailTitleField),
      ('본문', () => detailBodyField),
    ]) {
      testWidgets('§4.4 A38 $name 칸을 누르고 자판이 뜨면 넘치지 않고 그 칸이 보이며 포커스가 남는다', (
        tester,
      ) async {
        final bed = await open(tester);
        await tester.tap(finder());
        await rest(tester);
        await raiseKeyboard(tester, keyboard: keyboard, top: statusBar);
        expect(tester.takeException(), isNull, reason: '넘침이 없다');
        final editable = find.descendant(
          of: finder(),
          matching: find.byType(EditableText),
        );
        expect(
          tester.widget<EditableText>(editable).focusNode.hasFocus,
          isTrue,
          reason: '포커스를 잃으면 자판이 닫힌다',
        );
        // 본문은 두 줄 이상이라 낮은 자리에 다 못 들어간다: 치는 줄(커서)이 보이면 된다.
        expectCaretVisible(tester, editable, '$name 커서');
        await closeApp(tester, bed);
      });
    }

    testWidgets('§4.4 A38 태그 칸을 연 채 자판이 뜨면 넘치지 않고 칸이 보이며 포커스가 남는다', (
      tester,
    ) async {
      final bed = await open(tester);
      await tester.tap(semantics('태그 입력'));
      await rest(tester);
      final input = find.descendant(
        of: tagBox,
        matching: find.byType(EditableText),
      );
      await tester.tap(input);
      await rest(tester);
      await raiseKeyboard(tester, keyboard: keyboard, top: statusBar);
      expect(tester.takeException(), isNull, reason: '넘침이 없다');
      expect(tester.widget<EditableText>(input).focusNode.hasFocus, isTrue);
      expectVisible(tester, tagBox, '태그 칸');
      await closeApp(tester, bed);
    });

    testWidgets('§4.4 A38 자판이 내려가면 머리 도구 막대와 입력 막대가 다시 보인다', (tester) async {
      final bed = await open(tester);
      final closeBefore = tester.getRect(semantics('상세 닫기'));
      final tagBefore = tester.getRect(semantics('태그 입력'));
      await tester.tap(detailTitleField);
      await rest(tester);
      await raiseKeyboard(tester, keyboard: keyboard, top: statusBar);
      tester.view.viewInsets = FakeViewPadding.zero;
      await rest(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(semantics('상세 닫기')), closeBefore);
      expect(tester.getRect(semantics('태그 입력')), tagBefore);
      await closeApp(tester, bed);
    });
  });
}
