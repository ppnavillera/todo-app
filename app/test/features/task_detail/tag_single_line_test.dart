import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import 'add_enter_leave_test.dart' show App;

/// 태그 이름을 넣는 두 칸은 한 줄이다 (spec §5.11.11, Q260): 자판의 Enter 가 줄을 바꾸지 않고, 붙여 넣은 줄바꿈도 이름에
/// 들어가지 않는다.
void main() {
  final bar = find.descendant(
    of: find.byKey(const Key('tag-field-box')),
    matching: find.byType(TextField),
  );
  final dialog = find.descendant(
    of: find.byKey(const Key('tag-dialog-field-box')),
    matching: find.byType(TextField),
  );

  Future<List<String>> attached(App app) async {
    final row = (await app.tester.runAsync(
      () => app.store.getRow('tasks', 'c1'),
    ))!;
    return [for (final t in (row['tags'] as List? ?? const [])) '$t'];
  }

  testWidgets('§5.11.11 Q260 태그 입력 막대: 한 줄이고 붙여 넣은 줄바꿈은 이름에 들어가지 않는다', (
    tester,
  ) async {
    final app = App(tester, web: false);
    await app.start();
    await tester.tap(semantics('태그 입력'));
    await app.pause();
    expect(tester.widget<TextField>(bar).maxLines, 1);
    // 여러 줄 칸이면 자판의 Enter 가 줄바꿈이 된다.
    expect(tester.testTextInput.setClientArgs!['inputType']['name'],
        'TextInputType.text');
    await tester.enterText(bar, '집\r\n회사\n');
    expect(tester.widget<TextField>(bar).controller!.text, '집회사');
    await app.enter();
    await app.pause();
    expect(await attached(app), ['집회사']);
    await app.close();
  });

  testWidgets('§5.11.11 Q260 「태그 추가」 창의 이름 칸: 한 줄이고 줄바꿈이 들어가지 않는다', (
    tester,
  ) async {
    final app = App(tester, web: false);
    await app.start();
    await tester.tap(semantics('상세 더보기'));
    await app.pause();
    await tester.tap(find.text('태그').last);
    await app.pause();
    expect(tester.widget<TextField>(dialog).maxLines, 1);
    await tester.enterText(dialog, '집\r\n회사\n');
    expect(tester.widget<TextField>(dialog).controller!.text, '집회사');
    await tester.tap(find.text('확인'));
    await app.pause();
    expect(await attached(app), ['집회사']);
    await app.close();
  });
}
