import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/login_steps.dart';

/// 로그인 세 화면의 배치 (spec §6 S1, 원본 캡처 `01-login`·`s1-01-email`·`s1-02-signup-password`, 4A-1 계약 A55).
/// 캡처는 1080×2205(배율 2.625 → 411×840)이다. 제목은 위쪽 왼쪽, 첫 화면의 단추는 화면 아래쪽.
void main() {
  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(411, 840) * 2.625;
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
  }

  group('§6 S1 로그인 화면 배치 (A55)', () {
    testWidgets('§6 첫 화면: 「이메일로 로그인」 단추가 화면 아래쪽(약 84% 높이)에 있고 가로로 넓다', (tester) async {
      await phone(tester);
      final bed = await openLogin(tester);

      final button = tester.getRect(find.widgetWithText(FilledButton, '이메일로 로그인'));
      expect(button.center.dy / 840, inInclusiveRange(0.80, 0.90));
      expect(button.left, inInclusiveRange(40, 52), reason: '원본 캡처의 왼쪽 여백 120px ÷ 2.625');
      expect(button.width, greaterThan(300));
      expect(find.byType(BackButton), findsNothing);
      await closeApp(tester, bed);
    });

    testWidgets('§6 이메일 화면: 왼쪽 위 「←」 아래에 위쪽 왼쪽 정렬 제목, 그 아래 칸과 넓은 「다음」이 위쪽부터 쌓인다', (tester) async {
      await phone(tester);
      final bed = await openLogin(tester);
      await toEmailScreen(tester);

      final title = tester.getRect(find.text('로그인 / 회원 가입'));
      final input = tester.getRect(find.byType(TextField));
      final next = tester.getRect(find.widgetWithText(FilledButton, '다음'));
      expect(title.left, lessThan(24), reason: '왼쪽 정렬 (가운데 정렬이면 100 이상)');
      expect(title.center.dy, inInclusiveRange(100, 130), reason: '원본: 제목이 약 y=116');
      expect(input.top, greaterThan(title.bottom));
      expect(input.top, lessThan(170));
      expect(next.top, greaterThan(input.bottom));
      expect(next.top, lessThan(260));
      expect(next.width, greaterThan(350));
      await closeApp(tester, bed);
    });

    testWidgets('§6 가입 화면: 제목·안내가 위쪽 왼쪽, 비밀번호 칸과 「회원가입」 단추가 이어서 쌓인다', (tester) async {
      await phone(tester);
      final bed = await openLogin(tester);
      await toEmailScreen(tester);
      await submitEmail(tester, 'a@b.com');

      final title = tester.getRect(find.text('회원가입').first);
      final guide = tester.getRect(find.textContaining('사용하여 가입하세요'));
      final input = tester.getRect(find.byType(TextField));
      expect(title.left, lessThan(24));
      expect(title.center.dy, inInclusiveRange(100, 130));
      expect(guide.left, lessThan(24));
      expect(guide.top, greaterThan(title.bottom - 4));
      expect(input.top, greaterThan(guide.bottom));
      await closeApp(tester, bed);
    });

    double hintOpacity(WidgetTester tester, String hint) => tester
        .widget<AnimatedOpacity>(find.ancestor(of: find.text(hint), matching: find.byType(AnimatedOpacity)).first)
        .opacity;

    testWidgets('§6 S1 이메일 칸은 자동 포커스 상태에서도 빈 칸에 안내 글 「이메일」이 보이고, 글을 넣으면 사라진다 (원본 `s1-01-email`, A55)', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openLogin(tester);
      await toEmailScreen(tester);

      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.focusNode.hasFocus, isTrue, reason: '화면이 열리면 칸에 포커스가 있다');
      expect(hintOpacity(tester, '이메일'), 1.0);
      final fieldNode = tester.getSemantics(find.descendant(of: find.byType(TextField), matching: find.byType(EditableText)));
      expect(fieldNode.label, contains('이메일'), reason: '웹 INPUT 자신의 이름 (getByRole textbox)');
      expect(semantics('로그인 이메일'), findsOneWidget, reason: '안드로이드 content-desc 용 감싼 노드는 그대로');

      await tester.enterText(find.byType(TextField), 'a@b.com');
      await tester.pump();
      expect(hintOpacity(tester, '이메일'), 0.0);
      handle.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('§6 S1 가입·비밀번호 화면도 포커스 상태에서 안내 글(「비밀번호 설정: 8~64자」·「비밀번호」)이 보인다 (A55)', (tester) async {
      final bed = await openLogin(tester);
      await toEmailScreen(tester);
      await submitEmail(tester, 'a@b.com');
      expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
      expect(hintOpacity(tester, '비밀번호 설정: 8~64자'), 1.0);
      await closeApp(tester, bed);

      final bed2 = await openLogin(tester);
      bed2.auth.emailExistsResult = true;
      await toEmailScreen(tester);
      await submitEmail(tester, 'a@b.com');
      expect(tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus, isTrue);
      expect(hintOpacity(tester, '비밀번호'), 1.0);
      await closeApp(tester, bed2);
    });
  });
}
