import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';
import 'package:todo_app/features/repeat/repeat_strings.dart' as rs;

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/rows.dart';

/// 앱에서 연 달력 시트·빠른 지정 팝업의 반복 (5A 계약 A9·A12·A13·A15~A17·A19, Q214, spec §5.9, 00 §8.3).
/// 시계는 2026-11-10(화) 18:00, 기기 시간대는 서울.
void main() {
  Future<AppTestBed> openApp(
    WidgetTester tester, {
    Map<String, Object?> fields = const {},
    Map<String, Object?>? settings,
  }) async {
    final bed = await openDetailApp(
      tester,
      seed: (bed) {
        bed.readTimeZoneName = () async => 'Asia/Seoul';
        bed.harness.remote.serverTaskById('t1')!.addAll(fields);
        if (settings != null) {
          bed.harness.remote.tables['user_settings']!.add(
            tableRow(
              'user_settings',
              's1',
              changedAt: '2026-11-10T08:00:09.000000+00:00',
              extra: {'data': settings},
            ),
          );
        }
      },
    );
    await openRow(tester, '장보기');
    return bed;
  }

  /// 2026-11-12(목) 09:00~11:00.
  Map<String, Object?> timed() => {
    'start_local': '2026-11-12T09:00:00',
    'due_local': '2026-11-12T11:00:00',
    'is_all_day': false,
    'time_zone': 'Asia/Seoul',
  };

  Map<String, Object?> repeating(String rule, {String basis = 'preset'}) => {
    ...timed(),
    'repeat_rule': rule,
    'repeat_basis': basis,
    'repeat_first_date': '2026-11-12T09:00:00',
  };

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Future<void> tapName(WidgetTester tester, String label) =>
      tapOn(tester, semantics(label));

  /// 상세의 날짜 줄.
  Future<void> openSheet(WidgetTester tester) async {
    await tapOn(tester, semanticsStarting('날짜 '));
    expect(find.byType(DateSheet), findsOneWidget);
  }

  Future<void> turn(WidgetTester tester, String wheel, int steps) async {
    for (var i = 0; i < steps.abs(); i++) {
      if (steps > 0) {
        tester.semantics.increase(find.semantics.byLabel(wheel));
      } else {
        tester.semantics.decrease(find.semantics.byLabel(wheel));
      }
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Map<String, Object?> server(AppTestBed bed) =>
      bed.harness.remote.serverTaskById('t1')!;

  Set<String> lastChanges(AppTestBed bed) =>
      bed.harness.remote.updateCalls.last.changes.keys.toSet();

  void expectChecked(WidgetTester tester, String name) => expect(
    tester.getSemantics(semantics(name)),
    isSemantics(hasCheckedState: true, isChecked: true),
  );

  testWidgets('§5.9.3 A13 「단순 목록」 설정이면 주중·휴일 묶음이 없다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: timed(),
      settings: {'simpleList': true},
    );
    await openSheet(tester);
    await tapName(tester, '반복 없음');
    expect(semantics('매년 (11월 12일)'), findsOneWidget);
    for (final name in ['매주 평일 (월요일 - 금요일)', '공식 근무일', '매주 주말', '공식 휴일']) {
      expect(semantics(name), findsNothing, reason: name);
    }
    expect(semantics('사용자 설정'), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.9.3 A12·Q210 「매주」는 반복 열만 쓰고, 다시 열면 「매주」에 체크다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await openSheet(tester);
    await tapName(tester, '반복 없음');
    expect(semantics('매주 평일 (월요일 - 금요일)'), findsOneWidget);
    await tapName(tester, '매주 (목)');
    await tapName(tester, '저장');

    expect(lastChanges(bed), {
      'repeat_rule',
      'repeat_basis',
      'repeat_first_date',
      'next_occurrence_at',
    });
    expect(server(bed)['repeat_rule'], 'RRULE:FREQ=WEEKLY;BYDAY=TH');
    expect(server(bed)['repeat_basis'], 'preset');

    await openSheet(tester);
    await tapName(tester, '반복 매주 (목)');
    expectChecked(tester, '매주 (목)');
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.6 A9 날짜 없는 할 일에 「매일」을 정하면 오늘 종일이 된다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await openSheet(tester);
    await tapName(tester, '반복 없음');
    await tapName(tester, '매일');
    await tapName(tester, '저장');
    expect(server(bed)['start_local'], '2026-11-10T00:00');
    expect(server(bed)['is_all_day'], true);
    expect(server(bed)['repeat_rule'], 'RRULE:FREQ=DAILY');
    expect(server(bed)['repeat_basis'], 'preset');
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.9.2 A15 사용자 설정(2주마다 월·수)이 저장되고 다시 열면 체크다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await openSheet(tester);
    await tapName(tester, '반복 없음');
    await tapName(tester, '사용자 설정');
    await turn(tester, rs.intervalWheelName, 1);
    await tapName(tester, '월요일');
    await tapName(tester, '수요일');
    await tapName(tester, '목요일');
    await tapName(tester, '저장'); // 사용자 설정 화면
    await tapName(tester, '저장'); // 시트

    expect(
      server(bed)['repeat_rule'],
      'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE',
    );
    expect(server(bed)['repeat_basis'], 'due');

    final calls = bed.harness.remote.updateCalls.length;
    await openSheet(tester);
    await tapOn(tester, semanticsStarting('반복 2주마다'));
    expectChecked(tester, '사용자 설정');
    await tapName(tester, '사용자 설정');
    await tapName(tester, '저장');
    await tapName(tester, '저장');
    expect(bed.harness.remote.updateCalls.length, calls);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets(
    '§5.9.5 A16 완료일 기준은 completion, 특정 날짜는 dates 로 저장하고 다 지우면 반복 없음',
    (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester, fields: timed());

      Future<void> custom(String row, String type) async {
        await openSheet(tester);
        await tapOn(tester, semanticsStarting(row));
        await tapName(tester, '사용자 설정');
        await tapOn(tester, semanticsStarting('${rs.repeatTypeLabel} '));
        await tapOn(tester, find.text(type).last);
      }

      await custom('반복 없음', '완료 날짜별로 정렬하기');
      await tapName(tester, '저장');
      await tapName(tester, '저장');
      expect(server(bed)['repeat_basis'], 'completion');
      expect(server(bed)['repeat_rule'], startsWith('RRULE:FREQ=WEEKLY'));

      await custom('반복 완료 후', '특정 날짜별로 선택하여 검색하기');
      await tapName(tester, '11월 20일');
      await tapName(tester, '저장');
      await tapName(tester, '저장');
      expect(server(bed)['repeat_basis'], 'dates');
      expect(
        server(bed)['repeat_rule'],
        'ERULE:NAME=CUSTOM;BYDATE=20261112,20261120',
      );
      expect(server(bed)['start_local'], '2026-11-12T09:00:00');

      await custom('반복 2일이', '특정 날짜별로 선택하여 검색하기');
      await tapName(tester, '11월 12일');
      await tapName(tester, '11월 20일');
      await tapName(tester, '저장');
      await tapName(tester, '저장');
      expect(server(bed)['repeat_rule'], isNull);
      expect(server(bed)['repeat_basis'], isNull);
      expect(server(bed)['start_local'], '2026-11-12T09:00:00');
      await closeApp(tester, bed);
      handle.dispose();
    },
  );

  testWidgets('§5.9.3 A17·Q210 종료는 규칙만 바꿔 쓰고, ✕ 로 끝 없음이 된다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await openSheet(tester);
    await tapName(tester, '반복 없음');
    await tapName(tester, '매일');
    await tapName(tester, '저장');

    await openSheet(tester);
    await tapName(tester, '반복 종료 없음');
    await tapName(tester, rs.endByCountTab);
    await turn(tester, rs.countWheelName, 3);
    await tapOn(tester, find.text('확인'));
    await tapName(tester, '저장');
    expect(lastChanges(bed), {'repeat_rule'});
    expect(server(bed)['repeat_rule'], 'RRULE:FREQ=DAILY;COUNT=5');

    await openSheet(tester);
    await tapName(tester, '반복 종료 5회 후 종료');
    await tapName(tester, rs.endByDateTab);
    await tapOn(tester, semantics('11월 25일').last); // 뒤의 시트 달력에도 같은 날이 있다
    await tapOn(tester, find.text('확인'));
    await tapName(tester, '저장');
    expect(server(bed)['repeat_rule'], 'RRULE:FREQ=DAILY;UNTIL=20261125');

    await openSheet(tester);
    await tapName(tester, '반복 종료 지우기');
    await tapName(tester, '저장');
    expect(server(bed)['repeat_rule'], 'RRULE:FREQ=DAILY');
    expect(lastChanges(bed), contains('repeat_rule'));
    expect(lastChanges(bed), isNot(contains('start_local')));
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.9.3 Q214 규칙에 없는 시작일(토)의 3회는 월·화까지만 옅게 보인다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: {
        ...repeating('RRULE:FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR;COUNT=3'),
        'start_local': '2026-11-14T09:00:00',
        'due_local': '2026-11-14T11:00:00',
        'repeat_first_date': '2026-11-14T09:00:00',
      },
    );
    await openSheet(tester);
    expect(semantics('11월 16일, 반복 예정'), findsOneWidget);
    expect(semantics('11월 17일, 반복 예정'), findsOneWidget);
    expect(semantics('11월 18일, 반복 예정'), findsNothing);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.9.2 Q214 프리셋에서 사용자 설정을 열고 그대로 ✓ 하면 preset 이 남고 아무것도 안 쓴다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: repeating('RRULE:FREQ=WEEKLY;BYDAY=TH'),
    );
    await openSheet(tester);
    await tapName(tester, '반복 매주 (목)');
    await tapName(tester, '사용자 설정');
    await tapName(tester, '저장');
    await tapName(tester, '저장');
    expect(bed.harness.remote.updateCalls, isEmpty);
    expect(server(bed)['repeat_basis'], 'preset');
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.9.3 Q214 시트에서 종료일 뒤의 날로 옮기면 종료일이 그 날이 된다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: repeating('RRULE:FREQ=DAILY;UNTIL=20261113'),
    );
    await openSheet(tester);
    await tapName(tester, '11월 20일');
    await tapName(tester, '저장');
    expect(server(bed)['start_local'], '2026-11-20T09:00');
    expect(server(bed)['repeat_rule'], 'RRULE:FREQ=DAILY;UNTIL=20261120');
    expect(lastChanges(bed), isNot(contains('repeat_basis')));
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.9.4·A19 Q214 빠른 지정 「다음 월요일」도 종료일·요일을 새 날에 맞춘다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openDetailApp(
      tester,
      seed: (bed) {
        bed.readTimeZoneName = () async => 'Asia/Seoul';
        bed.harness.remote
            .serverTaskById('t1')!
            .addAll(repeating('RRULE:FREQ=WEEKLY;BYDAY=TH;UNTIL=20261113'));
      },
    );
    await tester.drag(find.text('장보기'), const Offset(-200, 0));
    await settle(tester);
    await tapName(tester, '장보기 날짜');
    await tapName(tester, '다음 월요일');
    expect(server(bed)['start_local'], '2026-11-16T09:00');
    expect(
      server(bed)['repeat_rule'],
      'RRULE:FREQ=WEEKLY;BYDAY=MO;UNTIL=20261116',
    );
    expect(lastChanges(bed), isNot(contains('repeat_basis')));
    await closeApp(tester, bed);
    handle.dispose();
  });

  for (final (minutes, expected) in [(330, '23:55'), (357, '23:59')]) {
    testWidgets('§4.5 Q214 밤 11시대에 「시간」의 처음 값은 $expected', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester);
      bed.harness.clock.advance(Duration(minutes: minutes));
      await openSheet(tester);
      await tapName(tester, '시간 없음');
      await tapOn(tester, find.text('확인'));
      await tapName(tester, '저장');
      expect(server(bed)['start_local'], '2026-11-10T$expected');
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  testWidgets('00 §8.3 오프라인에서 정한 반복이 서버 값으로 돌아가면 상세에 안내가 보인다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    bed.harness.remote.rejectUpdateFor['t1'] = const RemoteException.network();
    await openSheet(tester);
    await tapName(tester, '반복 없음');
    await tapName(tester, '매일');
    await tapName(tester, '저장');

    // 프리셋 목록이 시트 위에 떠 있는 동안 다른 기기의 값과 부딪힌다. 목록을 닫으면 시트 위에 안내가 있다.
    await openSheet(tester);
    await tapName(tester, '반복 매일');
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = server(bed);
    row
      ..['start_local'] = '2026-11-13T09:00:00'
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    bed.harness.remote.rejectUpdateFor.clear();
    bed.harness.clock.advance(const Duration(minutes: 5));
    unawaited(bed.harness.engine.flush(force: true));
    await settle(tester);
    await tapOn(tester, find.text('취소'));

    expect(server(bed)['repeat_rule'], isNull);
    expect(server(bed)['start_local'], '2026-11-13T09:00:00');
    expect(
      find
          .descendant(
            of: find.byType(DateSheet),
            matching: find.text('다른 기기에서 바뀜'),
          )
          .hitTestable(),
      findsOneWidget,
    );
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('00 §8.3 시트를 연 사이 다른 기기가 반복을 바꾸면 ✓ 는 덮지 않고 안내한다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await openSheet(tester);
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = server(bed);
    row
      ..addAll(repeating('RRULE:FREQ=DAILY'))
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester);
    await tapName(tester, '반복 없음');
    await tapName(tester, '매주 (목)');
    await tapName(tester, '저장');

    expect(bed.harness.remote.updateCalls, isEmpty);
    expect(server(bed)['repeat_rule'], 'RRULE:FREQ=DAILY');
    expect(find.text('다른 기기에서 바뀜').hitTestable(), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });
}
