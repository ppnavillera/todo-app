import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_kind.dart';
import 'package:todo_app/core/rules/list_rules/menu_model.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/quick_add/initial_values.dart';

/// 호출 화면별 빠른 추가 초기값 (spec §5.7 초기값 [추정], F2 2, Q119 (1), D-64, 4B-2 A17).
void main() {
  final today = DateTime.utc(2026, 12, 18); // 호출하는 쪽이 정한 오늘 0시 (시계를 읽지 않는다)
  const inbox = 'inbox-1';

  QuickAddInitial initial(QuickAddView view, {String? list, String? tag}) =>
      quickAddInitialFor(
        view: view,
        inboxListId: inbox,
        today: today,
        currentListId: list,
        tagName: tag,
      );

  test('§5.7 Q119 (1) 정책 표의 키가 보기 종류와 일대일이다', () {
    expect(quickAddInitialByView.keys.toSet(), {
      for (final v in QuickAddView.values) v.key,
    });
  });

  group('§5.7 A17 표: 호출 화면 → 목록 · 날짜 · 태그', () {
    test('§5.7 일반 목록(업무)·기본함 = 그 목록, 날짜·태그 없음', () {
      expect(
        initial(QuickAddView.list, list: 'l-work'),
        const QuickAddInitial(listId: 'l-work'),
      );
      expect(
        initial(QuickAddView.list, list: inbox),
        const QuickAddInitial(listId: inbox),
      );
    });
    test('§5.7 오늘 = 기본함 · 시작 오늘 00:00 종일 · 마감 없음', () {
      final r = initial(QuickAddView.today);
      expect(r.listId, inbox);
      expect(r.startDay, DateTime.utc(2026, 12, 18));
      expect(r.isAllDay, isTrue);
      expect(r.tags, isEmpty);
    });
    test('§5.7 내일 = 내일 00:00 종일', () {
      expect(
        initial(QuickAddView.tomorrow).startDay,
        DateTime.utc(2026, 12, 19),
      );
    });
    test('§5.7 다음 7일 = 오늘', () {
      expect(initial(QuickAddView.week).startDay, DateTime.utc(2026, 12, 18));
    });
    test('§5.7 전체 = 기본함 · 날짜 없음', () {
      expect(initial(QuickAddView.all), const QuickAddInitial(listId: inbox));
    });
    test('§5.7 태그 보기(home) = 기본함 · 그 태그', () {
      expect(
        initial(QuickAddView.tag, tag: 'home'),
        const QuickAddInitial(listId: inbox, tags: ['home']),
      );
    });
    test('§5.7 폴더 보기 = 기본함 (폴더 안 어느 목록으로 할지 정할 근거가 없다)', () {
      expect(initial(QuickAddView.group), const QuickAddInitial(listId: inbox));
    });
    test('§5.7 오늘 값에 시각이 섞여 들어와도 날은 00:00 이다 (월말 다음 날도 맞다)', () {
      final r = quickAddInitialFor(
        view: QuickAddView.tomorrow,
        inboxListId: inbox,
        today: DateTime.utc(2026, 12, 31, 18, 30),
      );
      expect(r.startDay, DateTime.utc(2027, 1, 1));
    });
    test('§5.7 일반 목록인데 목록 ID 를 못 받으면 기본함', () {
      expect(initial(QuickAddView.list).listId, inbox);
    });
    test('§5.7 태그 보기인데 태그 이름이 비어 있으면 태그를 붙이지 않는다', () {
      expect(initial(QuickAddView.tag, tag: '  ').tags, isEmpty);
    });
  });

  test(
    '§5.7 00 §10 행 7 [quickAddFillsFromCaller] 를 끄면 어디서 열어도 기본함·날짜 없음·태그 없음',
    () {
      final r = quickAddInitialFor(
        view: QuickAddView.today,
        inboxListId: inbox,
        today: today,
        fillsFromCaller: false,
      );
      expect(r, const QuickAddInitial(listId: inbox));
    },
  );

  group('§5.7 A16 보여 주는 대상 → 빠른 추가 보기 종류', () {
    test('§5.7 A16 기본함·일반 목록·태그·폴더·오늘·내일·다음 7일·전체는 각자의 종류', () {
      expect(quickAddViewFor(MenuTarget.inbox), QuickAddView.list);
      expect(quickAddViewFor(MenuTarget.list('l1')), QuickAddView.list);
      expect(quickAddViewFor(MenuTarget.tag('home')), QuickAddView.tag);
      expect(quickAddViewFor(MenuTarget.group('g1')), QuickAddView.group);
      expect(
        quickAddViewFor(MenuTarget.smart(SpecialList.today)),
        QuickAddView.today,
      );
      expect(
        quickAddViewFor(MenuTarget.smart(SpecialList.tomorrow)),
        QuickAddView.tomorrow,
      );
      expect(
        quickAddViewFor(MenuTarget.smart(SpecialList.week)),
        QuickAddView.week,
      );
      expect(
        quickAddViewFor(MenuTarget.smart(SpecialList.all)),
        QuickAddView.all,
      );
    });
    test('§5.7 A16 「+」가 없는 보기(완료·휴지통)는 null', () {
      expect(quickAddViewFor(MenuTarget.smart(SpecialList.completed)), isNull);
      expect(quickAddViewFor(MenuTarget.smart(SpecialList.trash)), isNull);
    });
  });
}
