import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';

/// 「목록 편집」의 ✓ 는 바꾼 것만 저장한다 (00 §8.3, Q210).
void main() {
  Future<AppTestBed> openEdit(WidgetTester tester) async {
    final bed = await openMenuApp(
      tester,
      size: const Size(900, 900),
      seed: (bed) => bed.harness.remote.addList({
        'id': 'list-work',
        'user_id': 'user-a',
        'name': 'Work',
        'color': null,
        'group_id': null,
        'smart_list_mode': 1,
        'is_inbox': false,
        'is_closed': false,
        'sort_order': 1.0,
        'created_at': '2026-11-10T08:00:01.000000+00:00',
        'updated_at': '2026-11-10T08:00:01.000000+00:00',
        'changed_at': '2026-11-10T08:00:01.000000+00:00',
        'version': 1,
      }),
    );
    await tester.longPress(menuLine('Work'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('편집'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    return bed;
  }

  Map<String, Object?> server(AppTestBed bed) =>
      bed.harness.remote.serverListById('list-work')!;

  Future<void> other(
    WidgetTester tester,
    AppTestBed bed,
    Map<String, Object?> fields,
  ) async {
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = server(bed);
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester);
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.check));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
  }

  testWidgets('§8.3 Q210 이름만 바꿔 저장하면 그 사이 바뀐 색·스마트 표시가 남는다', (tester) async {
    final bed = await openEdit(tester);
    await tester.enterText(find.byType(TextField), 'Office');
    await tester.pump();
    await other(tester, bed, {'color': '#FF0000', 'smart_list_mode': 2});
    await confirm(tester);
    expect(server(bed)['name'], 'Office');
    expect(server(bed)['color'], '#FF0000');
    expect(server(bed)['smart_list_mode'], 2);
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 아무것도 안 바꿨으면 ✓ 가 남의 이름을 덮지 않고, 안 친 이름 칸은 새 이름을 보인다', (
    tester,
  ) async {
    final bed = await openEdit(tester);
    await other(tester, bed, {'name': '남의 이름'});
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '남의 이름',
    );
    await confirm(tester);
    expect(server(bed)['name'], '남의 이름');
    expect(bed.harness.remote.updateCalls, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§8.3 Q210 이름을 고치는 중에 남이 이름을 바꿔도 치던 글은 그대로다', (tester) async {
    final bed = await openEdit(tester);
    await tester.enterText(find.byType(TextField), 'Office');
    await tester.pump();
    await other(tester, bed, {'name': '남의 이름'});
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Office',
    );
    await confirm(tester);
    expect(server(bed)['name'], 'Office');
    await closeApp(tester, bed);
  });
}
