import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/core/rules/list_rules/completed_filter.dart';
import 'package:todo_app/core/rules/list_rules/list_kind.dart';
import 'package:todo_app/core/rules/list_rules/menu_model.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/selection/selection.dart';
import 'package:todo_app/features/closed_lists/closed_list_screen.dart';

const _lists = [
  MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true),
  MenuListRow(id: 'family', name: '가족', groupId: 'g', sortOrder: 2),
  MenuListRow(id: 'work', name: '회사', sortOrder: 3),
  MenuListRow(id: 'closed', name: '보관', isClosed: true),
];
const _groups = [MenuGroupRow(id: 'g', name: '집', sortOrder: 1)];

/// 2026-12-24 (목) 12:00.
final _now = DateTime.utc(2026, 12, 24, 12);

MenuTaskRow _t(
  String id, {
  DateTime? at,
  String list = 'inbox',
  int status = 2,
}) => MenuTaskRow(
  id: id,
  title: id,
  listId: list,
  status: status,
  completedAtWall: at ?? _now,
);

class _Fake {
  _Fake(List<MenuTaskRow> tasks) : tasks = ValueNotifier(tasks);

  final ValueNotifier<List<MenuTaskRow>> tasks;
  ClosedListController controller = ClosedListController();
  final calls = <String>[];
  DateTime? pickedAt = DateTime.utc(2026, 12, 23, 18);
  (DateTime, DateTime)? pickedRange;

  /// 「완료 시각 수정」 창이 떠 있는 것처럼 붙잡아 둔다.
  Completer<void>? pickGate;

  /// 이동 창의 결과. 옮겼으면 true, 닫았으면 false.
  Future<bool> Function() moveResult = () async => true;

  /// 삭제 대기 중인 ID.
  Set<String> hidden = const {};

  /// 아직 읽는 중 (화면에 줄 대신 null 을 넘긴다).
  bool loading = false;

  /// 0 = 화면, 1 = 다른 화면.
  final page = ValueNotifier(0);

  String _ids(Set<String> ids) => (ids.toList()..sort()).join(',');

  Future<bool> move(Set<String> ids) {
    calls.add('move ${_ids(ids)}');
    return moveResult();
  }

  List<MenuListRow> lists = _lists;

  /// 완료 시각의 UTC 값. null 이면 넘기지 않는다.
  Map<String, DateTime>? utc;

  Widget screen(ListScreen screen) => MaterialApp(
    theme: buildAppTheme(),
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('ko')],
    locale: const Locale('ko'),
    home: ListenableBuilder(
      listenable: Listenable.merge([tasks, page]),
      builder: (context, _) => page.value == 1
          ? const Scaffold(body: Text('다른 화면'))
          : ClosedListScreen(
              screen: screen,
              tasks: loading ? null : tasks.value,
              lists: lists,
              groups: _groups,
              hiddenIds: hidden,
              completedAtUtc: utc,
              tagNames: const ['home', 'important'],
              now: _now,
              controller: controller,
              onReopen: (ids) {
                calls.add('reopen ${_ids(ids)}');
                tasks.value = [
                  ...tasks.value.where((t) => !ids.contains(t.id)),
                ];
              },
              onOpen: (id) => calls.add('open $id'),
              onMove: move,
              onDelete: (ids) => calls.add('delete ${_ids(ids)}'),
              onSetCompletedAt: (ids, at) =>
                  calls.add('at ${_ids(ids)} ${at.toIso8601String()}'),
              onSetPriority: (ids, p) => calls.add('priority ${_ids(ids)} $p'),
              onAddTags: (ids, tags) =>
                  calls.add('tags ${_ids(ids)} ${tags.join('+')}'),
              pickCompletedAt: (_, _) async {
                await pickGate?.future;
                return pickedAt;
              },
              pickRange: (_, _, _, _) async => pickedRange,
            ),
    ),
  );
}

Future<_Fake> _pump(
  WidgetTester tester,
  List<MenuTaskRow> tasks, {
  ListScreen screen = ListScreen.completed,
  Set<String> hidden = const {},
  List<MenuListRow>? lists,
}) async {
  tester.view.physicalSize = const Size(393, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = _Fake(tasks)
    ..hidden = hidden
    ..lists = lists ?? _lists;
  await tester.pumpWidget(fake.screen(screen));
  await tester.pumpAndSettle();
  return fake;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _label(WidgetTester tester, String label) =>
    _tap(tester, find.bySemanticsLabel(label));

Future<void> _text(WidgetTester tester, String text) =>
    _tap(tester, find.text(text));

Future<void> _more(WidgetTester tester, String item) async {
  await _label(tester, '선택 더보기');
  await _text(tester, item);
}

/// 둘을 골라 둔다.
Future<void> _selectTwo(WidgetTester tester) async {
  await tester.longPress(find.text('a'));
  await tester.pumpAndSettle();
  await _text(tester, 'b');
}

void main() {
  testWidgets('§5.11.3 6B A69 날짜 머리글 「목, 오늘」·개수, 보관 목록·휴지통은 없다', (
    tester,
  ) async {
    await _pump(tester, [
      _t('a'),
      _t('b', at: DateTime.utc(2026, 12, 23, 9)),
      _t('x', list: 'closed'),
      MenuTaskRow(
        id: 'trashed',
        title: 'trashed',
        listId: 'inbox',
        status: 2,
        deletedAt: _now,
        completedAtWall: _now,
      ),
    ]);
    expect(find.text('완료'), findsOneWidget);
    expect(find.bySemanticsLabel('목, 오늘 1개'), findsOneWidget);
    expect(find.bySemanticsLabel('수, 12월 23일 1개'), findsOneWidget);
    expect(find.text('x'), findsNothing);
    expect(find.text('trashed'), findsNothing);
    expect(
      tester.widget<Text>(find.text('a')).style!.decoration,
      isNull,
      reason: '`6-08` 취소선 없음',
    );
  });

  testWidgets('§5.11.3 [확인] 없으면 빈 목록, 「선택」은 흐림', (tester) async {
    await _pump(tester, const []);
    await _label(tester, '목록 옵션');
    await _text(tester, '선택');
    expect(find.textContaining('선택됨'), findsNothing);
  });

  testWidgets('§5.11.3 머리를 누르면 접고, 체크 상자는 취소 완료, 줄은 상세', (tester) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    await _label(tester, '목, 오늘 2개');
    expect(find.text('a'), findsNothing);
    await _label(tester, '목, 오늘 2개');
    await _text(tester, 'a');
    await _label(tester, 'b 완료 해제');
    expect(fake.calls, ['open a', 'reopen b']);
  });

  testWidgets('§5.11.3 6B A70 `6-09` 「지난주」 ✓ 는 지난주만, ✕ 는 그대로', (tester) async {
    await _pump(tester, [
      _t('a'),
      _t('b', at: DateTime.utc(2026, 12, 19, 23, 59)),
    ]);
    await _label(tester, '목록 옵션');
    await _text(tester, '필터');
    expect(find.text('선택 기준/조건'), findsOneWidget);
    expect(find.text('전체'), findsOneWidget);
    expect(find.text('이번 주 (12월 20일 - 12월 26일)'), findsOneWidget);
    expect(find.text('이번 달'), findsOneWidget);
    expect(find.text('사용자 설정'), findsOneWidget);
    await _text(tester, '지난주 (12월 13일 - 12월 19일)');
    await _label(tester, '필터 닫기');
    expect(find.text('a'), findsOneWidget);
    await _label(tester, '목록 옵션');
    await _text(tester, '필터');
    await _text(tester, '지난주 (12월 13일 - 12월 19일)');
    await _label(tester, '필터 적용');
    expect(find.text('a'), findsNothing);
    expect(find.text('b'), findsOneWidget);
  });

  testWidgets('§5.11.3 6B A74 「사용자 설정」 어제~어제', (tester) async {
    final fake = await _pump(tester, [
      _t('a'),
      _t('b', at: DateTime.utc(2026, 12, 23, 18)),
    ]);
    final yesterday = DateTime.utc(2026, 12, 23);
    fake.pickedRange = (yesterday, yesterday);
    await _label(tester, '목록 옵션');
    await _text(tester, '필터');
    await _text(tester, '사용자 설정');
    expect(find.text('사용자 설정 (12월 23일 - 12월 23일)'), findsOneWidget);
    await _label(tester, '필터 적용');
    expect(find.text('a'), findsNothing);
    expect(find.text('b'), findsOneWidget);
  });

  testWidgets('§5.11.3 6B A71 「목록」 탭에서 폴더를 고르면 그 폴더 것만, 비우면 모두', (
    tester,
  ) async {
    final fake = await _pump(tester, [
      _t('a', list: 'family'),
      _t('b', list: 'work'),
    ]);
    await _label(tester, '목록 옵션');
    await _text(tester, '필터');
    await _label(tester, '목록 필터');
    expect(find.text('기본함'), findsOneWidget);
    expect(find.text('보관'), findsNothing);
    await _text(tester, '집');
    await _label(tester, '필터 적용');
    expect(find.text('a'), findsOneWidget);
    expect(find.text('b'), findsNothing);
    expect(fake.controller.filter.groupIds, {'g'});

    // 폴더 안의 하나를 빼면 폴더 선택이 풀린다. 남은 것이 없으니 모든 목록.
    await _label(tester, '목록 옵션');
    await _text(tester, '필터');
    await _label(tester, '목록 필터');
    await _text(tester, '가족');
    await _label(tester, '필터 적용');
    expect(fake.controller.filter.groupIds, isEmpty);
    expect(fake.controller.filter.listIds, isEmpty);
    expect(find.text('b'), findsOneWidget);
  });

  testWidgets('§5.11.3 6B A72 60개: 처음 50개, 내리면 10개 더, 갔다 와도 필터 유지', (
    tester,
  ) async {
    final fake = await _pump(tester, [
      for (var i = 0; i < 60; i++)
        _t('t$i', at: _now.subtract(Duration(minutes: i))),
    ]);
    expect(find.bySemanticsLabel('목, 오늘 60개'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('t59'), 400);
    expect(find.text('t59'), findsOneWidget);

    fake.controller.filter = const CompletedFilter(listIds: {'work'});
    fake.page.value = 1;
    await tester.pumpAndSettle();
    fake.page.value = 0;
    await tester.pumpAndSettle();
    expect(fake.controller.filter.listIds, {'work'});
    expect(find.text('t0'), findsNothing);
  });

  testWidgets('§5.11.3 6B A134 고른 채 다른 화면에 갔다 와도 선택 유지, 빠진 것은 뺀다', (
    tester,
  ) async {
    final fake = await _pump(tester, [_t('a'), _t('b'), _t('c')]);
    await _selectTwo(tester);
    expect(find.text('2 선택됨'), findsOneWidget);
    fake.page.value = 1;
    await tester.pumpAndSettle();
    fake.page.value = 0;
    await tester.pumpAndSettle();
    expect(find.text('2 선택됨'), findsOneWidget);
    fake.tasks.value = [_t('a'), _t('c')];
    await tester.pumpAndSettle();
    expect(find.text('1 선택됨'), findsOneWidget);
  });

  testWidgets('§5.11.3 `6-10` 선택 아래 줄은 이동·삭제·더보기(날짜 없음), 모두·묶음 선택', (
    tester,
  ) async {
    final fake = await _pump(tester, [
      _t('a'),
      _t('b', at: DateTime.utc(2026, 12, 23)),
    ]);
    await tester.tap(find.text('a'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('1 선택됨'), findsOneWidget);
    expect(find.bySemanticsLabel('선택 날짜'), findsNothing);
    expect(find.bySemanticsLabel('선택 이동'), findsOneWidget);
    await _text(tester, '모두 선택');
    expect(find.text('2 선택됨'), findsOneWidget);
    await _label(tester, '수, 12월 23일 모두 선택');
    expect(find.text('1 선택됨'), findsOneWidget);
    await _label(tester, '선택 이동');
    expect(fake.calls, ['move a']);
    expect(find.textContaining('선택됨'), findsNothing);
  });

  testWidgets('§5.11.3 `6-10` 이동 창을 닫기만 하면 선택과 고른 것이 남는다', (tester) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    fake.moveResult = () async => false;
    await _selectTwo(tester);
    await _label(tester, '선택 이동');
    expect(fake.calls, ['move a,b']);
    expect(find.text('2 선택됨'), findsOneWidget);
    expect(fake.controller.selection.ids, {'a', 'b'});

    // 다시 열어 옮기면 그때 끝난다.
    fake.moveResult = () async => true;
    await _label(tester, '선택 이동');
    expect(fake.calls, ['move a,b', 'move a,b']);
    expect(find.textContaining('선택됨'), findsNothing);
  });

  testWidgets('§5.11.3 `6-10` 이동 창이 떠 있는 동안에는 선택이 남고 두 번 열지 않는다', (
    tester,
  ) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    final closed = Completer<bool>();
    fake.moveResult = () => closed.future;
    await _selectTwo(tester);
    await _label(tester, '선택 이동');
    await _label(tester, '선택 이동');
    expect(fake.calls, ['move a,b']);
    expect(find.text('2 선택됨'), findsOneWidget);
    closed.complete(true);
    await tester.pumpAndSettle();
    expect(find.textContaining('선택됨'), findsNothing);
  });

  testWidgets('§5.11.3 6B A65 0개면 아래 줄 단추가 눌리지 않는다, 뒤로가기로 끝', (tester) async {
    final fake = await _pump(tester, [_t('a')]);
    await _label(tester, '목록 옵션');
    await _text(tester, '선택');
    expect(find.text('0 선택됨'), findsOneWidget);
    await _label(tester, '선택 삭제');
    await _more(tester, '취소 완료');
    expect(fake.calls, isEmpty);
    await tester.tapAt(const Offset(5, 300));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('완료'), findsOneWidget);
  });

  testWidgets('§5.11.3 [확인] 선택 더보기: 취소 완료·완료 시각 수정·중요도 설정', (tester) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    await _selectTwo(tester);
    await _more(tester, '완료 시각 수정');
    await _selectTwo(tester);
    await _more(tester, '중요도 설정');
    await _label(tester, '우선순위 높음');
    await _selectTwo(tester);
    await _more(tester, '취소 완료');
    expect(fake.calls, [
      'at a,b 2026-12-23T18:00:00.000Z',
      'priority a,b 5',
      'reopen a,b',
    ]);
  });

  testWidgets('§5.11.3 6B A76 `6-20` 「태그 추가」는 더하기: 기존 + 새 이름, 취소면 선택 유지', (
    tester,
  ) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    await _selectTwo(tester);
    await _more(tester, '태그');
    expect(find.text('태그 추가'), findsOneWidget);
    expect(find.text('태그를 입력하세요'), findsOneWidget);
    await _text(tester, '취소');
    expect(find.text('2 선택됨'), findsOneWidget);
    expect(fake.calls, isEmpty);
    await _more(tester, '태그');
    await _label(tester, '태그 선택 home');
    await tester.enterText(find.byType(TextField), ' 새것 ');
    await _text(tester, '확인');
    expect(fake.calls, ['tags a,b home+새것']);
  });

  testWidgets('§5.11.7 6A A35 49개는 창 없이, 50개는 확인 창', (tester) async {
    final fake = await _pump(tester, [for (var i = 0; i < 50; i++) _t('t$i')]);
    await _label(tester, '목록 옵션');
    await _text(tester, '선택');
    await _text(tester, '모두 선택');
    await _label(tester, '선택 삭제');
    expect(find.text('50개의 작업을 삭제하시겠습니까?'), findsOneWidget);
    await _text(tester, '취소');
    expect(fake.calls, isEmpty);
    await _label(tester, 't0 선택');
    await _label(tester, '선택 삭제');
    expect(find.byType(AlertDialog), findsNothing);
    expect(fake.calls.single.startsWith('delete '), isTrue);
  });

  testWidgets('§5.11.3 6B A73 계획 취소: 필터만(목록 탭만), 되돌려 비면 빈 화면', (tester) async {
    final fake = await _pump(tester, [
      _t('a', status: -1),
      _t('done'),
    ], screen: ListScreen.abandoned);
    expect(find.text('계획 취소'), findsOneWidget);
    expect(find.text('done'), findsNothing);
    await _label(tester, '목록 옵션');
    expect(find.text('선택'), findsNothing);
    await _text(tester, '필터');
    expect(find.text('전체'), findsNothing);
    expect(find.bySemanticsLabel('기간 필터'), findsNothing);
    expect(find.text('회사'), findsOneWidget);
    await _label(tester, '필터 닫기');
    await tester.longPress(find.text('a'));
    await tester.pumpAndSettle();
    expect(find.textContaining('선택됨'), findsNothing);
    await _label(tester, 'a 계획 취소 해제');
    // 길게 누르기는 선택이 아니라 보통 누르기다.
    expect(fake.calls, ['open a', 'reopen a']);
    expect(find.text('a'), findsNothing);
    expect(find.text('계획 취소'), findsOneWidget);
  });

  testWidgets('§5.11.3 6B A134 빠졌던 것이 다시 완료되어 돌아와도 저절로 골라지지 않는다', (
    tester,
  ) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    await _selectTwo(tester);
    fake.tasks.value = [_t('b')];
    await tester.pumpAndSettle();
    expect(find.text('1 선택됨'), findsOneWidget);
    fake.tasks.value = [_t('a'), _t('b')];
    await tester.pumpAndSettle();
    expect(find.text('1 선택됨'), findsOneWidget);
    await _label(tester, '선택 삭제');
    expect(fake.calls, ['delete b']);
  });

  testWidgets('§5.11.3 6B A134 다른 화면에 있는 동안 취소 완료했다 다시 완료한 것은 선택에서 뺀다', (
    tester,
  ) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    await _selectTwo(tester);
    fake.page.value = 1;
    await tester.pumpAndSettle();
    fake.tasks.value = [_t('a', status: 0), _t('b')];
    await tester.pumpAndSettle();
    fake.tasks.value = [
      _t('a', at: _now.add(const Duration(minutes: 1))),
      _t('b'),
    ];
    await tester.pumpAndSettle();
    fake.page.value = 0;
    await tester.pumpAndSettle();
    expect(find.text('1 선택됨'), findsOneWidget);
    expect(fake.controller.selection.ids, {'b'});
  });

  testWidgets('§5.11.3 6B A134 화면에 있는 동안 완료 시각만 바뀐 것은 선택에 남는다', (tester) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    await _selectTwo(tester);
    fake.tasks.value = [
      _t('a', at: _now.subtract(const Duration(days: 1))),
      _t('b'),
    ];
    await tester.pumpAndSettle();
    expect(find.text('2 선택됨'), findsOneWidget);
    // 바뀐 값을 새로 기억하므로 다른 화면에 갔다 와도 남는다.
    fake.page.value = 1;
    await tester.pumpAndSettle();
    fake.page.value = 0;
    await tester.pumpAndSettle();
    expect(find.text('2 선택됨'), findsOneWidget);
    await _label(tester, '선택 삭제');
    expect(fake.calls, ['delete a,b']);
  });

  testWidgets('§5.11.3 6B A134 다른 화면에 있는 동안 앱 시간대가 바뀌어도 선택이 남고, 다시 완료한 것은 뺀다', (
    tester,
  ) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    final utc = DateTime.utc(2026, 12, 24, 3);
    fake.utc = {'a': utc, 'b': utc};
    fake.tasks.value = [_t('a'), _t('b')];
    await tester.pumpAndSettle();
    await _selectTwo(tester);
    Future<void> away(List<MenuTaskRow> tasks) async {
      fake.page.value = 1;
      await tester.pumpAndSettle();
      fake.tasks.value = tasks;
      fake.page.value = 0;
      await tester.pumpAndSettle();
    }

    final shifted = _now.subtract(const Duration(hours: 9));
    await away([_t('a', at: shifted), _t('b', at: shifted)]);
    expect(find.text('2 선택됨'), findsOneWidget);

    fake.utc = {'a': utc.add(const Duration(minutes: 1)), 'b': utc};
    await away([_t('a', at: shifted), _t('b', at: shifted)]);
    expect(find.text('1 선택됨'), findsOneWidget);
    expect(fake.controller.selection.ids, {'b'});
  });

  testWidgets('§5.11.3 6B A134 다시 열어 읽는 중에는 선택을 버리지 않는다', (tester) async {
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    await _selectTwo(tester);
    fake.page.value = 1;
    await tester.pumpAndSettle();
    fake.loading = true;
    fake.page.value = 0;
    await tester.pumpAndSettle();
    expect(find.text('a'), findsNothing);
    expect(fake.controller.selection.ids, {'a', 'b'});
    fake.loading = false;
    fake.tasks.value = [_t('a'), _t('b')];
    await tester.pumpAndSettle();
    expect(find.text('2 선택됨'), findsOneWidget);
    expect(fake.controller.selection.ids, {'a', 'b'});
  });

  testWidgets('§5.11.3 6B A134 같은 자리의 화면이 다른 컨트롤러를 받으면 다시 완료한 것을 뺀다', (
    tester,
  ) async {
    final kept = ClosedListController()
      ..selection = const Selection.off().enter('a').toggle('b');
    kept.reconcile([_t('a'), _t('b')]);
    final fake = await _pump(tester, [_t('a'), _t('b')]);
    fake.tasks.value = [
      _t('a', at: _now.add(const Duration(minutes: 1))),
      _t('b'),
    ];
    await tester.pumpAndSettle();
    fake.controller = kept;
    await tester.pumpWidget(fake.screen(ListScreen.completed));
    await tester.pumpAndSettle();
    expect(kept.selection.ids, {'b'});
  });

  group('§5.11.7 창이 떠 있는 동안 빠진 것은 보내지 않는다 (6A D9·D10, 6B D17)', () {
    testWidgets('§5.11.7 50개 삭제 확인 창', (tester) async {
      final fake = await _pump(tester, [
        for (var i = 0; i < 50; i++) _t('t$i'),
      ]);
      await _label(tester, '목록 옵션');
      await _text(tester, '선택');
      await _text(tester, '모두 선택');
      await _label(tester, '선택 삭제');
      fake.tasks.value = [
        _t('t0', status: 0),
        for (var i = 1; i < 50; i++) _t('t$i'),
      ];
      await tester.pumpAndSettle();
      await _text(tester, '확인');
      final ids = fake.calls.single.substring('delete '.length).split(',');
      expect(ids, hasLength(49));
      expect(ids, isNot(contains('t0')));
    });

    testWidgets('§5.11.3 중요도 창', (tester) async {
      final fake = await _pump(tester, [_t('a'), _t('b')]);
      await _selectTwo(tester);
      await _more(tester, '중요도 설정');
      fake.tasks.value = [_t('b')];
      await tester.pumpAndSettle();
      await _label(tester, '우선순위 높음');
      expect(fake.calls, ['priority b 5']);
    });

    testWidgets('§5.11.3 완료 시각 창', (tester) async {
      final fake = await _pump(tester, [_t('a'), _t('b')]);
      final gate = fake.pickGate = Completer<void>();
      await _selectTwo(tester);
      await _more(tester, '완료 시각 수정');
      fake.tasks.value = [_t('b')];
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();
      expect(fake.calls, ['at b 2026-12-23T18:00:00.000Z']);
    });

    testWidgets('§5.11.3 6B A76 태그 창', (tester) async {
      final fake = await _pump(tester, [_t('a'), _t('b')]);
      await _selectTwo(tester);
      await _more(tester, '태그');
      fake.tasks.value = [_t('b')];
      await tester.pumpAndSettle();
      await _label(tester, '태그 선택 home');
      await _text(tester, '확인');
      expect(fake.calls, ['tags b home']);
    });

    testWidgets('§5.11.3 더보기 메뉴가 열려 있는 동안', (tester) async {
      final fake = await _pump(tester, [_t('a'), _t('b')]);
      await _selectTwo(tester);
      await _label(tester, '선택 더보기');
      fake.tasks.value = [_t('b')];
      await tester.pumpAndSettle();
      await _text(tester, '취소 완료');
      expect(fake.calls, ['reopen b']);
    });

    testWidgets('§5.11.3 고른 것이 모두 빠지면 부르지 않는다', (tester) async {
      final fake = await _pump(tester, [_t('a'), _t('b'), _t('c')]);
      await _selectTwo(tester);
      await _label(tester, '선택 더보기');
      fake.tasks.value = [_t('c')];
      await tester.pumpAndSettle();
      await _text(tester, '취소 완료');
      expect(fake.calls, isEmpty);
      expect(find.text('0 선택됨'), findsOneWidget);
    });
  });

  group('§5.11.3 6B A71 필터에 남은 없는 목록·폴더는 창에서 풀 수 있다', () {
    for (final (name, filter) in [
      ('지워진 목록', const CompletedFilter(listIds: {'gone'})),
      ('보관한 목록', const CompletedFilter(listIds: {'closed'})),
      ('지워진 폴더', const CompletedFilter(groupIds: {'gone'})),
    ]) {
      testWidgets('§5.11.3 $name: ✓ 를 누르면 풀린다', (tester) async {
        final fake = await _pump(tester, [_t('a')]);
        fake.controller.filter = filter;
        await tester.pumpAndSettle();
        expect(find.text('a'), findsNothing, reason: '남는 것이 없으면 빈 결과 (확정)');
        await _label(tester, '목록 옵션');
        await _text(tester, '필터');
        await _label(tester, '필터 적용');
        expect(fake.controller.filter.listIds, isEmpty);
        expect(fake.controller.filter.groupIds, isEmpty);
        expect(find.text('a'), findsOneWidget);
      });
    }

    testWidgets('§5.11.3 ✕ 는 그대로 두고, 있는 목록·폴더는 남는다', (tester) async {
      final fake = await _pump(tester, [_t('a', list: 'work')]);
      const filter = CompletedFilter(
        listIds: {'work', 'gone'},
        groupIds: {'g'},
      );
      fake.controller.filter = filter;
      await tester.pumpAndSettle();
      await _label(tester, '목록 옵션');
      await _text(tester, '필터');
      await _label(tester, '필터 닫기');
      expect(fake.controller.filter, same(filter));
      await _label(tester, '목록 옵션');
      await _text(tester, '필터');
      await _label(tester, '필터 적용');
      expect(fake.controller.filter.listIds, {'work'});
      expect(fake.controller.filter.groupIds, {'g'});
    });
  });

  group('§5.11.3 안 보이는 것은 고르지 않는다', () {
    testWidgets('§5.11.7 6B A53 삭제 대기 중인 것은 보이지도 골라지지도 않는다', (tester) async {
      final fake = await _pump(tester, [_t('a'), _t('b')], hidden: {'b'});
      expect(find.text('b'), findsNothing);
      await _label(tester, '목록 옵션');
      await _text(tester, '선택');
      await _text(tester, '모두 선택');
      expect(fake.controller.selection.ids, {'a'});
    });

    testWidgets('§5.11.6 A30 접은 묶음은 「모두 선택」에 들어가지 않는다', (tester) async {
      final fake = await _pump(tester, [
        _t('a'),
        _t('b', at: DateTime.utc(2026, 12, 23)),
      ]);
      await _label(tester, '수, 12월 23일 1개');
      await _label(tester, '목록 옵션');
      await _text(tester, '선택');
      await _text(tester, '모두 선택');
      await _label(tester, '선택 삭제');
      expect(fake.calls, ['delete a']);
    });

    testWidgets('§5.11.6 A30 고른 뒤 접은 것은 선택에 남고, 「모두 선택 취소」는 모두 뺀다', (
      tester,
    ) async {
      final fake = await _pump(tester, [
        _t('a'),
        _t('b', at: DateTime.utc(2026, 12, 23)),
      ]);
      await tester.longPress(find.text('b'));
      await tester.pumpAndSettle();
      await _label(tester, '수, 12월 23일 1개');
      await _text(tester, '모두 선택');
      expect(fake.controller.selection.ids, {'a', 'b'});
      await _text(tester, '모두 선택 취소');
      expect(fake.controller.selection.ids, isEmpty);
    });

    testWidgets('§5.11.3 6B A72 필터를 바꾸면 처음 50개부터 다시 읽는다', (tester) async {
      final fake = await _pump(tester, [
        for (var i = 0; i < 80; i++)
          _t('t$i', at: _now.subtract(Duration(minutes: i))),
      ]);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(find.text('t55'), 400, scrollable: list);
      await tester.pumpAndSettle();
      await tester.drag(list, const Offset(0, 8000));
      await tester.pumpAndSettle();
      await _label(tester, '목록 옵션');
      await _text(tester, '필터');
      await _label(tester, '필터 적용');
      await _label(tester, '목록 옵션');
      await _text(tester, '선택');
      await _text(tester, '모두 선택');
      expect(fake.controller.selection.count, completedLoadMoreCount);
    });

    testWidgets('§5.11.3 6B A71 폴더에서 목록 하나를 빼면 나머지는 골라진 채다', (tester) async {
      final fake = await _pump(
        tester,
        [_t('a', list: 'family'), _t('b', list: 'trip')],
        lists: [
          ..._lists,
          const MenuListRow(id: 'trip', name: '여행', groupId: 'g', sortOrder: 3),
        ],
      );
      fake.controller.filter = const CompletedFilter(groupIds: {'g'});
      await tester.pumpAndSettle();
      await _label(tester, '목록 옵션');
      await _text(tester, '필터');
      await _label(tester, '목록 필터');
      await _text(tester, '가족');
      await _label(tester, '필터 적용');
      expect(fake.controller.filter.groupIds, isEmpty);
      expect(fake.controller.filter.listIds, {'trip'});
      expect(find.text('a'), findsNothing);
      expect(find.text('b'), findsOneWidget);
    });
  });

  testWidgets('§5.11.3 6A A30 다 읽지 않은 날의 머리 원은 읽은 것만 고르고 다 고른 모양이 아니다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final fake = await _pump(tester, [
      for (var i = 0; i < 80; i++)
        _t('t$i', at: _now.subtract(Duration(minutes: i))),
    ]);
    await _label(tester, '목록 옵션');
    await _text(tester, '선택');
    final circle = find.bySemanticsLabel('목, 오늘 모두 선택');
    bool filled() =>
        tester.getSemantics(circle).flagsCollection.isSelected.toBoolOrNull() ??
        false;
    await tester.tap(circle);
    await tester.pumpAndSettle();
    expect(fake.controller.selection.count, completedLoadMoreCount);
    expect(filled(), isFalse);
    // 다시 누르면 고른 것을 뺀다.
    await tester.tap(circle);
    await tester.pumpAndSettle();
    expect(fake.controller.selection.count, 0);
    handle.dispose();
  });
}
