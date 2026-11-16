import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/recurrence/complete.dart';
import 'package:todo_app/core/rules/recurrence/repeat_rule.dart';
import 'package:todo_app/core/rules/recurrence/repeat_task.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/shared_cases.dart';
import '../../../support/zones.dart';

DateTime? wall(Object? v) => v == null ? null : parseWall(v as String);

RepeatTask taskOf(Map<dynamic, dynamic> m, {String id = 'orig'}) => RepeatTask(
      id: id,
      start: wall(m['start']),
      due: wall(m['due']),
      isAllDay: (m['allDay'] ?? false) as bool,
      rule: m['rule'] as String?,
      basis: m['basis'] as String?,
    );

String? w(DateTime? v) => v == null ? null : formatWall(v);

String? stdRule(String? r) => RepeatRule.tryParse(r)?.copyWith(completedCount: null).format(prefix: false);

int _counter = 0;
String newId() => 'new-${++_counter}';

final now = parseWall('2026-10-21T10:30');

RepeatTask base({
  String rule = 'FREQ=WEEKLY;BYDAY=WE;COUNT=3',
  bool allDay = false,
  bool checklist = false,
  List<ChecklistItem> items = const [],
  List<DateTime> ex = const [],
}) =>
    RepeatTask(
      id: 'orig',
      start: parseWall('2026-10-21T09:00'),
      due: parseWall('2026-10-21T10:00'),
      isAllDay: allDay,
      rule: rule,
      basis: '0',
      isChecklist: checklist,
      items: items,
      exDates: ex,
      focusMs: 5000,
      progress: 50,
      remindAt: parseWall('2026-10-21T08:55'),
      snoozedAt: parseWall('2026-10-21T09:05'),
      reminders: const ['TRIGGER:-PT5M'],
    );

RepeatCompleteResult complete(RepeatTask t, {int status = 2, List<RepeatTask> children = const [], bool closed = false}) =>
    completeRepeating(task: t, status: status, now: now, today: now, newId: newId, children: children, isClosed: closed);

void main() {
  initZones();

  runCases('s5_9_7_complete.json', '§5.9.7 반복 할 일 완료 (shared-testdata)', (c, zone) {
    final task = taskOf(c.input['task'] as Map);
    final cNow = wall(c.input['now'])!;
    final today = wall(c.input['today'])!;
    final status = c.input['status'] as int;
    if (c.input['op'] == 'complete') {
      final r = completeRepeating(task: task, status: status, now: cNow, today: today, newId: () => 'copy');
      final exp = c.expect;
      if (exp['ended'] == true) {
        expect(r.seriesEnded, isTrue);
        expect(r.completedCopy, isNull);
      }
      if (exp['original'] != null) {
        final o = (exp['original'] as Map);
        expect(w(r.original.start), o['start']);
        expect(w(r.original.due), o['due']);
        expect(r.original.status, o['status']);
        expect(stdRule(r.original.rule), o['stdRule']);
      }
      if (exp['copy'] != null) {
        final cp = (exp['copy'] as Map);
        expect(w(r.completedCopy!.start), cp['start']);
        expect(w(r.completedCopy!.due), cp['due']);
        expect(r.completedCopy!.status, cp['status']);
        expect(r.completedCopy!.rule, cp['rule']);
        expect(r.completedCopy!.completedAt, cNow);
      }
    } else {
      final r = completeThisOccurrenceOnly(
          task: task, occurrenceStart: wall(c.input['occurrence'])!, status: status, now: cNow, today: today, newId: () => 'copy');
      final exp = c.expect;
      if (exp['completedOriginal'] == true) {
        expect(r.completedCopy, isNull);
        expect(r.original.status, 2);
        expect(r.original.completedAt, cNow);
        return;
      }
      final o = (exp['original'] as Map);
      expect(w(r.original.start), o['start']);
      expect([for (final e in r.original.exDates) formatWall(e)], (o['exDates'] as List).cast<String>());
      expect(stdRule(r.original.rule), o['stdRule']);
      expect(r.original.status, 0);
      final cp = (exp['copy'] as Map);
      expect(w(r.completedCopy!.start), cp['start']);
      expect(w(r.completedCopy!.due), cp['due']);
      expect(r.completedCopy!.status, cp['status']);
      expect(r.completedCopy!.rule, cp['rule']);
      expect(r.completedCopy!.basis, cp['basis']);
      expect(r.completedCopy!.exDates, isEmpty);
    }
  });

  forEachZone('§5.9.7 일반 경로 세부', (zone, zoneName) {
  group('§5.9.7 일반 경로 [확인] 세부', () {
    test('§5.9.7 TK_COMPLETEDCOUNT 를 1 올리고, 옛 시작일과 새 시작일 사이의 제외 날짜 수만큼 더 올린다', () {
      final r = complete(base(rule: 'RRULE:FREQ=DAILY'));
      expect(RepeatRule.tryParse(r.original.rule)!.completedCount, 1);
      final r2 = complete(base(rule: 'RRULE:FREQ=DAILY;TK_COMPLETEDCOUNT=4', ex: [parseWall('2026-10-22T09:00'), parseWall('2026-10-23T09:00')]));
      expect(formatWall(r2.original.start!), '2026-10-24T09:00');
      expect(RepeatRule.tryParse(r2.original.rule)!.completedCount, 4 + 1 + 2);
    });

    test('§5.9.7 접두어는 입력 모양을 따른다 (RRULE: 없으면 없이, 있으면 있게)', () {
      expect(complete(base(rule: 'FREQ=DAILY')).original.rule, 'FREQ=DAILY;TK_COMPLETEDCOUNT=1');
      expect(complete(base(rule: 'RRULE:FREQ=DAILY')).original.rule, 'RRULE:FREQ=DAILY;TK_COMPLETEDCOUNT=1');
    });

    test('§5.9.7 원본: 완료 시각 비움, 진행률 0, 집중 수치 초기화, 다시 알림·미뤄 둔 알림 지움, 반복 첫 날짜 = 새 시작, 알림 다시 저장', () {
      final r = complete(base());
      expect(r.original.completedAt, isNull);
      expect(r.original.progress, 0);
      expect(r.original.focusMs, 0);
      expect(r.resetFocus, isTrue);
      expect(r.rescheduleReminders, isTrue);
      expect(r.original.remindAt, isNull);
      expect(r.original.snoozedAt, isNull);
      expect(r.original.repeatFirstDate, r.original.start);
      expect(r.original.reminders, ['TRIGGER:-PT5M']);
    });

    test('§5.9.7 사본: 완료 시각 = 지금, 반복 규칙 없음, 새 ID, 되돌리기 대상에 원본이 없다', () {
      final r = complete(base());
      expect(r.completedCopy!.completedAt, now);
      expect(r.completedCopy!.rule, isNull);
      expect(r.completedCopy!.id, isNot('orig'));
      expect(r.undoTargetIds, [r.completedCopy!.id]);
      expect(r.undoTargetIds.contains('orig'), isFalse);
    });

    test('§5.9.7 체크리스트 모드일 때만 항목 날짜를 옮기고 체크를 푼다', () {
      final items = [ChecklistItem(id: 'a', date: parseWall('2026-10-21T09:00'), checked: true)];
      final on = complete(base(checklist: true, items: items)).original.items.single;
      expect(formatWall(on.date!), '2026-10-28T09:00');
      expect(on.checked, isFalse);
      final off = complete(base(checklist: false, items: items)).original.items.single;
      expect(formatWall(off.date!), '2026-10-21T09:00');
      expect(off.checked, isTrue);
    });

    test('§5.9.7 하위 할 일 4규칙: 사본을 완료 사본 밑에 붙이고, 원본 하위는 되돌리고, 예전 완료 사본은 옮기고, 날짜는 바꾸지 않는다', () {
      final child = RepeatTask(
        id: 'child',
        parentId: 'orig',
        start: parseWall('2026-10-21T12:00'),
        status: 2,
        progress: 100,
        focusMs: 700,
        isChecklist: true,
        items: const [ChecklistItem(id: 'i', checked: true)],
      );
      final past = RepeatTask(id: 'past', parentId: 'orig', status: 2, isCompletedCopy: true);
      final r = complete(base(), children: [child, past]);
      expect(r.childCopies.length, 1);
      expect(r.childCopies.single.parentId, r.completedCopy!.id);
      expect(r.childCopies.single.status, 2);
      expect(r.childCopies.single.completedAt, now);
      expect(r.childCopies.single.id, isNot('child'));
      expect(r.childrenReset.single.status, 0);
      expect(r.childrenReset.single.progress, 0);
      expect(r.childrenReset.single.focusMs, 0);
      expect(r.childrenReset.single.items.single.checked, isFalse);
      expect(r.childrenReset.single.start, child.start); // 하위 할 일의 날짜는 바꾸지 않는다
      expect(r.movedCopies.single.id, 'past');
      expect(r.movedCopies.single.parentId, r.completedCopy!.id);
      expect(r.undoTargetIds, [r.completedCopy!.id, r.childCopies.single.id]);
    });

    test('§5.9.7 다음 발생일이 없으면 하위 할 일을 그냥 완료한다 (포기도 같은 구조)', () {
      final child = RepeatTask(id: 'child', parentId: 'orig');
      final done = complete(base(rule: 'FREQ=DAILY;COUNT=1'), children: [child]);
      expect(done.seriesEnded, isTrue);
      expect(done.childrenReset.single.status, 2);
      final abandoned = complete(base(rule: 'FREQ=DAILY;COUNT=1'), status: -1, children: [child]);
      expect(abandoned.original.status, -1);
      expect(abandoned.childrenReset.single.status, -1);
    });

    test('§5.9.7 닫힌 목록의 할 일이면 다음 발생일이 있어도 시리즈를 끝낸다', () {
      final r = complete(base(rule: 'FREQ=DAILY'), closed: true);
      expect(r.seriesEnded, isTrue);
      expect(r.original.status, 2);
      expect(r.original.rule, 'FREQ=DAILY');
    });

    test('§5.9.7 COUNT=n 시리즈를 끝까지 완료하면 정확히 n번에서 끝난다 (COUNT=3)', () {
      var t = base(rule: 'FREQ=DAILY;COUNT=3');
      var times = 0;
      while (true) {
        final r = complete(t);
        times++;
        t = r.original;
        if (r.seriesEnded) break;
      }
      expect(times, 3);
    });
  });
  });
}
