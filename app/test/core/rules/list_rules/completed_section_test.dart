import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

final _today = DateTime(2026, 11, 10);

MenuTaskRow _task(String id, {String list = 'inbox', int status = 2, DateTime? at, bool note = false, bool deleted = false, List<String> tags = const []}) =>
    MenuTaskRow(
      id: id,
      listId: list,
      status: status,
      isNote: note,
      deletedAt: deleted ? DateTime.utc(2026, 11, 1) : null,
      tags: tags,
      completedAtWall: at ?? DateTime(2026, 11, 9, 10),
    );

MenuInputs _inputs(List<MenuTaskRow> tasks) => MenuInputs(
      lists: const [
        MenuListRow(id: 'inbox', name: '받은편지함', isInbox: true),
        MenuListRow(id: 'a', name: 'A', groupId: 'g'),
        MenuListRow(id: 'old', name: '보관', isClosed: true, groupId: 'g'),
      ],
      tasks: tasks,
      today: _today,
    );

void main() {
  group('§5.11.10 ITEM-217 완료 칸 (4A-2 A53·A54)', () {
    test('§5.11.10 A53 기본함과 일반 목록 두 곳에 완료 칸이 있다, 내일·다음 7일에는 없다 [추정]', () {
      expect(hasCompletedSection(MenuTarget.inbox), isTrue);
      expect(hasCompletedSection(MenuTarget.list('a')), isTrue);
      expect(hasCompletedSection(MenuTarget.smart(SpecialList.all)), isTrue);
      expect(hasCompletedSection(MenuTarget.smart(SpecialList.today)), isTrue);
      expect(hasCompletedSection(MenuTarget.smart(SpecialList.tomorrow)), isFalse);
      expect(hasCompletedSection(MenuTarget.smart(SpecialList.week)), isFalse);
    });

    test('§5.11.10 그 목록의 완료 할 일만, 닫은 시각이 늦은 것부터. 미완료·삭제·노트는 빠진다', () {
      final input = _inputs([
        _task('old', at: DateTime(2026, 11, 1)),
        _task('new', at: DateTime(2026, 11, 9)),
        _task('open', status: 0),
        _task('trash', deleted: true),
        _task('note', note: true),
        _task('other', list: 'a'),
      ]);
      expect([for (final t in completedTasksOf(MenuTarget.inbox, input)) t.id], ['new', 'old']);
      expect([for (final t in completedTasksOf(MenuTarget.list('a'), input)) t.id], ['other']);
    });

    test('§5.11.10 전체: 보관한 목록의 완료는 빠진다. 폴더·태그도 같다', () {
      final input = _inputs([_task('x'), _task('y', list: 'a'), _task('z', list: 'old'), _task('t', list: 'a', tags: ['일'])]);
      expect([for (final t in completedTasksOf(MenuTarget.smart(SpecialList.all), input)) t.id].toSet(), {'x', 'y', 't'});
      expect([for (final t in completedTasksOf(MenuTarget.group('g'), input)) t.id].toSet(), {'y', 't'});
      expect([for (final t in completedTasksOf(MenuTarget.tag('일'), input)) t.id], ['t']);
    });

    test('§5.11.10 00 §10 행 31 A54 오늘 목록: 오늘 닫은 것만 (어제 완료는 없다), 포기한 것도 들어간다', () {
      expect(todayCompletedSectionIncludesAbandoned, isTrue);
      final input = _inputs([
        _task('yesterday', at: DateTime(2026, 11, 9, 23, 59)),
        _task('today', at: DateTime(2026, 11, 10, 0, 0)),
        _task('gave-up', status: -1, at: DateTime(2026, 11, 10, 8)),
        _task('gave-up-old', status: -1, at: DateTime(2026, 11, 9, 8)),
      ]);
      expect([for (final t in completedTasksOf(MenuTarget.smart(SpecialList.today), input)) t.id], ['gave-up', 'today']);
      expect([for (final t in completedTasksOf(MenuTarget.inbox, input)) t.id], isNot(contains('gave-up')), reason: '일반 목록은 포기한 것을 넣지 않는다');
    });
  });

  group('§5.11.6 완료 직후 화면 갱신 지연', () {
    test('§5.11.6 [확인] 완료 뒤 150ms 있다가 줄이 바뀐다', () {
      expect(completeRefreshDelay, const Duration(milliseconds: 150));
    });
  });
}
