import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';

/// 목록 개수 한도 (spec §5.11.12, 4A-2 계약 A28): 기본 목록 + 사용자 목록 9개가 이미 있을 때 10번째는 서버가 거절한다.
void main() {
  testWidgets('§5.11.12 A28 목록 9개가 있을 때 「목록 추가」 화면에서 만든 새 목록을 서버가 한도로 거절하면 줄이 남지 않고 안내가 보인다', (tester) async {
    final bed = await openMenuApp(tester, size: const Size(900, 1800), seed: (bed) {
      for (var i = 1; i <= 9; i++) {
        bed.harness.remote.addList(listRow('l$i', '목록$i', sortOrder: i.toDouble()));
      }
    });
    bed.harness.remote.insertRowErrors.add(const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'));
    expect(hasLine('목록9'), isTrue);

    await tester.tap(find.bySemanticsLabel('추가'));
    await settle(tester);
    await tester.tap(find.text('새로 만들기'));
    await settle(tester);
    await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('목록')));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(TextField), '열번째');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 200));
    await settle(tester);

    expect(hasLine('열번째'), isFalse, reason: '거절된 행은 로컬에서 정리된다');
    expect(find.text('무료 목록의 개수 제한에 도달했습니다.'), findsWidgets);
    expect(find.text('LIMIT_EXCEEDED'), findsNothing);
    final rows = await tester.runAsync(() => bed.harness.store.allRows('lists'));
    expect(rows!.where((r) => r['name'] == '열번째'), isEmpty);
    expect(rows.where((r) => (r['name'] as String?)?.startsWith('목록') ?? false), hasLength(9));
    await closeApp(tester, bed);
  });
}
