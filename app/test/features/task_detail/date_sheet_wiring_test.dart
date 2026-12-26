import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_engine.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 상세 날짜 줄 → 달력 시트 → 저장 (5A 계약 A11·A20b·A42·A48·A49, spec §5.6, 00 §8.3).
void main() {
  const changedElsewhere = '다른 기기에서 바뀜';
  const taskGone = '삭제된 할 일이라 저장하지 못했습니다.';

  /// `t1` 「장보기」에 [fields] 를 덮어 둔 앱. 시계는 2026-11-10, 기기 시간대는 서울.
  Future<AppTestBed> openApp(
    WidgetTester tester, {
    Map<String, Object?> fields = const {},
    Size size = const Size(500, 900),
    String plan = 'free',
  }) async {
    final bed = await openDetailApp(
      tester,
      size: size,
      seed: (bed) {
        bed.readTimeZoneName = () async => 'Asia/Seoul';
        bed.harness.remote.serverTaskById('t1')!.addAll(fields);
        bed.harness.remote.tables['entitlements']!.add(
          tableRow(
            'entitlements',
            'e1',
            changedAt: '2026-11-10T08:00:07.000000+00:00',
            extra: {'plan': plan},
          ),
        );
      },
    );
    await openRow(tester, '장보기');
    return bed;
  }

  Map<String, Object?> timed() => {
    'start_local': '2026-11-12T09:00:00',
    'due_local': '2026-11-12T11:00:00',
    'is_all_day': false,
    'time_zone': 'Asia/Seoul',
  };

  Future<void> tapName(WidgetTester tester, String label) async {
    final finder = semantics(label);
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Map<String, Object?> server(AppTestBed bed) =>
      bed.harness.remote.serverTaskById('t1')!;

  Future<void> otherDevice(
    WidgetTester tester,
    AppTestBed bed,
    Map<String, Object?> fields, {
    bool pull = true,
  }) async {
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = server(bed);
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    if (pull) {
      await tester.runAsync(bed.harness.engine.pull);
      await settle(tester);
    }
  }

  /// 연결이 돌아와 쌓인 것을 보낸다.
  Future<void> reconnect(WidgetTester tester, AppTestBed bed) async {
    unawaited(bed.harness.engine.flush(force: true));
    await settle(tester);
  }

  /// 안내가 [of] 안에서 실제로 눈에 보인다(가려지지 않았다).
  void expectNoticeVisible(Type of) {
    expect(
      find
          .descendant(
            of: find.byType(of),
            matching: find.text(changedElsewhere),
          )
          .hitTestable(),
      findsOneWidget,
    );
  }

  testWidgets('§5.6 A42 날짜 줄(「날짜 및 주의사항」)은 단추이고 달력 시트를 연다. ✕ 는 아무것도 안 바꾼다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    final version = server(bed)['version'];
    expect(
      tester.getSemantics(semantics('날짜 및 주의사항')),
      isSemantics(isButton: true),
    );
    await tapName(tester, '날짜 및 주의사항');
    expect(find.byType(DateSheet), findsOneWidget);
    expect(semantics('날짜'), findsOneWidget);
    expect(semantics('지속 시간'), findsOneWidget);
    expect(semantics('날짜 삭제'), findsNothing);

    await tapName(tester, '닫기');
    expect(find.byType(DateSheet), findsNothing);
    expect(server(bed)['version'], version);
    expect(bed.harness.remote.updateCalls, isEmpty);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.6 A42 날짜 없는 할 일에서 그대로 ✓ 면 오늘 종일이고, 줄 이름이 「날짜 {글자}」가 된다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await tapName(tester, '날짜 및 주의사항');
    await tapName(tester, '저장');

    expect(bed.harness.remote.updateCalls.single.changes, {
      'start_local': '2026-11-10T00:00',
      'is_all_day': true,
      'time_zone': 'Asia/Seoul',
    });
    expect(semantics('날짜 오늘, 11월 10일'), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('Q210·00 §8.3 날을 고르면 바꾼 열만 쓰고, 안 바꾸고 ✓ 면 아무것도 안 쓴다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '저장');
    expect(bed.harness.remote.updateCalls, isEmpty);

    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '11월 13일');
    await tapName(tester, '저장');
    expect(bed.harness.remote.updateCalls.single.changes, {
      'start_local': '2026-11-13T09:00',
      'due_local': '2026-11-13T11:00',
    });
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.6 A9 「날짜 삭제」는 시작·마감을 지운다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '날짜 삭제');
    expect(server(bed)['start_local'], isNull);
    expect(server(bed)['due_local'], isNull);
    expect(semantics('날짜 및 주의사항'), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  for (final (name, table, id, fields, text) in [
    (
      '보관된 목록',
      'lists',
      'list-inbox',
      {'is_closed': true},
      '보관된 목록의 작업은 편집할 수 없습니다.',
    ),
    (
      '휴지통',
      'tasks',
      't1',
      {'deleted_at': '2026-11-10T09:30:00.000000+00:00'},
      '휴지통의 작업은 편집할 수 없습니다.',
    ),
  ]) {
    testWidgets('§5.1 $name 의 할 일은 날짜 줄을 눌러도 시트 대신 거절 안내이고 version 이 그대로다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester);
      final row = bed.harness.remote.tables[table]!.firstWhere(
        (r) => r['id'] == id,
      );
      row
        ..addAll(fields)
        ..['version'] = (row['version']! as int) + 1
        ..['changed_at'] = bed.harness.remote.nowText;
      await tester.runAsync(bed.harness.engine.pull);
      await settle(tester);
      final version = server(bed)['version'];

      await tapName(tester, '날짜 및 주의사항');

      expect(find.byType(DateSheet), findsNothing);
      expect(
        find.descendant(
          of: find.byType(TaskDetailView),
          matching: find.text(text),
        ),
        findsOneWidget,
      );
      expect(server(bed)['version'], version);
      expect(bed.harness.remote.updateCalls, isEmpty);
      await tester.pump(const Duration(seconds: 6));
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  for (final (frame, size) in [
    ('아래 시트', const Size(500, 900)),
    ('가운데 팝업', const Size(800, 900)),
  ]) {
    testWidgets(
      '00 §8.3 A20b $frame: 시트를 연 사이 다른 기기가 일정을 바꾸면 ✓ 는 덮지 않고, 상세 위에 안내가 보인다',
      (tester) async {
        final handle = tester.ensureSemantics();
        final bed = await openApp(tester, fields: timed(), size: size);
        await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
        await otherDevice(tester, bed, {'due_local': '2026-11-12T12:00:00'});
        await tapName(tester, '11월 13일');
        await tapName(tester, '저장');

        expect(find.byType(DateSheet), findsNothing);
        expect(server(bed)['start_local'], '2026-11-12T09:00:00');
        expect(bed.harness.remote.updateCalls, isEmpty);
        expectNoticeVisible(TaskDetailView);
        await closeApp(tester, bed);
        handle.dispose();
      },
    );

    testWidgets(
      '00 §8.3 A20b $frame: 오프라인에서 바꾼 날짜가 서버 값으로 돌아가면 열려 있는 상세에 안내가 보인다',
      (tester) async {
        final handle = tester.ensureSemantics();
        final bed = await openApp(tester, fields: timed(), size: size);
        bed.harness.remote.rejectUpdateFor['t1'] =
            const RemoteException.network();
        await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
        await tapName(tester, '11월 13일');
        await tapName(tester, '저장');
        expect(semantics('날짜 11월 13일, 오전 9:00 - 오전 11:00'), findsOneWidget);
        await otherDevice(tester, bed, {
          'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1',
          'repeat_basis': 'preset',
        }, pull: false);

        bed.harness.remote.rejectUpdateFor.clear();
        bed.harness.clock.advance(const Duration(minutes: 5));
        await reconnect(tester, bed);

        expect(server(bed)['start_local'], '2026-11-12T09:00:00');
        expect(semantics('날짜 11월 12일, 오전 9:00 - 오전 11:00 매일'), findsOneWidget);
        expectNoticeVisible(TaskDetailView);
        await closeApp(tester, bed);
        handle.dispose();
      },
    );

    testWidgets('00 §8.3 A20b $frame: 달력 시트가 열려 있는 동안 온 안내는 시트 위에 보인다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester, fields: timed(), size: size);
      bed.harness.remote.rejectUpdateFor['t1'] =
          const RemoteException.network();
      await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
      await tapName(tester, '11월 13일');
      await tapName(tester, '저장');
      await tapName(tester, '날짜 11월 13일, 오전 9:00 - 오전 11:00');
      await otherDevice(tester, bed, {
        'due_local': '2026-11-12T12:00:00',
      }, pull: false);

      bed.harness.remote.rejectUpdateFor.clear();
      bed.harness.clock.advance(const Duration(minutes: 5));
      await reconnect(tester, bed);

      expect(find.byType(DateSheet), findsOneWidget);
      expectNoticeVisible(DateSheet);
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  testWidgets('§4.1 A48·A49 「설정 열기」로 Pro 를 켜고 돌아오면 시트가 열린 채 「지속 시간」이 풀려 있다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    bed.harness.remote.installSetPlan();
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '지속 시간');
    expect(semantics('저장'), findsNothing);

    await tapName(tester, '설정 열기');
    await tapName(tester, 'Pro 사용');
    await tapName(tester, str.a11yBack);

    expect(find.byType(DateSheet), findsOneWidget);
    expect(semantics('설정 열기'), findsNothing);
    expect(semantics('저장'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await settle(tester);
    await tapName(tester, '저장');
    expect(server(bed)['is_all_day'], true);
    expect(server(bed)['due_local'], isNull);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§4.5 A44 3월 8일~10일 종일은 마감 3월 11일 00:00 으로 저장되고 다시 열면 8일~10일이다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      plan: 'pro',
      fields: {
        'start_local': '2027-03-08T00:00:00',
        'is_all_day': true,
        'time_zone': 'Asia/Seoul',
      },
    );
    await tapName(tester, '날짜 3월 8일');
    await tapName(tester, '지속 시간');
    await tapName(tester, '끝 날짜 2027년 3월 8일 (월)');
    await tapName(tester, '3월 10일');
    await tapName(tester, '저장');
    expect(server(bed)['start_local'], '2027-03-08T00:00:00');
    expect(server(bed)['due_local'], '2027-03-11T00:00');
    expect(server(bed)['is_all_day'], true);

    // 날짜 줄은 시작과 끝을 함께 보인다.
    await tapName(tester, '날짜 3월 8일 - 3월 10일');
    await tapName(tester, '지속 시간');
    expect(semantics('시작 날짜 2027년 3월 8일 (월)'), findsOneWidget);
    expect(semantics('끝 날짜 2027년 3월 10일 (수)'), findsOneWidget);
    expect(find.text('지속 시간: 3일'), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('00 §8.3 A20b 지난 안내는 날짜를 다시 저장하면 지운다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await otherDevice(tester, bed, {'due_local': '2026-11-12T12:00:00'});
    await tapName(tester, '11월 13일');
    await tapName(tester, '저장');
    expectNoticeVisible(TaskDetailView);

    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오후 12:00');
    await tapName(tester, '11월 13일');
    await tapName(tester, '저장');

    expect(server(bed)['start_local'], '2026-11-13T09:00');
    expect(
      find.descendant(
        of: find.byType(TaskDetailView),
        matching: find.text(changedElsewhere),
      ),
      findsNothing,
    );
    await closeApp(tester, bed);
    handle.dispose();
  });

  for (final (frame, size) in [
    ('아래 시트', const Size(500, 900)),
    ('가운데 팝업', const Size(800, 900)),
    ('오른쪽 패널', const Size(1400, 900)),
  ]) {
    testWidgets(
      '00 §8.3 $frame: 날짜 시트가 열린 사이 할 일이 영구 삭제되면 상세가 남지 않고 목록에 안내한다',
      (tester) async {
        final handle = tester.ensureSemantics();
        final bed = await openApp(tester, fields: timed(), size: size);
        await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
        await tapName(tester, '11월 13일');
        await tester.runAsync(() => bed.harness.store.deleteRow('tasks', 't1'));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);

        expect(find.byType(TaskDetailView), findsNothing);
        // 패널은 시트를 남긴다: 저장을 누르면 그때 안내한다. 시트·팝업 위의 시트는 상세와 함께 닫는다.
        if (find.byType(DateSheet).evaluate().isNotEmpty) {
          expect(frame, '오른쪽 패널');
          await tapName(tester, '저장');
        } else {
          expect(frame, isNot('오른쪽 패널'));
        }
        expect(find.byType(DateSheet), findsNothing);
        expect(find.text(taskGone), findsOneWidget);
        expect(find.text(taskGone).hitTestable(), findsOneWidget);
        expect(find.text('저장하지 못했습니다'), findsNothing);
        expect(bed.harness.remote.updateCalls, isEmpty);
        await closeApp(tester, bed);
        handle.dispose();
      },
    );
  }

  testWidgets('00 §8.3 ✓ 를 누른 순간 할 일이 영구 삭제되면 목록에 안내한다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '11월 13일');
    await tester.runAsync(() => bed.harness.store.deleteRow('tasks', 't1'));
    await tester.tap(semantics('저장')); // 화면이 다시 그려지기 전
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);

    expect(find.byType(TaskDetailView), findsNothing);
    expect(find.text(taskGone), findsOneWidget);
    expect(find.text(taskGone).hitTestable(), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  for (final (frame, size) in [
    ('아래 시트', const Size(500, 900)),
    ('가운데 팝업', const Size(800, 900)),
    ('오른쪽 패널', const Size(1400, 900)),
  ]) {
    testWidgets('00 §8.3 $frame: 하위의 날짜 시트가 열린 사이 하위가 영구 삭제되면 한 곳에만 안내한다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openDetailApp(
        tester,
        size: size,
        seed: (bed) {
          bed.readTimeZoneName = () async => 'Asia/Seoul';
          bed.harness.remote.addTask({
            ...taskIn('c1', SyncHarness.inboxId, title: '조사', parentId: 't1'),
            ...timed(),
          });
        },
      );
      await openRow(tester, '장보기');
      await tapName(tester, '하위 조사 열기');
      await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
      await tapName(tester, '11월 13일');
      await tester.runAsync(() => bed.harness.store.deleteRow('tasks', 'c1'));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      await tapName(tester, '저장');

      expect(find.byType(TaskDetailView), findsOneWidget);
      expect(find.text(taskGone), findsOneWidget);
      expect(find.text(taskGone).hitTestable(), findsOneWidget);
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  for (final width in const [500.0, 800.0, 1400.0]) {
    testWidgets('00 §8.3 폭 $width: ✓ 를 누른 순간 하위가 삭제돼도 안내가 눈에 보인다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openDetailApp(
        tester,
        size: Size(width, 900),
        seed: (bed) {
          bed.readTimeZoneName = () async => 'Asia/Seoul';
          bed.harness.remote.addTask({
            ...taskIn('c1', SyncHarness.inboxId, title: '조사', parentId: 't1'),
            ...timed(),
          });
        },
      );
      await openRow(tester, '장보기');
      await tapName(tester, '하위 조사 열기');
      await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
      await tapName(tester, '11월 13일');
      // 화면이 알아채기 전에 ✓ 를 누른다.
      await tester.runAsync(() => bed.harness.store.deleteRow('tasks', 'c1'));
      await tester.tap(semantics('저장'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);

      expect(find.text(taskGone), findsOneWidget);
      expect(find.text(taskGone).hitTestable(), findsOneWidget);
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  for (final width in const [500.0, 800.0, 1400.0]) {
    testWidgets('00 §8.3 재22 폭 $width: ✓ 를 누른 순간 상위와 하위가 함께 삭제돼도 안내가 눈에 보인다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openDetailApp(
        tester,
        size: Size(width, 900),
        seed: (bed) {
          bed.readTimeZoneName = () async => 'Asia/Seoul';
          bed.harness.remote.addTask({
            ...taskIn('c1', SyncHarness.inboxId, title: '조사', parentId: 't1'),
            ...timed(),
          });
        },
      );
      await openRow(tester, '장보기');
      await tapName(tester, '하위 조사 열기');
      await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
      await tapName(tester, '11월 13일');
      // 화면이 알아채기 전에 ✓ 를 누른다.
      await tester.runAsync(
        () => bed.harness.store.deleteRows('tasks', ['c1', 't1']),
      );
      await tester.tap(semantics('저장'));
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);

      expect(find.text(taskGone), findsOneWidget);
      expect(find.text(taskGone).hitTestable(), findsOneWidget);
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  for (final (frame, size) in [
    ('아래 시트', const Size(500, 900)),
    ('오른쪽 패널', const Size(1400, 900)),
  ]) {
    testWidgets('00 §8.3 $frame: 다른 할 일의 삭제 안내는 이 상세에 뜨지 않는다', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester, fields: timed(), size: size);
      bed.harness.engine.noticeTaskGone('t2');
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(TaskDetailView),
          matching: find.text(taskGone),
        ),
        findsNothing,
      );
      expect(find.text(taskGone), findsOneWidget);
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  testWidgets('00 §8.3 저장할 것이 없는 메뉴만 열려 있으면 영구 삭제에 안내하지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await tapName(tester, str.a11yDetailMore);
    await tester.runAsync(() => bed.harness.store.deleteRow('tasks', 't1'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);

    expect(find.byType(TaskDetailView), findsNothing);
    expect(find.text(taskGone), findsNothing);
    expect(find.text('저장하지 못했습니다'), findsNothing);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('00 §8.3 상세를 닫는 중에 할 일이 영구 삭제돼도 뒤의 목록 화면은 남는다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    Navigator.of(tester.element(find.byType(TaskDetailView))).pop();
    await tester.pump();
    await tester.runAsync(() => bed.harness.store.deleteRow('tasks', 't1'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);

    expect(find.byType(TaskDetailView), findsNothing);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.6 A11 오른쪽 패널에서 연 시트는 폭이 줄어 패널이 사라져도 열린 채이고 ✓ 한 값이 저장된다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: timed(),
      size: const Size(1280, 900),
    );
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '11월 13일');
    tester.view.physicalSize = const Size(500, 900);
    await settle(tester);
    expect(find.byType(TaskDetailView), findsNothing);
    expect(find.byType(DateSheet), findsOneWidget);

    await tapName(tester, '저장');

    expect(server(bed)['start_local'], '2026-11-13T09:00');
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('00 §8.3 오른쪽 패널에서는 목록의 안내 줄 하나만 보인다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: timed(),
      size: const Size(1280, 900),
    );
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await otherDevice(tester, bed, {'due_local': '2026-11-12T12:00:00'});
    await tapName(tester, '11월 13일');
    await tapName(tester, '저장');

    expect(find.text(changedElsewhere).hitTestable(), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets(
    '§4.5·§5.6 A43 「시간」에서 오후 4:00 을 고르면 그날 16:00 이고 알림은 그대로, 「시간 지우기」는 종일',
    (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(
        tester,
        fields: {
          'start_local': '2026-11-12T00:00:00',
          'is_all_day': true,
          'time_zone': 'Asia/Seoul',
          'reminders': ['TRIGGER:PT0S'],
        },
      );

      /// 시계판에서 12시 방향부터 [turn] 바퀴 돌아간 숫자 자리.
      Future<void> tapDial(double turn) async {
        final center = tester.getCenter(
          find.byKey(const ValueKey('time-dial')),
        );
        final angle = turn * 2 * math.pi;
        await tester.tapAt(
          center + Offset(math.sin(angle), -math.cos(angle)) * 104,
        );
        await settle(tester);
      }

      await tapName(tester, '날짜 11월 12일');
      await tapName(tester, '시간 없음');
      await tapDial(4 / 12);
      await tapDial(0);
      await tapName(tester, '오후');
      await tester.tap(find.text('확인'));
      await settle(tester);
      await tapName(tester, '저장');

      expect(server(bed)['start_local'], '2026-11-12T16:00');
      expect(server(bed)['is_all_day'], false);
      expect(server(bed)['reminders'], ['TRIGGER:PT0S']);
      expect(bed.harness.remote.updateCalls, hasLength(1));
      expect(
        bed.harness.remote.updateCalls.single.changes.keys,
        isNot(contains('reminders')),
      );

      await tapName(tester, '날짜 11월 12일, 오후 4:00');
      await tapName(tester, '시간 지우기');
      await tapName(tester, '저장');
      expect(server(bed)['start_local'], '2026-11-12T00:00');
      expect(server(bed)['is_all_day'], true);
      await closeApp(tester, bed);
      handle.dispose();
    },
  );

  testWidgets('§5.6 A11 좁은 화면의 상세에서 연 시트는 폭이 넓어져도 열린 채이고 고르던 값이 저장된다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '11월 13일');
    for (final size in const [Size(800, 900), Size(1280, 900)]) {
      tester.view.physicalSize = size;
      await settle(tester);
      expect(find.byType(DateSheet), findsOneWidget, reason: '$size');
    }

    await tapName(tester, '저장');

    expect(server(bed)['start_local'], '2026-11-13T09:00');
    expect(server(bed)['due_local'], '2026-11-13T11:00');
    await closeApp(tester, bed);
    handle.dispose();
  });

  /// 알림 선택 창의 줄은 이름이 정확한 것을 누른다.
  Future<void> pick(WidgetTester tester, String name) => tapName(tester, name);

  testWidgets('§5.10.2 「알림」 줄에서 고르고 저장하면 저장되고, ✕ 는 지운다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '알림 없음');
    await pick(tester, '5분 일찍');
    await tester.tap(find.text('확인'));
    await settle(tester);
    expect(semantics('알림 5분 일찍'), findsOneWidget);
    expect(server(bed)['reminders'], isEmpty, reason: '✓ 전에는 저장하지 않는다');
    await tapName(tester, '저장');
    expect(server(bed)['reminders'], ['TRIGGER:-PT5M']);
    expect(bed.harness.remote.updateCalls.single.changes, {
      'reminders': ['TRIGGER:-PT5M'],
    });

    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '알림 지우기');
    await tapName(tester, '저장');
    expect(server(bed)['reminders'], isEmpty);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10 A47 날짜 없는 할 일에서 시각·알림: 알림만 고르면 오늘 종일', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await tapName(tester, '날짜 및 주의사항');
    await tapName(tester, '알림 없음');
    await pick(tester, '당일에 (09:00)');
    await tester.tap(find.text('확인'));
    await settle(tester);
    await tapName(tester, '저장');

    expect(server(bed)['start_local'], '2026-11-10T00:00');
    expect(server(bed)['is_all_day'], true);
    expect(server(bed)['reminders'], hasLength(1));
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10 A47 「시간 지우기」 는 시트의 알림 줄도 「없음」으로 만든다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: {
        ...timed(),
        'reminders': ['TRIGGER:-PT5M'],
      },
    );
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    expect(semantics('알림 5분 일찍'), findsOneWidget);
    await tapName(tester, '시간 지우기');
    expect(semantics('알림 없음'), findsOneWidget);
    await tapName(tester, '저장');
    expect(server(bed)['reminders'], isEmpty);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10.1 무료는 알림 2개까지 — 세 번째는 안내하고 고르지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: {
        ...timed(),
        'reminders': ['TRIGGER:PT0S', 'TRIGGER:-PT5M'],
      },
    );
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '알림 정각에, 5분 일찍');
    await pick(tester, '30분 일찍');
    expect(find.textContaining('알림의 개수 제한'), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10.2 새로 만든 사용자 알림은 최근 사용에 남는다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '알림 없음');
    await tapName(tester, '사용자 설정');
    await tester.tap(find.text('완료'));
    await settle(tester);
    await tester.tap(find.text('확인'));
    await settle(tester);
    await tapName(tester, '저장');

    final reminders = server(bed)['reminders']! as List;
    expect(reminders, hasLength(1));
    final rows = await tester.runAsync(
      () => bed.harness.store.allRows('user_settings'),
    );
    expect(
      ((rows!.single['data']! as Map)['recentReminders'] as Map)['timed'],
      reminders,
    );
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10 A47 「지속 시간」 탭에 시각이 보이면 알림 줄도 ✓ 뒤의 값을 보인다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, plan: 'pro');
    await tapName(tester, '날짜 및 주의사항');
    await tapName(tester, '지속 시간');
    expect(semantics('알림 없음'), findsOneWidget);
    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await settle(tester);
    expect(semantics('알림 정각에'), findsOneWidget);
    await tapName(tester, '알림 지우기');
    expect(semantics('알림 없음'), findsOneWidget);
    await tapName(tester, '저장');

    expect(server(bed)['is_all_day'], false);
    expect(server(bed)['reminders'], isEmpty);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10.1 A28 기간 할 일은 「끝날 때」를 고르면 끝 기준으로 저장한다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await tapName(tester, '날짜 11월 12일, 오전 9:00 - 오전 11:00');
    await tapName(tester, '알림 없음');
    await pick(tester, '끝날 때');
    await tester.tap(find.text('확인'));
    await settle(tester);
    await tapName(tester, '저장');

    expect(server(bed)['reminders'], ['TRIGGER;RELATED=END:PT0S']);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10.3 A50 노트의 ⏰ 는 달력 시트를 열고, 알림을 고르면 날짜와 함께 저장한다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: {'kind': 'note'});
    await tapName(tester, '알림');
    expect(find.byType(DateSheet), findsOneWidget);
    await tapName(tester, '알림 없음');
    await pick(tester, '당일에 (09:00)');
    await tester.tap(find.text('확인'));
    await settle(tester);
    await tapName(tester, '저장');

    expect(server(bed)['start_local'], '2026-11-10T00:00');
    expect(server(bed)['reminders'], hasLength(1));
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10 할 일 상세에는 ⏰ 단추가 없고, 알림이 있으면 날짜 줄과 목록 줄에 보인다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      size: const Size(1400, 900),
      fields: {
        ...timed(),
        'reminders': ['TRIGGER:PT0S'],
      },
    );

    expect(semantics('알림'), findsNothing);
    expect(find.byKey(const Key('detail-alarm')), findsOneWidget);
    expect(find.byKey(const Key('row-alarm-t1')), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10 지난 알림만 남으면 날짜 줄과 목록 줄의 ⏰ 가 없다 (원본 `46`·`34`, 상세는 [추정])', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      size: const Size(1400, 900),
      fields: {
        ...timed(),
        'start_local': '2026-11-09T09:00:00',
        'due_local': '2026-11-09T11:00:00',
        'reminders': ['TRIGGER:PT0S'],
      },
    );

    expect(find.byKey(const Key('detail-alarm')), findsNothing);
    expect(find.byKey(const Key('row-alarm-t1')), findsNothing);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10.5 반복 알림은 시작이 지났어도 다음 회차가 있으면 ⏰ 가 있다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      size: const Size(1400, 900),
      fields: {
        ...timed(),
        'start_local': '2026-11-09T09:00:00',
        'due_local': '2026-11-09T11:00:00',
        'repeat_rule': 'RRULE:FREQ=DAILY;INTERVAL=1',
        'repeat_basis': 'preset',
        'reminders': ['TRIGGER:PT0S'],
      },
    );

    expect(find.byKey(const Key('detail-alarm')), findsOneWidget);
    expect(find.byKey(const Key('row-alarm-t1')), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });
}
