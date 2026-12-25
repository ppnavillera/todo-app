import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/completed_groups.dart';
import 'package:todo_app/core/rules/list_rules/group_sections.dart';
import 'package:todo_app/core/rules/list_rules/menu_model.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/zones.dart';

final _today = DateTime.utc(2026, 12, 24);

MenuTaskRow _task(String id, DateTime? at) =>
    MenuTaskRow(id: id, listId: 'inbox', status: 2, completedAtWall: at);

final _texts = HeaderTexts(
  weekdayName: (w) => const ['월', '화', '수', '목', '금', '토', '일'][w - 1],
  today: (w) => '$w, 오늘',
  tomorrow: (w) => '$w, 내일',
  priorityName: (p) => '$p',
);

List<String> _headers(CompletedSections s) => [
  for (final x in s.sections)
    sectionHeaderText(x.header, _texts, today: _today),
];

void main() {
  group('§5.11.3 완료 날짜 묶음 (`6-08`)', () {
    test('§5.11.3 6B A69 날짜별 머리글: 오늘은 「목, 오늘」, 지난 날은 날짜, 줄 순서는 들어온 대로', () {
      final result = groupCompleted([
        _task('a', DateTime.utc(2026, 12, 24, 18)),
        _task('b', DateTime.utc(2026, 12, 24)),
        _task('c', DateTime.utc(2026, 12, 23, 23, 59, 59)),
        _task('d', DateTime.utc(2026, 11, 30, 9)),
        _task('e', null),
      ]);
      expect(_headers(result), [
        '목, 오늘',
        '수, 12월 23일',
        '월, 11월 30일',
        groupHeaderNoDateText,
      ]);
      expect(result.sections.first.total, 2);
      expect(result.visibleIds, ['a', 'b', 'c', 'd', 'e']);
      expect(result.hasMore, isFalse);
    });

    test('§5.11.3 [확인] 없으면 빈 목록', () {
      final result = groupCompleted(const []);
      expect(result.sections, isEmpty);
      expect(result.hasMore, isFalse);
    });

    test(
      '§5.11.3 6B A72 60개면 처음 $completedLoadMoreCount 개, 한도를 늘리면 나머지. 머리글 개수는 그 날 전체',
      () {
        final rows = [
          for (var i = 0; i < 45; i++)
            _task('a$i', DateTime.utc(2026, 12, 24, 12)),
          for (var i = 0; i < 15; i++)
            _task('b$i', DateTime.utc(2026, 12, 23, 12)),
        ];
        final first = groupCompleted(rows);
        expect(first.visibleIds, hasLength(completedLoadMoreCount));
        expect(first.hasMore, isTrue);
        expect([for (final s in first.sections) s.rows.length], [45, 5]);
        expect([for (final s in first.sections) s.total], [45, 15]);
        final second = groupCompleted(rows, limit: completedLoadMoreCount * 2);
        expect(second.visibleIds, hasLength(60));
        expect(second.hasMore, isFalse);
      },
    );

    test('§5.11.3 6B A72 정확히 $completedLoadMoreCount 개면 더 불러오기가 없다', () {
      final rows = [
        for (var i = 0; i < completedLoadMoreCount; i++)
          _task('$i', DateTime.utc(2026, 12, 24)),
      ];
      expect(groupCompleted(rows).hasMore, isFalse);
    });
  });

  forEachZone('§5.11.3 6B A69 묶음의 날은 앱 시간대의 날', (zone, zoneName) {
    test('§5.11.3 같은 시점 둘이 서울에서는 다른 날, 뉴욕에서는 같은 날', () {
      final rows = [
        _task('late', wallOf(DateTime.utc(2026, 12, 23, 15, 30), zone)),
        _task('early', wallOf(DateTime.utc(2026, 12, 23, 14, 30), zone)),
      ];
      final days = [
        for (final s in groupCompleted(rows).sections) s.header.day!.day,
      ];
      expect(days, zoneName == seoul ? [24, 23] : [23]);
    });
  });
}
