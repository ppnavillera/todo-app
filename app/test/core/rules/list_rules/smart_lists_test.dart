import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/rules/list_rules/list_rules.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

import '../../../support/zones.dart';

const me = 'u1';

SmartTask task({
  String id = 't',
  String? start,
  String? due,
  bool note = false,
  int status = 0,
  bool closed = false,
  int? mode,
  bool deleted = false,
  String owner = me,
  bool showInAll = true,
  bool assignedToMe = false,
  bool hasAssignee = false,
}) =>
    SmartTask(
      id: id,
      start: start == null ? null : parseWall(start),
      due: due == null ? null : parseWall(due),
      isNote: note,
      status: status,
      deletedAt: deleted ? DateTime.utc(2026, 10, 1) : null,
      ownerId: owner,
      listClosed: closed,
      smartListMode: mode,
      showInAllWhenUnset: showInAll,
      assignedToMe: assignedToMe,
      hasAssignee: hasAssignee,
    );

SmartDay dayAt(tz.Location zone, DateTime now) => SmartDay(wallOf(now, zone));

void main() {
  initZones();

  forEachZone('§5.11.2 스마트 목록에 들어가는 할 일', (zone, name) {
    // 시험 시각: 앱 시간대의 2026-10-21 10:00.
    final now = instantOf(parseWall('2026-10-21T10:00'), zone);
    late SmartDay day;
    setUp(() => day = dayAt(zone, now));

    test('§5.11.2 오늘: 지난 미완료 할 일도 들어간다 (시작이 내일 0시 전)', () {
      expect(inToday(task(start: '2026-10-19T09:00'), day, me: me), isTrue);
      expect(inToday(task(start: '2026-10-21T15:00'), day, me: me), isTrue);
      expect(inToday(task(start: '2026-10-22T00:00'), day, me: me), isFalse);
    });

    test('§5.11.2 오늘: 여러 날에 걸친 할 일도 시작이 내일 전이면 들어가고, 날짜 없음·완료는 빠진다', () {
      expect(inToday(task(start: '2026-10-20T09:00', due: '2026-10-25T09:00'), day, me: me), isTrue);
      expect(inToday(task(), day, me: me), isFalse);
      expect(inToday(task(start: '2026-10-21T09:00', status: 2), day, me: me), isFalse);
    });

    test('§5.11.2 내일: 지난 할 일은 들어가지 않고, 내일에 걸친 여러 날 할 일은 들어간다', () {
      expect(inTomorrow(task(start: '2026-10-19T09:00'), day, me: me), isFalse);
      expect(inTomorrow(task(start: '2026-10-22T09:00'), day, me: me), isTrue);
      expect(inTomorrow(task(start: '2026-10-20T09:00', due: '2026-10-23T09:00'), day, me: me), isTrue);
      expect(inTomorrow(task(start: '2026-10-20T09:00', due: '2026-10-22T00:00'), day, me: me), isFalse); // 마감이 내일 0시 이하
      expect(inTomorrow(task(start: '2026-10-23T00:00'), day, me: me), isFalse); // 모레 0시
      expect(inTomorrow(task(start: '2026-10-21T23:59'), day, me: me), isFalse); // 마감 없음: 내일 0시 이전 시작
    });

    test('§5.11.2 최근 7일: 오늘부터 7일 + 지난 미완료 (시작 < 오늘 0시 + 7일, 마감은 보지 않음)', () {
      expect(inWeek(task(start: '2026-10-01T09:00'), day, me: me), isTrue);
      expect(inWeek(task(start: '2026-10-27T23:59'), day, me: me), isTrue);
      expect(inWeek(task(start: '2026-10-28T00:00'), day, me: me), isFalse);
      expect(inWeek(task(start: '2026-10-27T09:00', due: '2026-10-01T09:00'), day, me: me), isTrue);
      expect(inWeek(task(), day, me: me), isFalse);
    });

    test('§5.11.2 노트는 오늘·내일·최근 7일 모두 시작이 오늘 0시 이후인 것만 (지난 노트는 빠진다)', () {
      expect(inToday(task(note: true, start: '2026-10-20T09:00'), day, me: me), isFalse);
      expect(inToday(task(note: true, start: '2026-10-21T00:00'), day, me: me), isTrue);
      expect(inWeek(task(note: true, start: '2026-10-20T09:00'), day, me: me), isFalse);
      expect(inTomorrow(task(note: true, start: '2026-10-22T09:00'), day, me: me), isTrue);
    });

    test('§5.11.2 공통: 삭제 표시·남의 것·보관 목록·삭제 대기는 모두 빠진다', () {
      expect(inToday(task(start: '2026-10-21T09:00', deleted: true), day, me: me), isFalse);
      expect(inToday(task(start: '2026-10-21T09:00', owner: 'other'), day, me: me), isFalse);
      expect(inToday(task(start: '2026-10-21T09:00', closed: true), day, me: me), isFalse);
      expect(inToday(task(id: 'p', start: '2026-10-21T09:00'), day, me: me, pendingDeleteIds: {'p'}), isFalse);
      expect(inAll(task(id: 'p'), me: me, pendingDeleteIds: {'p'}), isFalse);
      expect(inAll(task(), me: me), isTrue);
    });

    test('§5.11.2 「하위 할 일 보이기」가 켜진 오늘 목록에 오늘 날짜 체크리스트 항목 포함', () {
      bool item(String? date, {bool show = true, bool checked = false}) => checklistItemInToday(
            itemDate: date == null ? null : parseWall(date),
            checked: checked,
            showSubtasks: show,
            day: day,
          );
      expect(item('2026-10-21T09:00'), isTrue);
      expect(item('2026-10-22T09:00'), isFalse);
      expect(item('2026-10-21T09:00', show: false), isFalse);
      expect(item('2026-10-21T09:00', checked: true), isFalse);
      expect(item(null), isFalse);
    });
  });

  forEachZone('§5.11.2 Q38 서머타임 날의 오늘·내일 0시 경계 (현재 동작을 고정한 것, 정답 확정 아님)', (zone, name) {
    test('§5.11.2 Q38 봄(2026-03-08, 하루 23시간): 오늘 0시와 내일 0시는 벽시계 날짜 기준이다', () {
      final day = dayAt(zone, instantOf(parseWall('2026-03-08T20:00'), zone));
      expect(formatWall(day.today), '2026-03-08T00:00');
      expect(formatWall(day.tomorrow), '2026-03-09T00:00');
      expect(inToday(task(start: '2026-03-08T23:30'), day, me: me), isTrue);
      expect(inToday(task(start: '2026-03-09T00:00'), day, me: me), isFalse);
      expect(inTomorrow(task(start: '2026-03-09T00:00'), day, me: me), isTrue);
    });

    test('§5.11.2 Q38 가을(2026-11-01, 하루 25시간): 오늘·내일 0시도 벽시계 날짜 기준이다', () {
      final day = dayAt(zone, instantOf(parseWall('2026-11-01T20:00'), zone));
      expect(formatWall(day.today), '2026-11-01T00:00');
      expect(inToday(task(start: '2026-11-01T23:30'), day, me: me), isTrue);
      expect(inTomorrow(task(start: '2026-11-02T00:00'), day, me: me), isTrue);
    });
  }, zones: [newYork]);

  group('§5.11.2 smartListMode [확인] + [추정] 갈래 둘', () {
    test('§5.11.2 smartListMode 1·2 는 모두 표시', () {
      expect(smartListModeAllows(task(mode: 1)), isTrue);
      expect(smartListModeAllows(task(mode: 2)), isTrue);
    });

    test('§5.11.2 값이 없는 옛 데이터: 「전체에 표시」 켬이면 표시, 끔이면 나에게 할당된 것만', () {
      expect(smartListModeAllows(task()), isTrue);
      expect(smartListModeAllows(task(showInAll: false)), isFalse);
      expect(smartListModeAllows(task(showInAll: false, assignedToMe: true)), isTrue);
    });

    test('§5.11.2 [추정] 담당자가 없는 1인 사용에서 smartListMode 3 은 아무것도 안 보인다 (정책 기본값)', () {
      expect(smartListModeAllows(task(mode: 3)), isFalse);
      expect(smartListModeAllows(task(mode: 3, assignedToMe: true)), isFalse); // 담당자 없음(hasAssignee false)
    });

    test('§5.11.2 [추정] 반대 갈래: 1인 사용 3 숨김을 끄면 나에게 할당된 것만', () {
      expect(smartListModeAllows(task(mode: 3, assignedToMe: true), mode3HiddenForSolo: false), isTrue);
      expect(smartListModeAllows(task(mode: 3), mode3HiddenForSolo: false), isFalse);
      expect(smartListModeAllows(task(mode: 3, hasAssignee: true, assignedToMe: true)), isTrue);
    });

    test('§5.11.2 [추정] 그 밖의 값이면 스마트 목록에 안 나온다 (정책 기본값) / 반대 갈래는 나온다', () {
      expect(smartListModeAllows(task(mode: 9)), isFalse);
      expect(smartListModeAllows(task(mode: 9), unknownShown: true), isTrue);
    });
  });
}
