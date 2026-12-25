import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/core/rules/list_rules/menu_model.dart';
import 'package:todo_app/features/common/move_sheet.dart';

const _lists = [
  MenuListRow(id: 'inbox', name: '', isInbox: true),
  MenuListRow(id: 'work', name: 'Work', groupId: 'project'),
  MenuListRow(id: 'job', name: '작업', sortOrder: 3),
  MenuListRow(id: 'personal', name: 'Personal', sortOrder: 1),
  MenuListRow(id: 'old', name: '보관', isClosed: true),
];
const _groups = [MenuGroupRow(id: 'project', name: 'Project', sortOrder: 2)];

class _Fake {
  String? picked;
  bool closed = false;
  int adds = 0;
  String? newListId = 'new';
}

Future<_Fake> _open(WidgetTester tester, {bool canAdd = true}) async {
  tester.view.physicalSize = const Size(393, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _Fake();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async {
              fake.picked = await showMoveSheet(
                context,
                lists: _lists,
                groups: _groups,
                currentListId: 'inbox',
                onAddList: canAdd
                    ? () async {
                        fake.adds++;
                        return fake.newListId;
                      }
                    : null,
              );
              fake.closed = true;
            },
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
  return fake;
}

Finder _named(String label) => find.bySemanticsLabel(label);

double _y(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

void main() {
  testWidgets('§5.11.11 A96 메뉴와 같은 순서이고 맨 아래에 「+ 목록 추가」 (`18`)', (
    tester,
  ) async {
    await _open(tester);
    final order = ['기본함', 'Personal', 'Project', 'Work', '작업', '목록 추가'];
    final ys = [for (final t in order) _y(tester, t)];
    expect(ys, [...ys]..sort());
    expect(find.text('보관'), findsNothing);
  });

  testWidgets('§5.11.11 A96 폴더를 접고 펼 수 있다', (tester) async {
    await _open(tester);
    await tester.tap(_named('Project 접기'));
    await tester.pumpAndSettle();
    expect(find.text('Work'), findsNothing);
    await tester.tap(_named('Project 펼치기'));
    await tester.pumpAndSettle();
    expect(find.text('Work'), findsOneWidget);
  });

  testWidgets('§5.11.11 검색하면 접어 둔 폴더의 목록도 보인다', (tester) async {
    await _open(tester);
    await tester.tap(_named('Project 접기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'wor');
    await tester.pumpAndSettle();
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Personal'), findsNothing);
  });

  testWidgets('§5.11.11 지금 목록은 고를 수 없고, 다른 목록을 누르면 그 ID 로 닫힌다', (tester) async {
    final fake = await _open(tester);
    await tester.tap(_named('목록 기본함'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(fake.closed, isFalse);
    await tester.tap(_named('목록 Work'));
    await tester.pumpAndSettle();
    expect(fake.picked, 'work');
  });

  testWidgets('§5.11.11 A96 「목록 추가」로 만들면 그 목록으로 바로 옮긴다 [추정]', (tester) async {
    final fake = await _open(tester);
    await tester.tap(_named('+ 목록 추가'));
    await tester.pumpAndSettle();
    expect(fake.adds, 1);
    expect(fake.picked, 'new');
  });

  testWidgets('§5.11.11 목록 만들기를 취소하면 창이 남는다', (tester) async {
    final fake = await _open(tester);
    fake.newListId = null;
    await tester.tap(_named('+ 목록 추가'));
    await tester.pumpAndSettle();
    expect(fake.closed, isFalse);
    expect(_named('+ 목록 추가'), findsOneWidget);
    await tester.tap(_named('이동 닫기'));
    await tester.pumpAndSettle();
    expect(fake.closed, isTrue);
    expect(fake.picked, isNull);
  });
}
