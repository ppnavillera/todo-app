import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

SortableTask t(String id, {int p = 0, String title = '', DateTime? due, double order = 0, String? tag}) =>
    SortableTask(id: id, priority: p, title: title, dueAt: due, sortOrder: order, tag: tag);

List<String> ids(Iterable<SortableTask> l) => [for (final e in l) e.id];

void main() {
  group('§5.11.9 정렬·그룹', () {
    test('§5.11.9 우선순위 정렬은 값이 큰 쪽이 앞: 0·5·3·1 → 5·3·1·0 [확인]', () {
      final sorted = sortTasks([t('a', p: 0), t('b', p: 5), t('c', p: 3), t('d', p: 1)], SortKey.priority);
      expect([for (final e in sorted) e.priority], [5, 3, 1, 0]);
    });

    test('§5.11.9 고른 기준 하나 + 같으면 사용자 지정 순서 [확인]', () {
      final sorted = sortTasks([t('a', p: 3, order: 2), t('b', p: 3, order: 1), t('c', p: 5, order: 9)], SortKey.priority);
      expect(ids(sorted), ['c', 'b', 'a']);
    });

    test('§5.11.9 Q41 값이 없는 항목은 방향과 관계없이 맨 뒤 (임시)', () {
      final d1 = DateTime.utc(2026, 10, 1), d2 = DateTime.utc(2026, 10, 2);
      final items = [t('none'), t('late', due: d2), t('early', due: d1)];
      expect(ids(sortTasks(items, SortKey.dueDate)), ['early', 'late', 'none']);
      expect(ids(sortTasks(items, SortKey.dueDate, descending: true)), ['late', 'early', 'none']);
    });

    test('§5.11.9 Q41 사전순은 소문자로 바꾼 뒤 UTF-16 코드 단위 순서 (임시)', () {
      final sorted = sortTasks([t('1', title: 'banana'), t('2', title: 'Apple'), t('3', title: '가나다'), t('4', title: 'cherry')], SortKey.title);
      expect(ids(sorted), ['2', '1', '4', '3']);
    });

    test('§5.11.9 스마트 목록 선택지: 그룹 = 없음·우선순위·태그·마감일·목록 / 정렬 = 우선순위·태그·사전순·마감일', () {
      expect(smartListGroupChoices(), [SortKey.none, SortKey.priority, SortKey.tag, SortKey.dueDate, SortKey.list]);
      expect(smartListSortChoices(), [SortKey.priority, SortKey.tag, SortKey.title, SortKey.dueDate]);
    });

    test('§5.11.9 스마트 목록 선택지에 진행률·완료 시각·사용자 지정 순서·할 일 날짜는 없다', () {
      final all = [...smartListGroupChoices(), ...smartListSortChoices()];
      for (final k in [SortKey.progress, SortKey.completedAt, SortKey.customOrder, SortKey.startDate]) {
        expect(all.contains(k), isFalse, reason: k.name);
      }
    });

    test('§5.11.9 Q45 생성·수정 시각은 설정이 꺼져 있으면(기본) 없고, 켜지면 그룹·정렬 두 묶음에 더해진다', () {
      expect(smartListGroupChoices().contains(SortKey.createdAt), isFalse);
      expect(smartListSortChoices().contains(SortKey.modifiedAt), isFalse);
      final g = smartListGroupChoices(creationModifiedEnabled: true);
      final s = smartListSortChoices(creationModifiedEnabled: true);
      expect([g.contains(SortKey.createdAt), g.contains(SortKey.modifiedAt)], [true, true]);
      expect([s.contains(SortKey.createdAt), s.contains(SortKey.modifiedAt)], [true, true]);
    });

    test('§5.11.9 새 목록의 기본 정렬 = 사용자 지정 순서, 그룹 = 없음', () {
      expect(newListDefaults().sort, SortKey.customOrder);
      expect(newListDefaults().group, SortKey.none);
    });

    test('§5.11.9 Q41 기본 방향은 우선순위만 내림', () {
      expect(defaultDescending(SortKey.priority), isTrue);
      expect(defaultDescending(SortKey.dueDate), isFalse);
      expect(defaultDescending(SortKey.createdAt), isFalse);
    });
  });
  group('§5.11.9 K2 (a)·H-a 칩 「날짜」는 화면에 보이는 행 날짜의 날(day) 단위로 정렬 (A40c 데이터)', () {
    final today = DateTime.utc(2026, 12, 10);
    DateTime d(int offset, [int hour = 0]) => DateTime.utc(2026, 12, 10 + offset, hour);

    /// 행 날짜를 날짜 정렬 값으로 넣은 정렬용 할 일 (`dueAt` 자리에 날 단위 값).
    SortableTask row(
      String id, {
      DateTime? start,
      DateTime? due,
      bool allDay = false,
      double order = 0,
      RowDateView view = RowDateView.general,
    }) => SortableTask(
      id: id,
      dueAt: dateSortValue(start: start, due: due, isAllDay: allDay, today: today, view: view),
      sortOrder: order,
    );

    List<SortableTask> a40c({RowDateView view = RowDateView.general}) => [
      row('가', start: d(1), allDay: true, order: 1, view: view), // 내일 하루 종일
      row('나', start: d(0), due: d(3), allDay: true, order: 2, view: view), // 기간 종일, 마지막 날은 2일 뒤
      row('다', start: d(0, 10), due: d(0, 11), order: 4, view: view), // 오늘 10:00~11:00
      row('마', start: d(0, 15), due: d(0, 16), order: 3, view: view), // 오늘 15:00~16:00, 사용자 지정 순서는 (다)보다 앞
      row('라', order: 5, view: view), // 날짜 없음
    ];

    test('§5.11.9 A40c 오름차순: 마(오늘)→다(오늘)→가(내일)→나(2일 뒤), 날짜 없음(라) 맨 뒤. 같은 날은 사용자 지정 순서', () {
      expect(ids(sortTasks(a40c(), SortKey.dueDate)), ['마', '다', '가', '나', '라']);
    });

    test('§5.11.9 A40c 내림차순: 나→가→마→다, 날짜 없음(라) 맨 뒤(방향 무관), 같은 날 마·다는 사용자 지정 순서가 오름이라 마가 앞', () {
      expect(ids(sortTasks(a40c(), SortKey.dueDate, descending: true)), ['나', '가', '마', '다', '라']);
    });

    test('§5.11.2 H-a 내일 목록에서는 모든 행의 정렬 값이 같아 날짜 정렬이 사용자 지정 순서와 같다', () {
      final rows = [
        row('x3', start: d(1), allDay: true, order: 3, view: RowDateView.tomorrow),
        row('x1', start: d(0), due: d(3), allDay: true, order: 1, view: RowDateView.tomorrow),
        row('x2', start: d(1, 10), due: d(1, 11), order: 2, view: RowDateView.tomorrow),
      ];
      expect(ids(sortTasks(rows, SortKey.dueDate)), ['x1', 'x2', 'x3']);
      expect(ids(sortTasks(rows, SortKey.customOrder)), ['x1', 'x2', 'x3']);
    });
  });
}
