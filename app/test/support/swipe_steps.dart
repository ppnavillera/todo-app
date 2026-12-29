import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';

/// 목록 줄을 손가락으로 민다. 오른쪽이 양수. 튕김 없이 놓는다.
Future<void> swipeRow(WidgetTester tester, String title, double dx) async {
  await tester.drag(semantics('$title 열기'), Offset(dx, 0));
  await tester.pump();
}

/// 왼쪽으로 짧게 밀어 「바로 삭제」를 누른다 (§5.11.7).
Future<void> swipeDelete(WidgetTester tester, String title) async {
  await swipeRow(tester, title, -190);
  await tester.tap(semantics('$title 바로 삭제'));
  await settle(tester, rounds: 12);
}
