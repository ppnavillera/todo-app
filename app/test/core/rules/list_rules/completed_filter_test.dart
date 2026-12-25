import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/completed_filter.dart';
import 'package:todo_app/core/rules/list_rules/list_kind.dart';
import 'package:todo_app/core/rules/list_rules/menu_model.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/zones.dart';

/// `6-09` 를 찍은 날: 2026-12-24 (목).
final _today = DateTime.utc(2026, 12, 24, 17, 30);

DateTime _d(
  int month,
  int day, [
  int hour = 0,
  int minute = 0,
  int second = 0,
]) => DateTime.utc(2026, month, day, hour, minute, second);

DayRange _range(
  CompletedDateKind kind, {
  DateTime? today,
  DateTime? from,
  DateTime? to,
  WeekStartDay? weekStart,
}) => completedDateRange(
  kind,
  today: today ?? _today,
  customFrom: from,
  customTo: to,
  weekStart: weekStart ?? defaultWeekStartDay,
)!;

void _expectDays(DayRange r, DateTime first, DateTime last) {
  expect(r.firstDay, first);
  expect(r.lastDay, last);
}

const _lists = [
  MenuListRow(id: 'inbox', name: '기본함', isInbox: true),
  MenuListRow(id: 'a', name: 'A', groupId: 'g'),
  MenuListRow(id: 'b', name: 'B', groupId: 'g'),
  MenuListRow(id: 'c', name: 'C'),
  MenuListRow(id: 'old', name: '보관', groupId: 'g', isClosed: true),
];

MenuTaskRow _task(
  String id, {
  String list = 'inbox',
  int status = 2,
  DateTime? at,
  bool note = false,
  bool deleted = false,
}) => MenuTaskRow(
  id: id,
  listId: list,
  status: status,
  isNote: note,
  deletedAt: deleted ? _d(12, 1) : null,
  completedAtWall: at,
);

List<String> _ids(
  Iterable<MenuTaskRow> tasks, {
  CompletedFilter filter = const CompletedFilter(),
  ListScreen screen = ListScreen.completed,
  Set<String> hidden = const {},
  DateTime? today,
}) => [
  for (final t in closedListRows(
    screen,
    tasks: tasks,
    lists: _lists,
    today: today ?? _today,
    filter: filter,
    hiddenIds: hidden,
  ))
    t.id,
];

void main() {
  group('§5.11.3 기간 계산 (`6-09`)', () {
    test(
      '§5.11.3 「이번 주」 12/20~12/26, 「지난주」 12/13~12/19 (일요일 시작) [확인: 원본 화면]',
      () {
        _expectDays(_range(CompletedDateKind.thisWeek), _d(12, 20), _d(12, 26));
        _expectDays(_range(CompletedDateKind.lastWeek), _d(12, 13), _d(12, 19));
        expect(
          completedDateRange(CompletedDateKind.all, today: _today),
          isNull,
        );
      },
    );

    test('§5.11.3 6B A70 일~토 경계: 토요일 23:59:59 까지 지난주, 일요일 0시부터 이번 주', () {
      final last = _range(CompletedDateKind.lastWeek);
      expect(last.contains(_d(12, 12, 23, 59, 59)), isFalse);
      expect(last.contains(_d(12, 13)), isTrue);
      expect(last.contains(_d(12, 19, 23, 59, 59)), isTrue);
      expect(last.contains(_d(12, 20)), isFalse);
      expect(_range(CompletedDateKind.thisWeek).contains(_d(12, 20)), isTrue);
    });

    test('§5.11.3 오늘이 일요일·토요일이어도 그 주다. 해를 넘긴다', () {
      _expectDays(
        _range(CompletedDateKind.thisWeek, today: _d(12, 20)),
        _d(12, 20),
        _d(12, 26),
      );
      _expectDays(
        _range(CompletedDateKind.thisWeek, today: _d(12, 26, 23, 59)),
        _d(12, 20),
        _d(12, 26),
      );
      _expectDays(
        _range(CompletedDateKind.thisWeek, today: DateTime.utc(2027, 1, 1)),
        _d(12, 27),
        DateTime.utc(2027, 1, 2),
      );
    });

    test('§5.11.3 §5.6 주 시작 요일 설정(월·토)을 따른다', () {
      _expectDays(
        _range(CompletedDateKind.thisWeek, weekStart: WeekStartDay.monday),
        _d(12, 21),
        _d(12, 27),
      );
      _expectDays(
        _range(CompletedDateKind.thisWeek, weekStart: WeekStartDay.saturday),
        _d(12, 19),
        _d(12, 25),
      );
    });

    test('§5.11.3 「이번 달」 1일~말일. 12월과 윤년 2월', () {
      _expectDays(_range(CompletedDateKind.thisMonth), _d(12, 1), _d(12, 31));
      _expectDays(
        _range(CompletedDateKind.thisMonth, today: DateTime.utc(2028, 2, 10)),
        DateTime.utc(2028, 2),
        DateTime.utc(2028, 2, 29),
      );
    });

    test('§5.11.3 6B D12 「사용자 설정」은 끝 날짜의 그날 끝까지. 어제~어제, 거꾸로 주면 바꿔 읽는다', () {
      final yesterday = _range(
        CompletedDateKind.custom,
        from: _d(12, 23, 18),
        to: _d(12, 23),
      );
      expect(yesterday.contains(_d(12, 22, 23, 59, 59)), isFalse);
      expect(yesterday.contains(_d(12, 23)), isTrue);
      expect(yesterday.contains(_d(12, 23, 23, 59, 59)), isTrue);
      expect(yesterday.contains(_d(12, 24)), isFalse);
      _expectDays(
        _range(CompletedDateKind.custom, from: _d(12, 10), to: _d(12, 3)),
        _d(12, 3),
        _d(12, 10),
      );
      expect(
        () => completedDateRange(
          CompletedDateKind.custom,
          today: _today,
          customFrom: _today,
        ),
        throwsArgumentError,
      );
    });
  });

  forEachZone('§5.11.3 6B A70 기간은 앱 시간대의 날짜로 가른다', (zone, zoneName) {
    test('§5.11.3 지난주 마지막 순간과 이번 주 첫 순간 (시점 → 벽시계)', () {
      final end = instantOf(_d(12, 20), zone);
      final before = wallOf(end.subtract(const Duration(seconds: 1)), zone);
      final at = wallOf(end, zone);
      const filter = CompletedFilter(date: CompletedDateKind.lastWeek);
      expect(
        _ids([
          _task('before', at: before),
          _task('at', at: at),
        ], filter: filter),
        ['before'],
      );
    });

    test(
      '§5.11.3 서머타임이 시작·끝나는 주도 달력 7일이다 (America/New_York 2026-03-08·11-01)',
      () {
        for (final sunday in [_d(3, 8), _d(11, 1)]) {
          final week = _range(CompletedDateKind.thisWeek, today: sunday);
          expect(daysBetween(week.start, week.end), 7);
          final last = wallOf(
            instantOf(
              addDays(sunday, 7),
              zone,
            ).subtract(const Duration(seconds: 1)),
            zone,
          );
          final next = wallOf(instantOf(addDays(sunday, 7), zone), zone);
          expect(week.contains(wallOf(instantOf(sunday, zone), zone)), isTrue);
          expect(week.contains(last), isTrue);
          expect(week.contains(next), isFalse);
        }
      },
    );
  });

  group('§5.11.3 목록 거르기', () {
    final tasks = [
      _task('i', at: _d(12, 24, 9)),
      _task('a', list: 'a', at: _d(12, 24, 10)),
      _task('b', list: 'b', at: _d(12, 15)),
      _task('c', list: 'c', at: _d(11, 30)),
      _task('old', list: 'old', at: _d(12, 24, 11)),
      _task('gone', list: 'nowhere', at: _d(12, 24)),
    ];

    test('§5.11.3 6B A69 닫은 시각이 늦은 것부터. 휴지통·노트·보관 목록·미완료·삭제 대기는 없다', () {
      final extra = [
        ...tasks,
        _task('open', status: 0),
        _task('x', status: -1, at: _d(12, 24)),
        _task('trash', deleted: true, at: _d(12, 24)),
        _task('note', note: true, at: _d(12, 24)),
        _task('pending', at: _d(12, 24, 12)),
        _task('undated'),
      ];
      expect(_ids(extra, hidden: {'pending'}), ['a', 'i', 'b', 'c', 'undated']);
    });

    test('§5.11.3 6B A71 폴더를 고르면 그 폴더의 목록(보관 제외), 비우면 모든 목록', () {
      expect(_ids(tasks, filter: const CompletedFilter(groupIds: {'g'})), [
        'a',
        'b',
      ]);
      expect(
        _ids(
          tasks,
          filter: const CompletedFilter(listIds: {'c'}, groupIds: {'g'}),
        ),
        ['a', 'b', 'c'],
      );
      expect(_ids(tasks), ['a', 'i', 'b', 'c']);
    });

    test('§5.11.3 [확인] 찾을 수 없는 목록은 건너뛴다. 고른 것이 하나도 안 남으면 비어 있다', () {
      expect(
        _ids(tasks, filter: const CompletedFilter(listIds: {'c', 'deleted'})),
        ['c'],
      );
      expect(
        _ids(tasks, filter: const CompletedFilter(listIds: {'deleted'})),
        isEmpty,
      );
      expect(
        _ids(tasks, filter: const CompletedFilter(groupIds: {'empty'})),
        isEmpty,
      );
      expect(filterListIds(const CompletedFilter(), _lists), isNull);
    });

    test('§5.11.3 기간과 목록을 함께. 날짜 필터가 있으면 닫은 시각 없는 것은 빠진다', () {
      const filter = CompletedFilter(
        date: CompletedDateKind.thisWeek,
        groupIds: {'g'},
      );
      expect(_ids([...tasks, _task('undated', list: 'a')], filter: filter), [
        'a',
      ]);
    });

    test('§5.11.3 [확인] 「계획 취소」는 포기한 것만, 목록 필터만 쓰고 기간은 보지 않는다', () {
      final abandoned = [
        _task('old-cancel', list: 'a', status: -1, at: _d(1, 5)),
        _task('other', list: 'c', status: -1, at: _d(12, 24)),
        _task('done', list: 'a', at: _d(12, 24)),
      ];
      const filter = CompletedFilter(
        date: CompletedDateKind.thisWeek,
        listIds: {'a'},
      );
      expect(_ids(abandoned, screen: ListScreen.abandoned, filter: filter), [
        'old-cancel',
      ]);
      expect(_ids(abandoned, screen: ListScreen.abandoned), [
        'other',
        'old-cancel',
      ]);
      expect(
        () => _ids(abandoned, screen: ListScreen.trash),
        throwsArgumentError,
      );
    });
  });
}
