import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/features/menu/menu_panel.dart';

import '../support/app_harness.dart';
import '../support/menu_steps.dart';

/// 안드로이드 가로(고정 메뉴가 왼쪽에 있는 2단)에서 상태 표시줄 글자가 남색 메뉴 위에서 읽히게 한다
/// (4A-1 평가자 권장 수정 6, 4A-2 계약 A66). 상태 표시줄 글자색은 하나뿐이라 상태 표시줄 높이만큼의 윗부분을 남색 띠로 통일하고 글자를 밝게 한다.
/// 세로(서랍)·웹(상단 여백 0)은 바뀌지 않는다. 안드로이드 기기에서의 대비 측정은 평가자(A66).
void main() {
  const bandKey = Key('status-bar-band');

  /// 메뉴 패널 윗변에서 프로필 그림 윗변까지 (머리 여백 16 + 가운데 맞춤 4). 상단 여백이 0 일 때의 값이다.
  const headerOffsetWithoutInset = 20.0;

  Future<void> openWith(WidgetTester tester, {required double width, required double topInset}) async {
    tester.view.physicalSize = Size(width, 600);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = FakeViewPadding(top: topInset);
    tester.view.viewPadding = FakeViewPadding(top: topInset);
    addTearDown(tester.view.reset);
  }

  testWidgets('B-flutter §4.4 4A-2 A66 폭 800·상태 표시줄 24: 맨 위에 24 높이 남색 띠가 있고 상태 표시줄 글자는 밝다, 메뉴·목록은 띠 아래에서 시작한다(윗 여백이 두 번 붙지 않음)', (tester) async {
    await openWith(tester, width: 800, topInset: 24);
    final bed = await openMenuApp(tester);

    final band = find.byKey(bandKey);
    expect(band, findsOneWidget);
    expect(tester.getTopLeft(band), Offset.zero);
    expect(tester.getSize(band), const Size(800, 24));
    expect(tester.widget<ColoredBox>(find.descendant(of: band, matching: find.byType(ColoredBox)).first).color, menuBackground);
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(find.ancestor(of: band, matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>)).first);
    expect(region.value.statusBarIconBrightness, Brightness.light, reason: '남색 위에서 읽히는 밝은 글자');
    expect(region.value.statusBarColor, Colors.transparent);
    expect(tester.getTopLeft(find.byType(MenuPanel)).dy, 24, reason: '메뉴는 띠 바로 아래에서 시작한다');
    expect(tester.getTopLeft(find.byType(CircleAvatar)).dy - 24, headerOffsetWithoutInset, reason: '메뉴 머리는 상단 여백이 없을 때와 같은 자리다 (SafeArea 가 24 를 한 번 더 더하지 않는다)');
    await closeApp(tester, bed);
  });

  testWidgets('B-flutter §4.4 4A-2 A66 폭 500(서랍)에서는 상태 표시줄이 있어도 띠가 없다 (세로는 바뀌지 않는다)', (tester) async {
    await openWith(tester, width: 500, topInset: 24);
    final bed = await openMenuApp(tester);

    expect(find.byKey(bandKey), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('B-flutter §4.4 4A-2 A66 폭 800 이어도 상단 여백이 0(웹·데스크톱)이면 띠가 없다 (웹은 바뀌지 않는다)', (tester) async {
    await openWith(tester, width: 800, topInset: 0);
    final bed = await openMenuApp(tester);

    expect(find.byKey(bandKey), findsNothing);
    expect(tester.getTopLeft(find.byType(MenuPanel)).dy, 0);
    expect(tester.getTopLeft(find.byType(CircleAvatar)).dy, headerOffsetWithoutInset);
    await closeApp(tester, bed);
  });
}
