import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/input_focus/input_focus_stub.dart' as stub;
import 'package:todo_app/platform/input_focus/web/input_focus_web.dart' as web;

/// 단추를 누른 뒤 글 칸의 포커스를 돌려주는 플랫폼 구현 (spec §5.7 「#」 단추 뒤 이어 치기, 4B-2 A18·A19, 검수 1회차 필수 수정 1).
/// 웹의 포커스 이탈(DOM)은 위젯 테스트로 만들 수 없어, 여기서는 Flutter 쪽 동작(놓았다 다시 잡기·커서 되돌리기)만 본다.
/// 실제 접근성 켠 웹에서의 입력과 접근성 끈 웹의 입력(포커스를 놓지 않는 갈래)은 평가자 웹 스크립트 A18·A19(`sprint-4B-2.mjs`·`-nosem.mjs`)가 본다.
/// (위젯 테스트에서는 접근성이 늘 켜진 것으로 읽혀 끈 갈래를 따로 만들 수 없다.)
void main() {
  Future<(TextEditingController, FocusNode)> pumpField(
    WidgetTester tester,
  ) async {
    final controller = TextEditingController(text: 'ab #');
    controller.selection = const TextSelection.collapsed(offset: 4);
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(controller: controller, focusNode: focus),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    return (controller, focus);
  }

  testWidgets(
    '§5.7 A19 웹 구현: 포커스를 놓았다가 지연 시간 뒤에 다시 잡고, 웹 한 줄 칸이 포커스를 받으며 글 전체를 골라도 커서를 되돌린다',
    (tester) async {
      debugDefaultTargetPlatformOverride =
          TargetPlatform.macOS; // selectAllOnFocus 가 켜지는 데스크톱·웹과 같은 갈래
      final semantics = tester.ensureSemantics(); // 접근성 켠 모드
      try {
        final (controller, focus) = await pumpField(tester);

        final timer = web.returnFocusToTextField(
          focusNode: focus,
          controller: controller,
          cursor: 4,
        );
        await tester.pump();
        expect(timer, isNotNull);
        expect(focus.hasPrimaryFocus, isFalse, reason: '먼저 놓는다');

        await tester.pump(
          web.webInputRefocusDelay + const Duration(milliseconds: 1),
        );
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue, reason: '지연 시간 뒤에 다시 잡는다');
        expect(controller.text, 'ab #');
        expect(controller.selection, const TextSelection.collapsed(offset: 4));
      } finally {
        debugDefaultTargetPlatformOverride = null;
        semantics.dispose();
      }
    },
  );

  testWidgets('§5.7 A19 웹 구현: 지연 시간 전에 타이머를 취소하면 다시 잡지 않는다 (칸이 사라질 때)', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final (controller, focus) = await pumpField(tester);
    final timer = web.returnFocusToTextField(
      focusNode: focus,
      controller: controller,
      cursor: 4,
    )!;
    timer.cancel();
    await tester.pump(web.webInputRefocusDelay * 2);
    expect(focus.hasPrimaryFocus, isFalse);
    semantics.dispose();
  });

  testWidgets('§5.7 A19 웹이 아닌 구현: 포커스를 잃지 않고 타이머도 없다', (tester) async {
    final (controller, focus) = await pumpField(tester);
    final timer = stub.returnFocusToTextField(
      focusNode: focus,
      controller: controller,
      cursor: 4,
    );
    await tester.pump();
    expect(timer, isNull);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(controller.selection, const TextSelection.collapsed(offset: 4));
  });

  // 4B-3 단계 1 (평가자 권장 (a)): 접근성 상태 읽기와 지연 실행을 주입해 켜짐·꺼짐 두 갈래를 모두 본다 (위 주석의 「끈 갈래를 못 만든다」가 풀린다).
  group('§5.7 4B-3 A8 (4) 주입 자리: 접근성 상태 읽기·지연 실행을 가짜로 바꿔 두 갈래를 본다', () {
    final scheduled = <({Duration delay, void Function() callback})>[];
    Timer fakeSchedule(Duration delay, void Function() callback) {
      scheduled.add((delay: delay, callback: callback));
      return Timer(const Duration(hours: 1), () {});
    }

    setUp(scheduled.clear);

    testWidgets(
      '§5.7 A8 (4) 켜짐: 곧바로 포커스를 놓고(unfocus) webInputRefocusDelay 뒤에 다시 잡으며(requestFocus) 커서를 되돌린다',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        final (controller, focus) = await pumpField(tester);
        final timer = web.returnFocusToTextField(
          focusNode: focus,
          controller: controller,
          cursor: 4,
          semanticsEnabled: () => true,
          schedule: fakeSchedule,
        );
        await tester.pump();

        expect(focus.hasPrimaryFocus, isFalse, reason: '켜짐: 먼저 unfocus 한다');
        expect(scheduled, hasLength(1));
        expect(scheduled.single.delay, web.webInputRefocusDelay);

        scheduled.single.callback();
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue, reason: '지연 뒤 requestFocus');
        expect(controller.selection, const TextSelection.collapsed(offset: 4));
        timer?.cancel();
        debugDefaultTargetPlatformOverride = null;
      },
    );

    testWidgets(
      '§5.7 A8 (4) 꺼짐: unfocus 없이 requestFocus 한 번뿐이고 지연 실행을 부르지 않는다 (null 을 돌려준다)',
      (tester) async {
        final (controller, focus) = await pumpField(tester);
        focus.unfocus();
        await tester.pump();
        expect(focus.hasPrimaryFocus, isFalse);

        final timer = web.returnFocusToTextField(
          focusNode: focus,
          controller: controller,
          cursor: 4,
          semanticsEnabled: () => false,
          schedule: fakeSchedule,
        );
        await tester.pump();

        expect(timer, isNull);
        expect(scheduled, isEmpty, reason: '꺼짐: 지연 실행 자체가 없다');
        expect(focus.hasPrimaryFocus, isTrue);
      },
    );

    testWidgets('§5.7 A8 (4) 꺼짐: 포커스가 이미 있는 칸을 놓지 않는다(unfocus 를 부르지 않는다)', (
      tester,
    ) async {
      final (controller, focus) = await pumpField(tester);
      var lostFocus = false;
      focus.addListener(() => lostFocus = lostFocus || !focus.hasPrimaryFocus);
      web.returnFocusToTextField(
        focusNode: focus,
        controller: controller,
        cursor: 4,
        semanticsEnabled: () => false,
        schedule: fakeSchedule,
      );
      await tester.pump();
      expect(lostFocus, isFalse);
    });

    testWidgets(
      '§5.7 A8 (4) 웹이 아닌 구현도 같은 선택 매개변수를 받는다 (R-a) — 무시하고 requestFocus 한 번',
      (tester) async {
        final (controller, focus) = await pumpField(tester);
        focus.unfocus();
        await tester.pump();
        final timer = stub.returnFocusToTextField(
          focusNode: focus,
          controller: controller,
          cursor: 4,
          semanticsEnabled: () => true,
          schedule: fakeSchedule,
        );
        await tester.pump();
        expect(timer, isNull);
        expect(scheduled, isEmpty);
        expect(focus.hasPrimaryFocus, isTrue);
      },
    );
  });
}
