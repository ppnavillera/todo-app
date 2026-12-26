import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/list_rules/task_date_label.dart';

import 'date_data.dart';

/// 계약 5장 날짜 데이터 표의 글자 (기대값은 표에서 가져온다).
final _texts = RowDateTexts(
  today: '오늘',
  tomorrow: '내일',
  other: (m, d) => '$m월 $d일',
);

void main() {
  group('§5.11.2 행 날짜 글자: 계약 5장 날짜 데이터 표(H-a) 일반 보기(오늘·다음 7일·일반 목록)', () {
    for (final r in dateRows) {
      final expected = r.ownLabel;
      test('§5.11.2 ${r.name} 일반 보기 → 「$expected」', () {
        expect(
          taskDateLabel(
            start: r.start,
            due: r.due,
            isAllDay: r.isAllDay,
            today: today,
            texts: _texts,
          ),
          expected,
        );
      });
    }

    test(
      '§5.11.2 오늘 목록 행 d1~d8 의 글자는 표와 같다 (d5·d6 「12월 12일」, d7 「내일」, d8 「12월 8일」)',
      () {
        for (final r in dateRows.where((r) => r.todayLabel != null)) {
          expect(
            taskDateLabel(
              start: r.start,
              due: r.due,
              isAllDay: r.isAllDay,
              today: today,
              texts: _texts,
            ),
            r.todayLabel,
            reason: r.name,
          );
        }
      },
    );
  });

  group('§5.11.2 [확인] 내일 목록: 항목마다 내일 기준 상대 날짜 — 모든 행이 「내일」 (H-a)', () {
    test('§5.11.2 내일 목록의 행(d3·d4·d5·d6·d7)은 모두 「내일」이다 (걸친·이미 시작한 할 일도)', () {
      final inTomorrow = dateRows
          .where((r) => r.tomorrowLabel != null)
          .toList();
      expect(
        [for (final r in inTomorrow) r.name],
        ['d3', 'd4', 'd5', 'd6', 'd7'],
      );
      for (final r in inTomorrow) {
        expect(
          taskDateLabel(
            start: r.start,
            due: r.due,
            isAllDay: r.isAllDay,
            today: today,
            texts: _texts,
            view: RowDateView.tomorrow,
          ),
          '내일',
          reason: r.name,
        );
        expect(r.tomorrowLabel, '내일');
      }
    });

    test(
      '§5.11.2 같은 d5·d6·d7 이 일반 보기에서는 「12월 12일」·「12월 12일」·「내일」이라 두 규칙이 구별된다',
      () {
        String? general(String n) {
          final r = dateRows.firstWhere((r) => r.name == n);
          return taskDateLabel(
            start: r.start,
            due: r.due,
            isAllDay: r.isAllDay,
            today: today,
            texts: _texts,
          );
        }

        expect(
          [general('d5'), general('d6'), general('d7')],
          ['12월 12일', '12월 12일', '내일'],
        );
      },
    );

    test('§5.11.2 날짜가 없는 할 일은 내일 목록에서도 글자가 없다', () {
      expect(
        taskDateLabel(
          isAllDay: false,
          today: today,
          texts: _texts,
          view: RowDateView.tomorrow,
        ),
        isNull,
      );
    });
  });

  group('§5.11.9 행 날짜(K2 (a)): 마감이 있으면 마감, 없으면 시작, 종일 기간은 마감 − 1ms 의 날짜', () {
    test('§5.11.9 하루 종일(시작만) → 시작 날짜', () {
      expect(rowDateOf(start: day(1), isAllDay: true), day(1));
    });

    test('§5.11.9 기간 종일(시작 오늘, 마감 3일 뒤 00:00) → 마지막 날은 2일 뒤', () {
      expect(rowDateOf(start: day(0), due: day(3), isAllDay: true), day(2));
    });

    test('§5.11.9 시간 있음(오늘 10:00~11:00) → 마감의 날짜(오늘)', () {
      expect(
        rowDateOf(start: day(0, 10), due: day(0, 11), isAllDay: false),
        day(0),
      );
    });

    test('§5.11.9 시간 있는 기간(시작 오늘 10:00, 마감 모레 10:00) → 마감의 날짜(모레)', () {
      expect(
        rowDateOf(start: day(0, 10), due: day(2, 10), isAllDay: false),
        day(2),
      );
    });

    test('§5.11.9 날짜 없음 → null', () {
      expect(rowDateOf(isAllDay: false), isNull);
    });

    test('§5.11.9 마감이 시작보다 앞서는 하루 종일 입력(마감 = 시작 0시)은 시작 날짜', () {
      expect(rowDateOf(start: day(2), due: day(2), isAllDay: true), day(2));
    });

    test('§5.11.9 [추정] 갈래를 끄면 시작 날짜만 본다', () {
      expect(
        rowDateOf(
          start: day(0),
          due: day(3),
          isAllDay: true,
          usesDueElseStart: false,
        ),
        day(0),
      );
    });

    test(
      '§5.11.9 Asia/Seoul 자정 경계: 마감 23:59:59.999 는 그날, 다음 날 00:00 종일 마감은 전날',
      () {
        expect(
          rowDateOf(
            start: day(0),
            due: DateTime.utc(2026, 12, 10, 23, 59, 59, 999),
            isAllDay: false,
          ),
          day(0),
        );
        expect(rowDateOf(start: day(0), due: day(1), isAllDay: true), day(0));
        expect(rowDateOf(start: day(0), due: day(1), isAllDay: false), day(1));
      },
    );
  });

  group('§5.11.9 날짜 정렬 값(K2 (a), H-a): 날 단위, 같은 날은 같은 값, 내일 보기는 전 행 같은 값', () {
    DateTime? value(DateRowData r, {RowDateView view = RowDateView.general}) =>
        dateSortValue(
          start: r.start,
          due: r.due,
          isAllDay: r.isAllDay,
          today: today,
          view: view,
        );

    test(
      '§5.11.9 A40c 데이터: (마) 오늘 15:00~16:00 과 (다) 오늘 10:00~11:00 은 같은 날이라 값이 같다',
      () {
        final a = dateSortValue(
          start: day(0, 15),
          due: day(0, 16),
          isAllDay: false,
          today: today,
        );
        final b = dateSortValue(
          start: day(0, 10),
          due: day(0, 11),
          isAllDay: false,
          today: today,
        );
        expect(a, b);
        expect(a, day(0));
      },
    );

    test(
      '§5.11.9 A40c 데이터: (가) 내일 하루 종일 < (나) 기간 종일의 마지막 날(2일 뒤), (라) 날짜 없음은 null',
      () {
        final ga = dateSortValue(start: day(1), isAllDay: true, today: today);
        final na = dateSortValue(
          start: day(0),
          due: day(3),
          isAllDay: true,
          today: today,
        );
        expect(ga, day(1));
        expect(na, day(2));
        expect(ga!.isBefore(na!), isTrue);
        expect(dateSortValue(isAllDay: false, today: today), isNull);
      },
    );

    test('§5.11.2 내일 보기: d3~d7 의 정렬 값이 전부 같다(내일)', () {
      final tomorrowRows = dateRows.where((r) => r.tomorrowLabel != null);
      final values = {
        for (final r in tomorrowRows) value(r, view: RowDateView.tomorrow),
      };
      expect(values, {day(1)});
    });

    test('§5.11.9 일반 보기: 같은 d3~d7 의 값은 서로 다르다 (내일 보기와 구별)', () {
      final tomorrowRows = dateRows.where((r) => r.tomorrowLabel != null);
      expect({for (final r in tomorrowRows) value(r)}.length, greaterThan(1));
    });

    test('§5.11.9 [추정] 따라가기를 끄면 마감 시각을 그대로 쓴다', () {
      expect(
        dateSortValue(
          start: day(0),
          due: day(0, 11),
          isAllDay: false,
          today: today,
          followsRowDate: false,
        ),
        day(0, 11),
      );
    });
  });
  group('§5.11.2 다음 7일의 행 날짜 (N2, 사람 결정 2026-12-11): 머리글의 날을 따른다', () {
    for (final r in dateRows.where((r) => r.weekLabel != null)) {
      test(
        '§5.11.2 N2 ${r.name} 다음 7일 → 「${r.weekLabel}」 (자기 날짜는 「${r.ownLabel}」)',
        () {
          expect(
            taskDateLabel(
              start: r.start,
              due: r.due,
              isAllDay: r.isAllDay,
              today: today,
              texts: _texts,
              view: RowDateView.week,
            ),
            r.weekLabel,
          );
        },
      );
    }

    test('§5.11.2 N2 날짜 정렬 값: 다음 7일 보기는 머리글의 날, 일반 보기는 자기 날짜', () {
      final d5 = dateRows.firstWhere((r) => r.name == 'd5');
      expect(
        dateSortValue(
          start: d5.start,
          due: d5.due,
          isAllDay: d5.isAllDay,
          today: today,
          view: RowDateView.week,
        ),
        day(0),
        reason: '켜져 있을 때(기본) 머리글의 날은 오늘',
      );
      expect(
        dateSortValue(
          start: d5.start,
          due: d5.due,
          isAllDay: d5.isAllDay,
          today: today,
        ),
        day(2),
        reason: '일반 보기는 자기 날짜 (마지막 날 D+2)',
      );
    });

    test('§5.11.2 N2 isTodayOrTomorrow: 오늘·내일만 참 (글자 색 구분)', () {
      expect(isTodayOrTomorrow(day(0), today: today), isTrue);
      expect(isTodayOrTomorrow(day(1), today: today), isTrue);
      expect(isTodayOrTomorrow(day(2), today: today), isFalse);
      expect(isTodayOrTomorrow(day(-1), today: today), isFalse);
    });
  });

  group('§5.11.2 [추정] 상세 날짜 줄의 기간', () {
    DateTime at(int d, [int h = 0]) => DateTime.utc(2027, 3, d, h);

    test('§5.11.2 시각 있는 범위는 시작과 끝 시각이다', () {
      expect(rowRangeOf(start: at(8, 9), due: at(8, 11), isAllDay: false), (
        start: at(8, 9),
        end: at(8, 11),
      ));
    });

    test('§5.11.2 여러 날 종일의 끝은 마지막 날이다', () {
      expect(rowRangeOf(start: at(8), due: at(11), isAllDay: true), (
        start: at(8),
        end: at(10),
      ));
    });

    test('§5.11.2 한쪽이 없거나 하루·같은 시각·거꾸로면 범위가 아니다', () {
      for (final (start, due, allDay) in [
        (at(8), null, true),
        (null, at(8, 9), false),
        (at(8), at(9), true),
        (at(8), at(8), true),
        (at(8, 9), at(8, 9), false),
        (at(8, 11), at(8, 9), false),
      ]) {
        expect(
          rowRangeOf(start: start, due: due, isAllDay: allDay),
          isNull,
          reason: '$start $due $allDay',
        );
      }
    });
  });
}
