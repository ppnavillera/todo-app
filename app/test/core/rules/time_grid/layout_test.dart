import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';
import 'package:todo_app/core/rules/time_grid/time_grid.dart';

PlacedChip chip(String id, double top, double bottom) => PlacedChip(id: id, top: top, bottom: bottom);

Map<String, PlacedChip> layout(List<PlacedChip> chips, {int width = 300}) {
  final placed = layoutChips(chips, totalWidth: width);
  return {for (final p in placed) p.id: p};
}

void main() {
  group('§5.13.5 칩 정렬 [확인]', () {
    ChipSource c(String id, String start, {String? end, bool allDay = false, String title = ''}) => ChipSource(
        id: id, start: parseWall(start), end: end == null ? null : parseWall(end), isAllDay: allDay, title: title);

    test('§5.13.5 (3) 시작 시각이 이른 순', () {
      final s = sortChips([c('b', '2026-10-21T10:00'), c('a', '2026-10-21T09:00')]);
      expect([for (final e in s) e.id], ['a', 'b']);
    });

    test('§5.13.5 (4) 시작이 같으면 길이가 긴 순', () {
      final s = sortChips([
        c('short', '2026-10-21T09:00', end: '2026-10-21T09:30'),
        c('long', '2026-10-21T09:00', end: '2026-10-21T11:00'),
      ]);
      expect([for (final e in s) e.id], ['long', 'short']);
    });

    test('§5.13.5 (6) 모두 같으면 제목 사전순', () {
      final s = sortChips([c('z', '2026-10-21T09:00', title: 'b'), c('y', '2026-10-21T09:00', title: 'a')]);
      expect([for (final e in s) e.id], ['y', 'z']);
    });

    test('§5.13.5 (2) 종일 항목을 앞으로 [추정]', () {
      final s = sortChips([c('t', '2026-10-21T08:00'), c('d', '2026-10-21T12:00', allDay: true)]);
      expect([for (final e in s) e.id], ['d', 't']);
    });

    test('§5.13.5 (1)(5) 뜻을 모르는 비교는 같다고 본다 — 입력 순서가 유지된다', () {
      final s = sortChips([c('first', '2026-10-21T09:00', title: 'x'), c('second', '2026-10-21T09:00', title: 'x')]);
      expect([for (final e in s) e.id], ['first', 'second']);
    });
  });

  group('§5.13.5 겹치는 일정 나누기 [확인]', () {
    test('§5.13.5 겹치는 칩이 없으면 열 전체 너비 (좌우 1dp 씩 안쪽으로 줄임)', () {
      final p = layout([chip('a', 0, 100)])['a']!;
      expect([p.left, p.width, p.columns], [1, 298, 1]);
    });

    test('§5.13.5 같은 시간대 둘은 같은 폭으로 나란히 놓인다 (300 ÷ 2 = 150)', () {
      final m = layout([chip('a', 0, 100), chip('b', 0, 100)]);
      expect([m['a']!.width, m['b']!.width], [148, 148]);
      expect([m['a']!.left, m['b']!.left], [1, 151]);
      expect([m['a']!.startColumn, m['b']!.startColumn, m['a']!.columns], [0, 1, 2]);
    });

    test('§5.13.5 맞닿은 칩(한 칩의 끝 = 다른 칩의 시작)은 겹치지 않는다 (Q42)', () {
      final m = layout([chip('a', 0, 100), chip('b', 100, 200)]);
      expect(m['a']!.columns, 1);
      expect(m['b']!.columns, 1);
      expect(m['b']!.width, 298);
    });

    test('§5.13.5 A–B, B–C 로 이어진 겹침은 한 묶음이 된다 (C 는 A 와 겹치지 않아 첫 열에 들어가 2열)', () {
      final m = layout([chip('a', 0, 100), chip('b', 80, 180), chip('c', 160, 260)]);
      expect(m['a']!.columns, 2);
      expect([m['a']!.startColumn, m['b']!.startColumn, m['c']!.startColumn], [0, 1, 0]);
      expect(m['c']!.columns, 2);
    });

    test('§5.13.5 세 칩이 서로 겹치면 한 묶음 3열, 열 너비는 정수 나눗셈 (100 ÷ 3 = 33)', () {
      final m = layout([chip('a', 0, 100), chip('b', 10, 110), chip('c', 20, 120)], width: 100);
      expect([m['a']!.columns, m['b']!.columns, m['c']!.columns], [3, 3, 3]);
      expect([m['a']!.startColumn, m['b']!.startColumn, m['c']!.startColumn], [0, 1, 2]);
      expect([m['a']!.width, m['b']!.width, m['c']!.width], [31, 31, 31]); // 33 − 좌우 1dp 씩
    });

    test('§5.13.5 칩 오른쪽에 겹치지 않는 열이 이어지면 그 열들까지 넓힌다 (열 3개 묶음)', () {
      // a(0~300), b(0~100), c(0~100) → 3열 (a 0, b 1, c 2). d(150~300) 는 a 와 겹쳐 같은 묶음, b·c 열이 비어 열 1 에 들어가고
      // 오른쪽 열 2 가 d 와 겹치지 않으므로 열 2 까지 넓어진다.
      final m = layout([chip('a', 0, 300), chip('b', 0, 100), chip('c', 0, 100), chip('d', 150, 300)], width: 300);
      expect(m['d']!.startColumn, 1);
      expect(m['d']!.endColumn, 2);
      expect(m['d']!.width, 198); // 열 2개 폭 200 − 좌우 1dp 씩
    });

    test('§5.13.5 Q44 한 번만 적용(기본)이면 배치에서 아래 끝이 더 줄지 않는다', () {
      expect(layout([chip('a', 0, 100)])['a']!.bottom, 100);
    });
  });

  group('§5.13.5 겹침 판정 면적 (Q42)', () {
    test('§5.13.5 Q42 한 칩이 다른 칩 안에 완전히 들어가면 겹친다', () {
      final m = layout([chip('outer', 0, 300), chip('inner', 100, 150)]);
      expect(m['outer']!.columns, 2);
    });
  });
}
