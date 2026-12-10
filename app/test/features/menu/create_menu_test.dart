import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/menu/menu_panel.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';

/// 「추가」 → 「새로 만들기」 → 목록·태그, 이름 한 칸 창 (spec §5.11.12, 4A-1 계약 A26, ITEM-123, Q-a (가)).
void main() {
  Future<void> openCreate(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('추가'));
    await settle(tester);
    await tester.tap(find.text('새로 만들기'));
    await settle(tester);
  }

  Future<void> nameAndSave(WidgetTester tester, String name) async {
    await tester.enterText(find.byType(TextField), name);
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1)); // 창이 닫히는 움직임
  }

  /// 「목록」은 4A-2 부터 이름 한 칸 창이 아니라 「목록 추가」 화면(폭 600 미만 전체 화면, 이상 큰 창)이다: 이름을 넣고 ✓ 로 저장한다.
  Future<void> listNameAndSave(WidgetTester tester, String name) async {
    await tester.enterText(find.byType(TextField), name);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.check));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1)); // 화면이 닫히는 움직임
  }

  group('§5.11.12 새로 만들기 [확인]', () {
    testWidgets('§5.11.12 「추가」 → 「새로 만들기」에는 목록과 태그가 있고, 목록을 고르면 이름 한 칸 창이 열려 이름을 넣으면 메뉴에 생긴다', (tester) async {
      final semantics = tester.ensureSemantics();
      final bed = await openMenuApp(tester);
      expect(hasLine('새 목록'), isFalse);

      await tester.tap(find.bySemanticsLabel('추가'));
      await settle(tester);
      expect(find.text('새로 만들기'), findsOneWidget);
      expect(find.text('목록'), findsNothing, reason: '「새로 만들기」를 누르기 전에는 한 줄만 있다');
      await tester.tap(find.text('새로 만들기'));
      await settle(tester);
      expect(find.text('목록'), findsOneWidget);
      expect(find.text('태그'), findsWidgets, reason: '메뉴의 태그 줄과 이 창의 태그 줄');
      await tester.tap(find.text('목록'));
      await settle(tester);

      expect(find.byType(TextField), findsOneWidget, reason: '이름 칸 하나 (4A-2: 「목록 추가」 화면)');
      expect(find.text('목록 추가'), findsOneWidget);
      await listNameAndSave(tester, '새 목록');

      expect(hasLine('새 목록'), isTrue);
      expect(find.byType(TextField), findsNothing);
      final lists = await tester.runAsync(() => bed.harness.store.allRows('lists'));
      expect(lists!.where((l) => l['name'] == '새 목록'), hasLength(1));
      expect(bed.harness.remote.insertedRows.where((e) => e.table == 'lists').single.row['name'], '새 목록');
      semantics.dispose();
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 태그를 고르면 이름 한 칸 창이 열리고 만든 태그는 태그 줄을 펼치면 보인다', (tester) async {
      final bed = await openMenuApp(tester);
      await openCreate(tester);
      await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('태그')));
      await settle(tester);
      await nameAndSave(tester, 'home');

      await tester.tap(menuLine('태그'));
      await settle(tester);
      expect(hasLine('home'), isTrue);
      expect(bed.harness.remote.insertedRows.where((e) => e.table == 'tags').single.row['name'], 'home');
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 태그 목록이 숨기기면 새로 만들기에 목록만 있고 태그 줄도 없다, 키가 없으면 둘 다 있다', (tester) async {
      final hidden = await openMenuApp(tester, seed: (bed) {
        bed.harness.remote.tables['user_settings']!.add(settingsRow({'tags': 'hide'}));
      });
      expect(hasLine('태그'), isFalse);
      await openCreate(tester);
      expect(find.descendant(of: find.byType(SimpleDialog), matching: find.text('목록')), findsOneWidget);
      expect(find.descendant(of: find.byType(SimpleDialog), matching: find.text('태그')), findsNothing);
      await closeApp(tester, hidden);

      final shown = await openMenuApp(tester);
      expect(hasLine('태그'), isTrue);
      await openCreate(tester);
      expect(find.descendant(of: find.byType(SimpleDialog), matching: find.text('태그')), findsOneWidget);
      await closeApp(tester, shown);
    });

    testWidgets('§5.11.12 이름이 비어 있으면 저장하지 않고 창을 둔다, 취소하면 아무것도 만들지 않는다', (tester) async {
      final bed = await openMenuApp(tester);
      await openCreate(tester);
      await tester.tap(find.text('목록'));
      await settle(tester);

      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.check));
      await settle(tester);
      expect(find.byType(TextField), findsOneWidget, reason: '공백뿐이면 ✓ 가 눌리지 않아 화면이 그대로다');
      await tester.tap(find.byIcon(Icons.close));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(TextField), findsNothing);
      expect(bed.harness.remote.insertedRows, isEmpty);
      await closeApp(tester, bed);
    });

    // 4A-2 K6: 목록 한도는 Q6 문구, 태그처럼 결정된 문구가 없는 것은 「저장하지 못했습니다」 (코드 글자는 어디에도 없다).
    for (final (kind, table, label, shown) in [
      ('목록', 'lists', '한도 목록', '무료 목록의 개수 제한에 도달했습니다.'),
      ('태그', 'tags', '한도 태그', '저장하지 못했습니다'),
    ]) {
      testWidgets('§5.11.12 서버가 새로 만들기($kind)를 한도로 거절하면 메뉴에 유령 줄이 남지 않고 「$shown」가 보인다 (4A-1 계약 A26, 4A-2 K6, Q-a)', (tester) async {
        final bed = await openMenuApp(tester);
        bed.harness.remote.insertRowErrors.add(const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'));
        await openCreate(tester);
        await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text(kind)));
        await settle(tester);
        if (kind == '목록') {
          await listNameAndSave(tester, label);
        } else {
          await nameAndSave(tester, label);
        }
        await tester.pump(const Duration(milliseconds: 200));
        await settle(tester);

        if (kind == '태그') {
          await tester.tap(menuLine('태그'));
          await settle(tester);
        }
        expect(hasLine(label), isFalse, reason: '거절된 행은 로컬에서 정리된다');
        expect(find.text(shown), findsWidgets, reason: '「$shown」 줄');
        expect(find.text('LIMIT_EXCEEDED'), findsNothing, reason: '코드 그대로의 「동기화 오류」 줄은 없다');
        final rows = await tester.runAsync(() => bed.harness.store.allRows(table));
        expect(rows!.where((r) => r['name'] == label), isEmpty);
        final entries = await tester.runAsync(bed.harness.store.queueEntries);
        expect(entries, isEmpty, reason: '실패한 항목이 남아 「동기화 오류」를 계속 띄우지 않는다');
        await closeApp(tester, bed);
      });
    }

    testWidgets('§5.11.12 좁은 화면(서랍): 서버가 새로 만들기(목록)를 한도로 거절하면 서랍 안에서 「무료 목록의 개수 제한에 도달했습니다.」가 보이고 유령 줄이 남지 않는다 (A26, 4A-2 K6)', (tester) async {
      final bed = await openMenuApp(tester, size: const Size(500, 900));
      bed.harness.remote.insertRowErrors.add(const RemoteException(status: 422, message: 'LIMIT_EXCEEDED'));
      await tester.tap(find.byIcon(Icons.menu));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await openCreate(tester);
      await tester.tap(find.descendant(of: find.byType(SimpleDialog), matching: find.text('목록')));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500)); // 전체 화면이 올라오는 움직임
      // 전체 화면 「목록 추가」가 닫히는 동안(약 0.3초) 거절이 와도 서랍 안 토스트(1.8초)가 닫힌 뒤에도 남아 보인다.
      await tester.enterText(find.byType(TextField), '넘침');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.check));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);

      expect(hasLine('넘침'), isFalse);
      expect(find.descendant(of: find.byType(MenuPanel), matching: find.text('무료 목록의 개수 제한에 도달했습니다.')), findsOneWidget);
      expect(find.text('LIMIT_EXCEEDED'), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await closeApp(tester, bed);
    });

    testWidgets('§5.11.12 로컬 먼저: 서버가 응답하지 않아도 만든 목록이 바로 메뉴에 보이고 대기열에 넣기가 남는다', (tester) async {
      final bed = await openMenuApp(tester);
      bed.harness.remote.insertRowErrors.add(const RemoteException.network());
      await openCreate(tester);
      await tester.tap(find.text('목록'));
      await settle(tester);
      await listNameAndSave(tester, '남는 목록');

      expect(hasLine('남는 목록'), isTrue, reason: '서버 응답을 기다리지 않고 바로 보인다');
      final entries = await tester.runAsync(bed.harness.store.queueEntries);
      expect(entries!.single.kind, queueInsertRow);
      await closeApp(tester, bed);
    });
  });
}
