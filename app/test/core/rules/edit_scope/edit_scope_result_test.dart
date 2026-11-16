import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/edit_scope/edit_scope.dart';
import 'package:todo_app/core/rules/recurrence/repeat_rule.dart';
import 'package:todo_app/core/rules/recurrence/repeat_task.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';
import '../../../support/zones.dart';

int _n = 0;
String newId() => 'new-${++_n}';
final today = parseWall('2026-10-30T10:00');
final occ = parseWall('2026-11-04T09:00');

RepeatTask weekly({String rule = 'RRULE:FREQ=WEEKLY;BYDAY=WE', String basis = '2', List<DateTime> ex = const []}) => RepeatTask(
      id: 'orig',
      start: parseWall('2026-10-21T09:00'),
      due: parseWall('2026-10-21T10:30'),
      rule: rule,
      basis: basis,
      exDates: ex,
      repeatId: 'rep',
      repeatReminderAt: parseWall('2026-10-21T08:55'),
      repeatFirstDate: parseWall('2026-10-21T09:00'),
    );

String? w(DateTime? v) => v == null ? null : formatWall(v);

ScopeEditResult change(EditScope scope, RepeatTask t,
        {bool first = false, bool onlyReminder = false, bool repeatChanged = false, String? newRule, String? newBasis}) =>
    applyDateChange(
      scope: scope,
      task: t,
      occurrenceStart: first ? t.start! : occ,
      isFirstOccurrence: first,
      newStart: parseWall('2026-11-05T09:00'),
      newDue: parseWall('2026-11-05T10:30'),
      today: today,
      newId: newId,
      onlyReminderChanged: onlyReminder,
      repeatChanged: repeatChanged,
      newRule: newRule,
      newBasis: newBasis,
    );

void main() {
  forEachZone('§5.9.8 범위별 결과 (날짜 계산)', (zone, zoneName) {
  group('§5.9.8 이 회차와 이후 + 날짜 변경 (시리즈 나누기)', () {
    test('§5.9.8 매주 수 반복의 11-04 회차를 11-05 로: 원래 시리즈 UNTIL=20261103·COUNT 0·수정 시각 유지, 새 시리즈는 11-05 시작', () {
      final r = change(EditScope.thisAndFuture, weekly(rule: 'RRULE:FREQ=WEEKLY;BYDAY=WE;COUNT=6'));
      expect(r.original!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=WE;COUNT=0;UNTIL=20261103');
      expect(r.keepModifiedAt, isTrue);
      expect(r.originalCountCleared, isTrue);
      expect(w(r.created!.start), '2026-11-05T09:00');
      expect(w(r.created!.due), '2026-11-05T10:30');
    });

    test('§5.9.8 새 시리즈의 규칙은 새 시작일 기준으로 다시 만들고(프리셋 BYDAY=TH) 남은 횟수를 다시 센다 (6 − 지난 2 = 4)', () {
      final r = change(EditScope.thisAndFuture, weekly(rule: 'RRULE:FREQ=WEEKLY;BYDAY=WE;COUNT=6'));
      expect(r.created!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=TH;COUNT=4');
      expect(r.created!.id, isNot('orig'));
    });

    test('§5.9.8 [추정] 시리즈 나누기 UNTIL 의 반대 갈래: 그 회차 날짜 자체', () {
      final r = applyDateChange(
        scope: EditScope.thisAndFuture,
        task: weekly(),
        occurrenceStart: occ,
        isFirstOccurrence: false,
        newStart: parseWall('2026-11-05T09:00'),
        today: today,
        newId: newId,
        dayBeforeUntil: false,
      );
      expect(r.original!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=WE;UNTIL=20261104');
    });

    test('§5.9.8 이 회차와 이후를 첫 회차에서 고르면 모든 회차를 고친 것과 같이 원본 자체를 고친다', () {
      final r = change(EditScope.thisAndFuture, weekly(), first: true);
      expect(r.created, isNull);
      expect(r.keepModifiedAt, isFalse);
      expect(w(r.original!.start), '2026-11-05T09:00');
    });
  });

  group('§5.9.8 이 회차만 + 날짜 변경', () {
    test('§5.9.8 반복 설정을 안 바꿨으면 복제본의 반복을 모두 지운다 (규칙 없음, 기준 "2", 반복 ID·반복 알림 시각·반복 첫 날짜 없음, 제외 날짜 비움)', () {
      final r = change(EditScope.thisOnly, weekly(ex: [parseWall('2026-10-28T09:00')]));
      final clone = r.created!;
      expect(clone.rule, isNull);
      expect(clone.basis, '2');
      expect(clone.repeatId, isNull);
      expect(clone.repeatReminderAt, isNull);
      expect(clone.repeatFirstDate, isNull);
      expect(clone.exDates, isEmpty);
      expect(w(clone.start), '2026-11-05T09:00');
      // 원본에는 「이 회차 빼기」(가상 회차: 제외 날짜에 그 회차 시작일).
      expect([for (final e in r.original!.exDates) formatWall(e)], ['2026-10-28T09:00', '2026-11-04T09:00']);
      expect(w(r.original!.start), '2026-10-21T09:00');
    });

    test('§5.9.8 같은 화면에서 반복 설정을 직접 바꿨으면 그 규칙·기준을 복제본에 넣고 새 날짜에 맞춘다', () {
      final r = change(EditScope.thisOnly, weekly(),
          repeatChanged: true, newRule: 'RRULE:FREQ=WEEKLY;BYDAY=WE', newBasis: '2');
      expect(r.created!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=TH');
      expect(r.created!.basis, '2');
    });
  });

  group('§5.9.8 모든 회차 + 날짜 변경', () {
    test('§5.9.8 알림만 바꾼 경우에는 제외 날짜를 비우지 않고, 그 밖에는 모두 비운다', () {
      final t = weekly(ex: [parseWall('2026-10-28T09:00')]);
      expect(change(EditScope.all, t, first: true, onlyReminder: true).original!.exDates.length, 1);
      expect(change(EditScope.all, t, first: true).original!.exDates, isEmpty);
    });

    test('§5.9.8 펼친 가상 회차(11-04)에서 11-05 로 바꾸면 「새 시작 − 그 회차 시작」(1일)만큼 원본 시작일에 더하고 마감 = 새 시작 + 원래 길이, 규칙을 다시 만든다', () {
      final r = change(EditScope.all, weekly());
      expect(w(r.original!.start), '2026-10-22T09:00');
      expect(w(r.original!.due), '2026-10-22T10:30');
      expect(r.original!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=TH');
      expect(r.created, isNull);
    });

    test('§5.9.8 첫 회차에서 바꾸면 새 시작·마감을 그대로 쓴다 (기준 "0" 은 규칙을 다시 만들지 않는다)', () {
      final r = change(EditScope.all, weekly(basis: '0'), first: true);
      expect(w(r.original!.start), '2026-11-05T09:00');
      expect(r.original!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=WE');
    });
  });

  group('§5.9.8 지울 때', () {
    test('§5.9.8 모든 회차 삭제: 제외 날짜를 비우고 휴지통 처리', () {
      final r = applyDelete(
          scope: EditScope.all,
          task: weekly(ex: [parseWall('2026-10-28T09:00')]),
          occurrenceStart: occ,
          isFirstOccurrence: false,
          today: today);
      expect(r.original!.exDates, isEmpty);
      expect(r.deleteAction, DeleteAction.trash);
    });

    test('§5.9.8 영구 삭제 표시를 넘기면 휴지통 대신 영구 삭제', () {
      final r = applyDelete(
          scope: EditScope.all, task: weekly(), occurrenceStart: occ, isFirstOccurrence: false, today: today, permanent: true);
      expect(r.deleteAction, DeleteAction.permanent);
    });

    test('§5.9.8 이 회차만 삭제: 이 회차 빼기만 (복제본 없음, 영구 삭제 표시를 써도 휴지통·영구 삭제 아님)', () {
      final r = applyDelete(
          scope: EditScope.thisOnly, task: weekly(), occurrenceStart: occ, isFirstOccurrence: false, today: today, permanent: true);
      expect(r.created, isNull);
      expect(r.deleteAction, DeleteAction.none);
      expect(r.original!.exDates, [occ]);
    });

    test('§5.9.8 이 회차와 이후 삭제(첫 회차 아님): 규칙에 끝 날짜를 넣어 바로 저장하고 그 할 일도 삭제 대기에 넣는다', () {
      final r = applyDelete(
          scope: EditScope.thisAndFuture, task: weekly(rule: 'RRULE:FREQ=WEEKLY;BYDAY=WE'), occurrenceStart: occ, isFirstOccurrence: false, today: today);
      expect(r.original!.rule, 'RRULE:FREQ=WEEKLY;BYDAY=WE;UNTIL=20261103');
      expect(r.alsoPendingDelete, isTrue);
      expect(r.deleteAction, DeleteAction.none);
    });

    test('§5.9.8 이 회차와 이후 삭제(첫 회차): 모든 회차 삭제와 같음 (확인 필요: 표에는 첫 회차의 「이후」 선택지가 없다)', () {
      final r = applyDelete(
          scope: EditScope.thisAndFuture, task: weekly(), occurrenceStart: weekly().start!, isFirstOccurrence: true, today: today);
      expect(r.deleteAction, DeleteAction.trash);
    });
  });

  group('§5.9.8 이 회차 빼기 [확인]', () {
    test('§5.9.8 가상 회차 갈래: COUNT 를 줄이고 그 회차 시작일을 제외 날짜에 더한다', () {
      final r = removeOccurrence(
          task: weekly(rule: 'RRULE:FREQ=WEEKLY;BYDAY=WE;COUNT=5'), occurrenceStart: occ, isFirstOccurrence: false, today: today);
      expect(RepeatRule.tryParse(r.task.rule)!.count, 4);
      expect(r.task.exDates, [occ]);
      expect(w(r.task.start), '2026-10-21T09:00');
    });

    test('§5.9.8 첫 회차 갈래: 원본을 다음 발생일로 옮기고 COUNT 를 줄이며 진행률 0, 체크리스트 모드면 항목 날짜 이동·체크 해제', () {
      final t = weekly(rule: 'RRULE:FREQ=WEEKLY;BYDAY=WE;COUNT=5', basis: '0').copyWith(
        progress: 60,
        isChecklist: true,
        items: [ChecklistItem(id: 'a', date: parseWall('2026-10-21T09:00'), checked: true)],
      );
      final r = removeOccurrence(task: t, occurrenceStart: t.start!, isFirstOccurrence: true, today: today);
      expect(w(r.task.start), '2026-10-28T09:00');
      expect(w(r.task.due), '2026-10-28T10:30');
      expect(RepeatRule.tryParse(r.task.rule)!.count, 4);
      expect(r.task.progress, 0);
      expect(w(r.task.items.single.date), '2026-10-28T09:00');
      expect(r.task.items.single.checked, isFalse);
    });

    test('§5.9.8 첫 회차 갈래: COUNT 규칙이 아니면 회차 카운터(완료 회차 수)를 올린다', () {
      final t = weekly(rule: 'RRULE:FREQ=WEEKLY;BYDAY=WE', basis: '0');
      final r = removeOccurrence(task: t, occurrenceStart: t.start!, isFirstOccurrence: true, today: today);
      expect(RepeatRule.tryParse(r.task.rule)!.completedCount, 1);
    });

    test('§5.9.8 첫 회차 갈래: 다음 발생일이 없으면 원본은 그대로 (COUNT=1)', () {
      final t = weekly(rule: 'RRULE:FREQ=WEEKLY;BYDAY=WE;COUNT=1', basis: '0');
      final r = removeOccurrence(task: t, occurrenceStart: t.start!, isFirstOccurrence: true, today: today);
      expect(r.noNextOccurrence, isTrue);
      expect(r.task, t);
    });
  });
  });
}
