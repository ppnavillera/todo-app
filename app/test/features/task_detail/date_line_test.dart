import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';

/// 상세 날짜 줄의 글 (차15, spec §5.11.2·§5.9.3, 캡처 `45`·`62b`). 시계는 2026-11-10(화), 기기 시간대는 서울.
void main() {
  Future<AppTestBed> open(
    WidgetTester tester,
    Map<String, Object?> fields,
  ) async {
    final bed = await openDetailApp(
      tester,
      seed: (bed) {
        bed.readTimeZoneName = () async => 'Asia/Seoul';
        final row = bed.harness.remote.serverTaskById('t1')!;
        row.addAll({'is_all_day': true, 'time_zone': 'Asia/Seoul', ...fields});
      },
    );
    await openRow(tester, '장보기');
    return bed;
  }

  for (final (start, line) in const [
    ('2026-11-10', '오늘, 11월 10일'),
    ('2026-11-11', '내일, 11월 11일'),
    ('2026-11-12', '11월 12일'),
    ('2026-11-15', '다음 일, 11월 15일'),
    ('2026-11-21', '다음 토, 11월 21일'),
    ('2026-11-22', '11월 22일'),
    ('2026-11-08', '11월 8일'),
  ]) {
    testWidgets('§5.11.2 차15 $start 의 날짜 줄은 「$line」', (tester) async {
      final bed = await open(tester, {'start_local': '${start}T00:00:00'});
      expect(semantics('날짜 $line'), findsOneWidget);
      await closeApp(tester, bed);
    });
  }

  testWidgets('§5.11.2 시각이 있으면 첫 줄 끝에 시각이 붙는다', (tester) async {
    final bed = await open(tester, {
      'start_local': '2026-11-10T16:00:00',
      'is_all_day': false,
    });
    expect(semantics('날짜 오늘, 11월 10일, 오후 4:00'), findsOneWidget);
    await closeApp(tester, bed);
  });

  for (final (name, fields, line) in const [
    (
      '같은 날의 시각 범위',
      {
        'start_local': '2026-11-10T09:00:00',
        'due_local': '2026-11-10T11:00:00',
        'is_all_day': false,
      },
      '오늘, 11월 10일, 오전 9:00 - 오전 11:00',
    ),
    (
      '여러 날 종일 (마감은 마지막 날 다음 날 0시)',
      {
        'start_local': '2027-03-08T00:00:00',
        'due_local': '2027-03-11T00:00:00',
      },
      '3월 8일 - 3월 10일',
    ),
    (
      '하루 종일 하루',
      {
        'start_local': '2027-03-08T00:00:00',
        'due_local': '2027-03-09T00:00:00',
      },
      '3월 8일',
    ),
    (
      '여러 날의 시각 범위',
      {
        'start_local': '2027-03-08T09:00:00',
        'due_local': '2027-03-10T11:00:00',
        'is_all_day': false,
      },
      '3월 8일, 오전 9:00 - 3월 10일, 오전 11:00',
    ),
    (
      '시작과 마감이 같은 시각',
      {
        'start_local': '2027-03-08T09:00:00',
        'due_local': '2027-03-08T09:00:00',
        'is_all_day': false,
      },
      '3월 8일, 오전 9:00',
    ),
  ]) {
    testWidgets('§5.11.2 기간 표시 $name: 「$line」', (tester) async {
      final bed = await open(tester, fields);
      expect(semantics('날짜 $line'), findsOneWidget);
      await closeApp(tester, bed);
    });
  }

  testWidgets('§5.9.3 횟수 반복은 둘째 줄에 「매일,5회 후」', (tester) async {
    final bed = await open(tester, {
      'start_local': '2026-11-10T16:00:00',
      'is_all_day': false,
      'repeat_rule': 'FREQ=DAILY;COUNT=5',
      'repeat_basis': 'preset',
    });
    expect(find.text('오늘, 11월 10일, 오후 4:00'), findsOneWidget);
    expect(find.text('매일,5회 후'), findsOneWidget);
    expect(semantics('날짜 오늘, 11월 10일, 오후 4:00 매일,5회 후'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.9.3 끝 없는 반복은 반복 글만 보인다', (tester) async {
    final bed = await open(tester, {
      'start_local': '2026-11-12T00:00:00',
      'repeat_rule': 'FREQ=WEEKLY;BYDAY=TH',
      'repeat_basis': 'preset',
    });
    expect(find.text('매주 (목)'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.9.3 마지막 회차의 상세에는 「매일,1회 후」가 남는다 (캡처 62b)', (tester) async {
    final bed = await open(tester, {
      'start_local': '2026-11-15T00:00:00',
      'repeat_rule': 'FREQ=DAILY;COUNT=1',
      'repeat_basis': 'preset',
    });
    expect(find.text('다음 일, 11월 15일'), findsOneWidget);
    expect(find.text('매일,1회 후'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.9.3 반복이 아니면 둘째 줄이 없다', (tester) async {
    final bed = await open(tester, {'start_local': '2026-11-12T00:00:00'});
    expect(find.byKey(const Key('detail-repeat-line')), findsNothing);
    await closeApp(tester, bed);
  });
}
