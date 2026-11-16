import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/agenda/agenda.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

AgendaItem itemOf(Map<String, dynamic> m, {String id = 'x'}) => AgendaItem(
      id: id,
      start: m['start'] == null ? null : parseWall(m['start'] as String),
      due: m['due'] == null ? null : parseWall(m['due'] as String),
      isAllDay: m['allDay'] as bool,
      status: m['status'] as int,
    );

void main() {
  initZones();

  runCases('s5_12_agenda.json', '§5.12 아젠다 모드 거름 (shared-testdata)', (c, zone) {
    final day = parseWall(c.input['day'] as String);
    final kept = agendaFor([itemOf((c.input['item'] as Map).cast<String, dynamic>())], day);
    expect(kept.length, c.expect['keep'] == true ? 1 : 0);
  });

  group('§5.12 아젠다 순서 [추정]·빈 항목 (Q42)', () {
    final day = parseWall('2026-10-21');
    AgendaItem a(String id, {bool allDay = false, bool note = false}) =>
        AgendaItem(id: id, start: parseWall('2026-10-21T09:00'), isAllDay: allDay, isNote: note);

    test('§5.12 남은 항목은 종일 할 일 → 종일 노트 → 시간 지정 항목 순서', () {
      final result = agendaFor([a('timed1'), a('note', allDay: true, note: true), a('task', allDay: true), a('timed2')], day);
      expect([for (final i in result) i.id], ['task', 'note', 'timed1', 'timed2']);
    });

    test('§5.12 Q42 묶음 안은 입력 순서를 유지한다', () {
      final result = agendaFor([a('c', allDay: true), a('a', allDay: true), a('b', allDay: true)], day);
      expect([for (final i in result) i.id], ['c', 'a', 'b']);
    });

    test('§5.12 Q42 빈 항목(null)은 뺀다', () {
      expect(agendaFor([null, a('x'), null], day).length, 1);
    });

    test('§5.12 [추정] 표시 순서는 policies 의 agendaDisplayOrder 를 따른다 (인자로 바꿔 시험)', () {
      final result = agendaFor([a('timed'), a('task', allDay: true)], day, order: const ['timed', 'allDayTask', 'allDayNote']);
      expect([for (final i in result) i.id], ['timed', 'task']);
      expect(agendaDisplayOrder, ['allDayTask', 'allDayNote', 'timed']);
    });
  });
}
