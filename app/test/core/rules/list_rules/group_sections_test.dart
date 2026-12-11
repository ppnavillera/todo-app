import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/group_sections.dart';
import 'package:todo_app/core/rules/list_rules/smart_lists.dart';

import 'date_data.dart';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

final _texts = HeaderTexts(
  weekdayName: (w) => _weekdays[w - 1],
  today: (w) => '$w, 오늘',
  tomorrow: (w) => '$w, 내일',
  priorityName: (s) => const {5: '높음', 3: '중간', 1: '낮음', 0: '없음'}[s]!,
);

GroupItem _item(DateRowData r, {int collapsed = 0}) => GroupItem(
  id: r.name,
  startAt: r.start,
  dueAt: r.due,
  isAllDay: r.isAllDay,
  collapsedChildCount: collapsed,
);

List<String> _ids(GroupSection s) => [for (final i in s.items) i.id];

/// 다음 7일 목록에 들어오는 할 일만 (spec §5.11.2 「최근 7일」: 미완료, 시작 < 오늘 0시 + 7일).
List<DateRowData> _inWeek() {
  final smartDay = SmartDay(today);
  return [
    for (final r in dateRows)
      if (inWeek(
        SmartTask(id: r.name, start: r.start, due: r.due, ownerId: 'me'),
        smartDay,
        me: 'me',
      ))
        r,
  ];
}

void main() {
  group('§5.11.2 Q95 (5) H-d 다음 7일 묶음 (계약 5장 날짜 데이터 d1~d11, 실행일 12월 10일)', () {
    List<GroupSection> week() => groupSections(
      [for (final r in _inWeek()) _item(r, collapsed: r.name == 'd9' ? 1 : 0)],
      GroupBasis.date,
      today: today,
      view: GroupView.week,
    );

    test(
      'Q95 (5) H-d (가) 지난 하루 할 일(d1)·이미 끝난 기간 할 일(d8)은 「기한 초과」 하나로 모여 맨 앞에 온다',
      () {
        final sections = week();
        expect(sections.first.header, const SectionHeader.overdue());
        expect(_ids(sections.first), unorderedEquals(['d1', 'd8']));
        expect(
          sections.where((s) => s.header.kind == SectionKind.overdue).length,
          1,
        );
      },
    );

    test(
      'Q95 (5) H-d (나) 이미 시작했고 안 끝난 기간(d5·d6·d7)은 오늘 머리글, 창 안에서 시작해 창 밖에서 끝나는 기간(d11)은 시작 날짜 머리글',
      () {
        final sections = week();
        final todaySection = sections.firstWhere(
          (s) => s.header == SectionHeader.day(today),
        );
        expect(_ids(todaySection), unorderedEquals(['d2', 'd5', 'd6', 'd7']));
        final d15 = sections.firstWhere(
          (s) => s.header == SectionHeader.day(day(5)),
        );
        expect(_ids(d15), ['d11']);
      },
    );

    test('Q95 (5) H-d (다) 8일 뒤(d10)는 목록에 없고 창 밖 날짜(12월 19일 등)의 머리글은 0개다', () {
      expect(_inWeek().map((r) => r.name), isNot(contains('d10')));
      final days = [
        for (final s in week())
          if (s.header.kind == SectionKind.day) s.header.day!,
      ];
      final windowEnd = day(7);
      expect(days.where((d) => !d.isBefore(windowEnd)), isEmpty);
      expect(days.where((d) => d == day(9)), isEmpty, reason: '12월 19일 머리글 없음');
    });

    test(
      'Q83 9·10 계약 A39 머리글 순서·개수: 기한 초과 2, 오늘 4, 내일 2, 12월 15일 1, 12월 16일 2(d9 + 접힌 하위)',
      () {
        final sections = week();
        expect(
          [for (final s in sections) s.header.key],
          [
            'overdue',
            'day:2026-12-10',
            'day:2026-12-11',
            'day:2026-12-15',
            'day:2026-12-16',
          ],
        );
        expect([for (final s in sections) s.count], [2, 4, 2, 1, 2]);
      },
    );

    test('Q95 (5) 머리글 글자: 「기한 초과」·「목, 오늘」·「금, 내일」·「화, 12월 15일」 꼴', () {
      final texts = [
        for (final s in week())
          sectionHeaderText(s.header, _texts, today: today),
      ];
      expect(texts, ['기한 초과', '목, 오늘', '금, 내일', '화, 12월 15일', '수, 12월 16일']);
    });

    test(
      'Q95 (7) ② N2 다음 7일의 행 글자는 머리글의 날과 같다: d11 의 머리글도 행 글자도 12월 15일 (자기 날짜 12월 19일은 보이지 않는다)',
      () {
        final d11 = dateRows.firstWhere((r) => r.name == 'd11');
        expect(d11.weekHeader, '12-15');
        expect(d11.weekLabel, '12월 15일');
        expect(d11.ownLabel, '12월 19일');
      },
    );

    test('H-d 두 갈래 상수를 끄면 행 날짜로 묶는다 (지난 미완료는 자기 날짜, 걸친 할 일은 시작 날짜)', () {
      final sections = groupSections(
        [for (final r in _inWeek()) _item(r)],
        GroupBasis.date,
        today: today,
        view: GroupView.week,
        overdueTogether: false,
        spanningAtToday: false,
      );
      expect(
        sections.any((s) => s.header.kind == SectionKind.overdue),
        isFalse,
      );
      expect(
        sections.first.header,
        SectionHeader.day(day(-2)),
        reason: 'd8 의 행 날짜(마지막 날)',
      );
    });
  });

  group('§5.11.2 [확인] 내일 목록·일반 목록의 날짜 묶음', () {
    test('§5.11.2 내일 목록: d3~d7 이 모두 「내일」 머리글 하나에 모인다 (H-a)', () {
      final rows = dateRows.where((r) => r.tomorrowLabel != null);
      final sections = groupSections(
        [for (final r in rows) _item(r)],
        GroupBasis.date,
        today: today,
        view: GroupView.tomorrow,
      );
      expect(sections.length, 1);
      expect(sections.single.header, SectionHeader.day(day(1)));
      expect(sections.single.count, 5);
    });

    test('Q95 (7) N1 일반 목록·오늘의 그룹 「날짜」: 지난 날짜도 그 날짜 머리글(기한 초과로 모으지 않는다)', () {
      final rows = dateRows.where((r) => r.todayLabel != null);
      final sections = groupSections(
        [for (final r in rows) _item(r)],
        GroupBasis.date,
        today: today,
      );
      expect(
        [for (final s in sections) s.header.key],
        [
          'day:2026-12-08', // d8 (마지막 날 12월 8일)
          'day:2026-12-09', // d1
          'day:2026-12-10', // d2
          'day:2026-12-11', // d7 (마지막 날 12월 11일)
          'day:2026-12-12', // d5·d6
        ],
      );
      expect(_ids(sections.last), ['d5', 'd6']);
    });

    test('§5.9 A40c 기간 할 일은 마지막 날 묶음에 들어간다 (그룹 「날짜」, 2일 뒤)', () {
      final d5 = dateRows.firstWhere((r) => r.name == 'd5');
      final sections = groupSections(
        [_item(d5)],
        GroupBasis.date,
        today: today,
      );
      expect(sections.single.header, SectionHeader.day(day(2)));
    });

    test('Q95 (4) 날짜 없음은 맨 뒤, 내림차순에서도 맨 뒤', () {
      final items = [
        const GroupItem(id: 'n'),
        GroupItem(id: 'a', startAt: day(0), isAllDay: true),
        GroupItem(id: 'b', startAt: day(1), isAllDay: true),
      ];
      final asc = groupSections(items, GroupBasis.date, today: today);
      expect(
        [for (final s in asc) s.header.key],
        ['day:2026-12-10', 'day:2026-12-11', 'noDate'],
      );
      final desc = groupSections(
        items,
        GroupBasis.date,
        today: today,
        descending: true,
      );
      expect(
        [for (final s in desc) s.header.key],
        ['day:2026-12-11', 'day:2026-12-10', 'noDate'],
      );
      expect(
        sectionHeaderText(const SectionHeader.noDate(), _texts, today: today),
        '날짜 없음',
      );
    });
  });

  group('§5.11.9 Q95 (4) 우선순위·태그·목록·작성 날짜 묶음', () {
    test(
      '§4.5 Q95 (4) 우선순위 5·3·1·0 → 높음·중간·낮음·없음 (A39: d2 높음, d5 중간, d6 낮음, 나머지 없음), 빈 구간은 없다',
      () {
        final items = [
          const GroupItem(id: 'd1', priority: 0),
          const GroupItem(id: 'd2', priority: 5),
          const GroupItem(id: 'd5', priority: 3),
          const GroupItem(id: 'd6', priority: 1),
          const GroupItem(id: 'd7', priority: 0),
        ];
        final sections = groupSections(
          items,
          GroupBasis.priority,
          today: today,
        );
        expect(
          [
            for (final s in sections)
              sectionHeaderText(s.header, _texts, today: today),
          ],
          ['높음', '중간', '낮음', '없음'],
        );
        expect(_ids(sections.last), ['d1', 'd7']);
        final only3 = groupSections(
          [const GroupItem(id: 'x', priority: 3)],
          GroupBasis.priority,
          today: today,
        );
        expect(only3.length, 1);
      },
    );

    test(
      '§4.5 우선순위 값은 5 이상 / 3 이상 / 1 이상 / 0 으로 묶는다 (예: 4 → 중간, 2 → 낮음, 7 → 높음, 비어 0)',
      () {
        expect(
          [
            priorityStep(7),
            priorityStep(5),
            priorityStep(4),
            priorityStep(3),
            priorityStep(2),
            priorityStep(1),
            priorityStep(0),
          ],
          [5, 5, 3, 3, 1, 1, 0],
        );
      },
    );

    test('Q95 (4) 태그 묶음: 이름 순, 태그 없음은 맨 뒤, 태그가 둘인 할 일은 두 구간에 나온다', () {
      final items = [
        const GroupItem(id: 'a', tags: ['home']),
        const GroupItem(id: 'b'),
        const GroupItem(id: 'c', tags: ['Work', 'home']),
      ];
      final sections = groupSections(items, GroupBasis.tag, today: today);
      expect(
        [for (final s in sections) s.header.key],
        ['tag:home', 'tag:Work', 'noTag'],
      );
      expect(_ids(sections.first), ['a', 'c']);
      expect(
        sectionHeaderText(sections.last.header, _texts, today: today),
        '태그 없음',
      );
    });

    test('Q95 (4) 목록 묶음: 주어진 목록 순서, 그 밖은 이름 순', () {
      final items = [
        const GroupItem(id: '1', listId: 'l2', listName: 'Work'),
        const GroupItem(id: '2', listId: 'l1', listName: '받은편지함'),
        const GroupItem(id: '3', listId: 'l3', listName: 'Zoo'),
        const GroupItem(id: '4', listId: 'l2', listName: 'Work'),
      ];
      final sections = groupSections(
        items,
        GroupBasis.list,
        today: today,
        listOrder: const ['l1', 'l2'],
      );
      expect(
        [for (final s in sections) s.header.key],
        ['list:l1', 'list:l2', 'list:l3'],
      );
      expect(_ids(sections[1]), ['1', '4']);
      expect(
        sectionHeaderText(sections[1].header, _texts, today: today),
        'Work',
      );
    });

    test('Q95 (4) 작성 날짜 묶음: 「M월 d일」 머리글, 날짜 순, 값 없으면 날짜 없음 맨 뒤', () {
      final items = [
        GroupItem(id: 'b', createdAt: DateTime.utc(2026, 12, 9, 15)),
        GroupItem(id: 'a', createdAt: DateTime.utc(2026, 12, 8, 9)),
        GroupItem(id: 'c', createdAt: DateTime.utc(2026, 12, 9, 1)),
        const GroupItem(id: 'n'),
      ];
      final sections = groupSections(
        items,
        GroupBasis.createdDate,
        today: today,
      );
      expect(
        [
          for (final s in sections)
            sectionHeaderText(s.header, _texts, today: today),
        ],
        ['12월 8일', '12월 9일', '날짜 없음'],
      );
      expect(_ids(sections[1]), ['b', 'c']);
    });

    test('Q83 10 머리글 개수는 줄 수에 접힌 하위 할 일 수를 더한다', () {
      final sections = groupSections(
        [
          const GroupItem(id: 'p', collapsedChildCount: 3),
          const GroupItem(id: 'q'),
        ],
        GroupBasis.priority,
        today: today,
      );
      expect(sections.single.items.length, 2);
      expect(sections.single.count, 5);
    });

    test('Q41 구간 안의 줄 순서는 들어온 순서 그대로다', () {
      final sections = groupSections(
        [
          const GroupItem(id: 'z', priority: 5),
          const GroupItem(id: 'a', priority: 5),
        ],
        GroupBasis.priority,
        today: today,
      );
      expect(_ids(sections.single), ['z', 'a']);
    });
  });
}
