import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/features/task_list/completed_card.dart';
import 'package:todo_app/features/task_list/task_row.dart';

/// 완료 칸 위젯 (spec §5.11.10 [확인] 한도 + 1 판정·「더 불러오기」, ITEM-217, 4A-2 계약 단계 4·A53). 데이터 고르기 규칙은
/// `core/rules/list_rules/completed_section_test.dart`, 앱 전체 흐름은 `complete_test.dart` 에 있다.
void main() {
  List<MenuTaskRow> tasks(int n) => [for (var i = 0; i < n; i++) MenuTaskRow(id: 'd$i', listId: 'l', title: 't$i', status: 2)];

  Future<void> show(WidgetTester tester, List<MenuTaskRow> list, {void Function(String)? onReopen}) async {
    tester.view.physicalSize = const Size(600, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: CompletedCard(tasks: list, onReopen: onReopen ?? (_) {})),
        ),
      ),
    );
  }



  testWidgets('§5.11.10 한도(50)개 이하면 모두 보이고 「더 불러오기」가 없다', (t) async {
    await show(t, tasks(completedLoadMoreCount));
    expect(find.text('완료됨'), findsOneWidget);
    expect(find.text('$completedLoadMoreCount'), findsOneWidget, reason: '머리글 개수');
    expect(find.text('더 불러오기'), findsNothing);
  });

  testWidgets('§5.11.10 한도 + 1 판정: 51개면 50개만 보이고 「더 불러오기」, 누를 때마다 한도만큼 더 보인다', (t) async {
    await show(t, tasks(completedLoadMoreCount * 2 + 20));
    expect(find.byWidgetPredicate((w) => w is TaskCheckBox && w.completedRow), findsNWidgets(completedLoadMoreCount));
    await t.tap(find.text('더 불러오기'));
    await t.pump();
    expect(find.byWidgetPredicate((w) => w is TaskCheckBox && w.completedRow), findsNWidgets(completedLoadMoreCount * 2));
    await t.tap(find.text('더 불러오기'));
    await t.pump();
    expect(find.byWidgetPredicate((w) => w is TaskCheckBox && w.completedRow), findsNWidgets(completedLoadMoreCount * 2 + 20));
    expect(find.text('더 불러오기'), findsNothing, reason: '다 읽었다');
  });

  testWidgets('§5.11.10 머리글 ∨ 를 누르면 줄이 접히고 다시 누르면 펼쳐진다 (접근성 이름 「완료 칸」·「완료됨 접기」)', (t) async {
    await show(t, tasks(3));
    expect(find.bySemanticsLabel('완료 칸'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('완료됨 접기'));
    await t.pump();
    expect(find.byWidgetPredicate((w) => w is TaskCheckBox), findsNothing);
    await t.tap(find.bySemanticsLabel('완료됨 펼치기'));
    await t.pump();
    expect(find.byWidgetPredicate((w) => w is TaskCheckBox && w.completedRow), findsNWidgets(3));
  });

  testWidgets('§5.11.10 완료 줄의 체크 상자는 「{제목} 완료 해제」이고 누르면 그 할 일의 ID 로 알린다', (t) async {
    final reopened = <String>[];
    await show(t, tasks(2), onReopen: reopened.add);
    expect(find.bySemanticsLabel('t1 완료 해제'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is TaskCheckBox && w.title == 't1'));
    expect(reopened, ['d1']);
  });
}
