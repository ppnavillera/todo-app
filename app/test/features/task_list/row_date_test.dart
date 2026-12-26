import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';
import 'package:todo_app/features/task_list/list_body.dart';
import 'package:todo_app/features/task_list/row_date_action.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 목록 행의 「날짜」 → 빠른 지정 팝업 → 저장 (5A 계약 A3~A9·A11·A20b·바, spec §2 S9·§5.6).
/// 시계는 2026-11-10(화), 기기 시간대는 서울.
void main() {
  const changedElsewhere = '다른 기기에서 바뀜';
  const six = ['오늘', '내일', '다음 월요일', '날짜 선택', '반복 건너뛰기', '삭제'];
  const toAdvanced = '고급 모드로 전환하기';
  const toBasic = '기본 모드로 전환하기';

  Future<AppTestBed> openApp(
    WidgetTester tester, {
    Map<String, Object?> fields = const {},
    Map<String, Object?>? settings,
    Size size = const Size(500, 900),
  }) => openMenuApp(
    tester,
    size: size,
    seed: (bed) {
      bed.readTimeZoneName = () async => 'Asia/Seoul';
      bed.harness.remote.addTask({
        ...taskIn('t1', SyncHarness.inboxId, title: '장보기', sortOrder: 1),
        ...fields,
      });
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

  Future<void> swipe(WidgetTester tester, {double dx = -200}) async {
    await tester.drag(find.text('장보기'), Offset(dx, 0));
    await settle(tester);
  }

  Future<void> openPopup(WidgetTester tester) async {
    await swipe(tester);
    await tapName(tester, '장보기 날짜');
    expect(find.byType(Dialog), findsOneWidget);
  }

  Map<String, Object?> server(AppTestBed bed) =>
      bed.harness.remote.serverTaskById('t1')!;

  Future<void> otherDevice(
    WidgetTester tester,
    AppTestBed bed,
    Map<String, Object?> fields, {
    bool pull = true,
    String table = 'tasks',
    String id = 't1',
  }) async {
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = bed.harness.remote.tables[table]!.firstWhere(
      (r) => r['id'] == id,
    );
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
    if (pull) {
      await tester.runAsync(bed.harness.engine.pull);
      await settle(tester);
    }
  }

  void expectNoticeVisible(Finder of) => expect(
    find
        .descendant(of: of, matching: find.text(changedElsewhere))
        .hitTestable(),
    findsOneWidget,
  );

  testWidgets('§2 S9 A3 왼쪽으로 밀면 「{제목} 날짜」 단추가 남고, 누르면 채운 6칸과 전환 단추가 보인다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    expect(semantics('장보기 날짜'), findsNothing);
    await openPopup(tester);
    for (final name in [...six, toAdvanced]) {
      expect(semantics(name), findsOneWidget, reason: name);
    }
    expect(find.textContaining('길게 누르십시오'), findsNothing);
    for (final name in ['반복 건너뛰기', '삭제']) {
      expect(
        tester.getSemantics(semantics(name)),
        isSemantics(hasEnabledState: true, isEnabled: false),
      );
      await tapName(tester, name);
      expect(find.byType(Dialog), findsOneWidget);
    }
    expect(bed.harness.remote.updateCalls, isEmpty);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§2 S9 조금 밀면 돌아오고, 남은 단추는 오른쪽으로 밀거나 밖을 누르면 닫힌다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await swipe(tester, dx: -(rowDateActionWidth * 0.3 + kTouchSlop));
    await tester.pump(const Duration(seconds: 1));
    expect(semantics('장보기 날짜'), findsNothing);
    await swipe(tester);
    expect(semantics('장보기 날짜'), findsOneWidget);
    await swipe(tester, dx: 200);
    expect(semantics('장보기 날짜'), findsNothing);
    await swipe(tester);
    await tester.tapAt(const Offset(250, 600));
    await settle(tester);
    expect(semantics('장보기 날짜'), findsNothing);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§2 S9 마우스를 올리면 같은 단추가 보이고, 삭제 단추는 그 자리에 남는다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, size: const Size(1000, 900));
    final delete = tester.getCenter(semantics('장보기 삭제'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('장보기')));
    await settle(tester);
    expect(semantics('장보기 날짜'), findsOneWidget);
    expect(tester.getCenter(semantics('장보기 삭제')), delete);
    expect(semantics('장보기 삭제').hitTestable(), findsOneWidget);
    await mouse.moveTo(const Offset(600, 700));
    await settle(tester);
    expect(semantics('장보기 날짜'), findsNothing);
    await mouse.removePointer();
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.6 A4·Q210 「내일」은 창을 닫고 바꾼 열만 저장한다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await openPopup(tester);
    await tapName(tester, '내일');
    expect(find.byType(Dialog), findsNothing);
    expect(bed.harness.remote.updateCalls.single.changes, {
      'start_local': '2026-11-11T00:00',
      'is_all_day': true,
      'time_zone': 'Asia/Seoul',
    });
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.6 A5 「다음 월요일」은 시각과 길이를 유지한다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await openPopup(tester);
    await tapName(tester, '다음 월요일');
    expect(bed.harness.remote.updateCalls.single.changes, {
      'start_local': '2026-11-16T09:00',
      'due_local': '2026-11-16T11:00',
    });
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.9.4 프리셋 매주 화 할 일을 「내일」로 옮기면 규칙도 수요일이 된다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: {
        'start_local': '2026-11-10T00:00:00',
        'is_all_day': true,
        'time_zone': 'Asia/Seoul',
        'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=TU',
        'repeat_basis': 'preset',
        'repeat_first_date': '2026-11-10T00:00:00',
      },
    );
    await openPopup(tester);
    await tapName(tester, '내일');
    final changes = bed.harness.remote.updateCalls.single.changes;
    expect(changes['repeat_rule'], contains('BYDAY=WE'));
    expect(changes['start_local'], '2026-11-11T00:00');
    expect(changes.containsKey('repeat_basis'), isFalse);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.6 A9 「삭제」는 시작·마감·알림을 지운다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: {
        ...timed(),
        'reminders': ['TRIGGER:-PT5M'],
      },
    );
    await openPopup(tester);
    await tapName(tester, '삭제');
    expect(server(bed)['start_local'], isNull);
    expect(server(bed)['due_local'], isNull);
    expect(server(bed)['reminders'], isEmpty);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.6 A9 「날짜 선택」은 그 날짜의 달력 시트를 열고 ✓ 한 값을 저장한다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await openPopup(tester);
    await tapName(tester, '날짜 선택');
    expect(find.byType(DateSheet), findsOneWidget);
    expect(
      tester.getSemantics(
        find.descendant(
          of: find.byType(DateSheet),
          matching: semantics('11월 12일'),
        ),
      ),
      isSemantics(isSelected: true),
    );
    await tapName(tester, '11월 13일');
    await tapName(tester, '저장');
    expect(bed.harness.remote.updateCalls.single.changes, {
      'start_local': '2026-11-13T09:00',
      'due_local': '2026-11-13T11:00',
    });
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§2 S9-2 A6 전환 단추는 모드를 저장하고 팝업을 닫지 않는다. 다시 열면 그 모드다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      settings: {
        'quickDate': {'mode': 'basic', 'x': 1},
        'showCompleted': true,
      },
    );
    Map<Object?, Object?> data() =>
        bed.harness.remote.tables['user_settings']!.single['data']! as Map;

    await openPopup(tester);
    await tapName(tester, toAdvanced);
    expect(find.byType(Dialog), findsOneWidget);
    expect(semantics('+60분'), findsOneWidget);
    expect(data()['quickDate'], {'mode': 'advanced', 'x': 1});
    expect(data()['showCompleted'], true);

    await tester.tap(semantics('+60분'), buttons: kSecondaryButton);
    await settle(tester);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(DateSheet), findsNothing);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§2 S9-2 A6 저장된 고급 모드로 열리고, 기본으로 돌아온다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      settings: {
        'quickDate': {'mode': 'advanced'},
      },
    );
    await openPopup(tester);
    expect(semantics(toBasic), findsOneWidget);
    expect(semantics('내일'), findsNothing);
    await tapName(tester, toBasic);
    expect(semantics('내일'), findsOneWidget);
    expect(
      (bed.harness.remote.tables['user_settings']!.single['data']!
          as Map)['quickDate'],
      {'mode': 'basic'},
    );
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.6 A7 고급의 시각 칸은 설정한 오후 시각을 쓴다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: timed(),
      settings: {
        'quickDate': {'mode': 'advanced'},
        'smartTimes': {'afternoon': '14:30'},
      },
    );
    await openPopup(tester);
    await tapName(tester, '14:30');
    expect(server(bed)['start_local'], '2026-11-12T14:30');
    expect(server(bed)['due_local'], '2026-11-12T16:30');
    await closeApp(tester, bed);
    handle.dispose();
  });

  for (final (name, table, id, fields, text) in [
    (
      '보관된 목록',
      'lists',
      SyncHarness.inboxId,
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
    testWidgets('§5.1 팝업이 열린 사이 $name 이 되면 저장하지 않고 거절 안내를 보인다', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester);
      await openPopup(tester);
      await otherDevice(tester, bed, fields, table: table, id: id);
      await tapName(tester, '내일');
      expect(bed.harness.remote.updateCalls, isEmpty);
      expect(find.text(text), findsOneWidget);
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  testWidgets('00 §8.3 A20b 팝업을 연 사이 다른 기기가 날짜를 바꾸면 덮지 않고 목록에 안내한다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await openPopup(tester);
    await otherDevice(tester, bed, {'due_local': '2026-11-12T12:00:00'});
    await tapName(tester, '내일');
    expect(bed.harness.remote.updateCalls, isEmpty);
    expect(server(bed)['start_local'], '2026-11-12T09:00:00');
    expectNoticeVisible(find.byType(Scaffold));
    await closeApp(tester, bed);
    handle.dispose();
  });

  for (final (name, open, popup) in [
    ('빠른 지정 팝업', null, Dialog),
    ('「날짜 선택」의 달력 시트', '날짜 선택', DateSheet),
  ]) {
    testWidgets('00 §8.3 A20b $name: 열려 있는 동안 서버 값으로 돌아가면 그 위에 안내가 보인다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester, fields: timed());
      bed.harness.remote.rejectUpdateFor['t1'] =
          const RemoteException.network();
      await openPopup(tester);
      await tapName(tester, '내일');
      await openPopup(tester);
      if (open != null) {
        await tapName(tester, open);
      }
      await otherDevice(tester, bed, {
        'due_local': '2026-11-12T12:00:00',
      }, pull: false);

      bed.harness.remote.rejectUpdateFor.clear();
      bed.harness.clock.advance(const Duration(minutes: 5));
      unawaited(bed.harness.engine.flush(force: true));
      await settle(tester);

      expectNoticeVisible(find.byType(popup));
      expect(server(bed)['start_local'], '2026-11-12T09:00:00');
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  testWidgets('§5.6 A11 팝업이 열린 채 폭이 바뀌어도 열려 있고 같은 할 일에 저장된다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, size: const Size(800, 900));
    await openPopup(tester);
    final list = tester.state(find.byType(TaskListBody));
    tester.view.physicalSize = const Size(500, 900);
    await settle(tester);
    expect(tester.state(find.byType(TaskListBody)), isNot(same(list)));
    expect(find.byType(Dialog), findsOneWidget);
    await tapName(tester, '날짜 선택');
    await tapName(tester, '11월 13일');
    await tapName(tester, '저장');
    expect(server(bed)['start_local'], '2026-11-13T00:00');
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('00 §8.3 빠른 지정 팝업이 열린 사이 할 일이 영구 삭제되면 삭제 안내를 보인다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: timed());
    await openPopup(tester);
    await tester.runAsync(() => bed.harness.store.deleteRow('tasks', 't1'));
    await settle(tester);
    await tapName(tester, '내일');
    expect(find.text('삭제된 할 일이라 저장하지 못했습니다.').hitTestable(), findsOneWidget);
    expect(find.text('저장하지 못했습니다'), findsNothing);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10 A47 빠른 지정 「오늘」은 시각 없는 할 일에 알림을 붙이지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester);
    await openPopup(tester);
    await tapName(tester, '오늘');

    expect(server(bed)['start_local'], '2026-11-10T00:00');
    expect(server(bed)['reminders'] ?? const [], isEmpty);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.10 A47 빠른 지정 「삭제」(날짜 지우기)는 알림도 지운다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: {
        ...timed(),
        'reminders': ['TRIGGER:-PT5M'],
      },
    );
    await openPopup(tester);
    await tapName(tester, '삭제');

    expect(server(bed)['start_local'], isNull);
    expect(server(bed)['reminders'], isEmpty);
    await closeApp(tester, bed);
    handle.dispose();
  });
}
