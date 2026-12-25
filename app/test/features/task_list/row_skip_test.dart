import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 목록 행의 「날짜」 → 빠른 지정 팝업의 「반복 건너뛰기」와 날짜를 옮길 때의 규칙 다시 만들기
/// (5A 계약 A18·A18b·A18c·A19·A20, 판정 기준 보충 나·다, spec §5.9.3·§5.9.4·§5.9.8, 00 §8.3).
/// 시계는 2026-11-10(화), 기기 시간대는 서울.
void main() {
  const changedElsewhere = '다른 기기에서 바뀜';
  const skipCell = '반복 건너뛰기';
  var offline = false;

  Future<AppTestBed> openApp(
    WidgetTester tester, {
    required Map<String, Object?> fields,
    List<Map<String, Object?>> items = const [],
  }) => openMenuApp(
    tester,
    size: const Size(500, 900),
    seed: (bed) {
      offline = false;
      bed.readTimeZoneName = () async => 'Asia/Seoul';
      final remote = bed.harness.remote;
      remote.installRepeatScope();
      final repeatScope = remote.rpcHandlers['apply_repeat_scope']!;
      remote.rpcHandlers['apply_repeat_scope'] = (args) {
        if (offline) {
          throw const RemoteException.network();
        }
        return repeatScope(args);
      };
      remote.addTask({
        ...taskIn('t1', SyncHarness.inboxId, title: '장보기', sortOrder: 1),
        'kind': items.isEmpty ? 'text' : 'checklist',
        'progress': 0,
        ...fields,
      });
      for (final (i, item) in items.indexed) {
        remote.tables['checklist_items']!.add(
          tableRow(
            'checklist_items',
            item['id']! as String,
            changedAt: '2026-11-10T08:00:05.000000+00:00',
            extra: {
              'task_id': 't1',
              'title': '항목 ${i + 1}',
              'sort_order': i,
              'is_checked': false,
              'completed_at': null,
              'is_all_day': false,
              'start_local': null,
              'deleted_at': null,
              ...item,
            },
          ),
        );
      }
    },
  );

  Map<String, Object?> schedule({
    String start = '2027-03-08T09:00:00',
    String? due = '2027-03-08T11:00:00',
    String rule = 'RRULE:FREQ=DAILY;INTERVAL=1',
    String basis = 'preset',
    bool allDay = false,
  }) => {
    'start_local': start,
    'due_local': due,
    'is_all_day': allDay,
    'time_zone': 'Asia/Seoul',
    'repeat_rule': rule,
    'repeat_basis': basis,
    'repeat_first_date': start,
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

  Future<void> openPopup(WidgetTester tester) async {
    await tester.drag(find.text('장보기'), const Offset(-200, 0));
    await settle(tester);
    await tapName(tester, '장보기 날짜');
    expect(find.byType(Dialog), findsOneWidget);
  }

  Map<String, Object?> server(AppTestBed bed) =>
      bed.harness.remote.serverTaskById('t1')!;

  Map<String, Object?> serverItem(AppTestBed bed, String id) =>
      bed.harness.remote.serverRow('checklist_items', id)!;

  void otherWrites(AppTestBed bed, Map<String, Object?> fields) {
    bed.harness.clock.advance(const Duration(seconds: 1));
    final row = server(bed);
    row
      ..addAll(fields)
      ..['version'] = (row['version']! as int) + 1
      ..['changed_at'] = bed.harness.remote.nowText;
  }

  Future<void> reconnect(WidgetTester tester, AppTestBed bed) async {
    offline = false;
    bed.harness.remote.rejectUpdateFor.clear();
    bed.harness.clock.advance(const Duration(minutes: 5));
    unawaited(bed.harness.engine.flush(force: true));
    await settle(tester);
  }

  void expectEnabled(WidgetTester tester, bool enabled) => expect(
    tester.getSemantics(semantics(skipCell)),
    isSemantics(hasEnabledState: true, isEnabled: enabled),
  );

  testWidgets('§5.9.3 A18 「반복 건너뛰기」는 창을 닫고 다음 회차로 옮긴다. COUNT 는 그대로, 새 행 없음', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: schedule(rule: 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=3'),
    );
    final rows = bed.harness.remote.tables['tasks']!.length;
    await openPopup(tester);
    expectEnabled(tester, true);
    await tapName(tester, skipCell);

    expect(find.byType(Dialog), findsNothing);
    final call = bed.harness.remote.rpcCalls.single;
    expect(call.name, 'apply_repeat_scope');
    expect(call.args['p_scope'], 'this');
    expect(call.args['p_op'], 'delete');
    expect(server(bed)['start_local'], '2027-03-09T09:00');
    expect(server(bed)['due_local'], '2027-03-09T11:00');
    expect(server(bed)['repeat_rule'], 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=3');
    expect(bed.harness.remote.tables['tasks'], hasLength(rows));
    expect(bed.harness.remote.insertCalls, 0);
    expect(bed.harness.remote.updateCalls, isEmpty);
    expect(find.text('장보기'), findsOneWidget);
    expect(find.text(changedElsewhere), findsNothing);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('§5.9.4 A18b 밀린 프리셋 반복은 오늘 이후 첫 발생일로 간다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: schedule(start: '2026-11-01T09:00:00', due: null),
    );
    await openPopup(tester);
    await tapName(tester, skipCell);
    expect(server(bed)['start_local'], '2026-11-10T09:00');
    await closeApp(tester, bed);
    handle.dispose();
  });

  for (final (name, fields) in [
    ('COUNT=1', schedule(rule: 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=1')),
    ('종료일 도달', schedule(rule: 'RRULE:FREQ=DAILY;INTERVAL=1;UNTIL=20270308')),
    (
      '날짜 목록의 마지막 날',
      schedule(
        rule: 'ERULE:NAME=CUSTOM;BYDATE=20270301,20270308',
        basis: 'dates',
      ),
    ),
    (
      '밀린 프리셋 + COUNT=3 (Q171)',
      schedule(
        start: '2026-11-01T09:00:00',
        due: null,
        rule: 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=3',
      ),
    ),
    (
      // 2027-03-13 은 토요일: 시작일이 규칙에 없어도 1회다 (Q214).
      '규칙에 없는 시작일의 COUNT=1',
      schedule(
        start: '2027-03-13T09:00:00',
        due: null,
        rule: 'RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=MO,TU,WE,TH,FR;COUNT=1',
      ),
    ),
  ]) {
    testWidgets('§5.9.3 A18·보충 나 $name 이면 「반복 건너뛰기」가 흐리고 눌러도 안 바뀐다', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester, fields: fields);
      await openPopup(tester);
      expectEnabled(tester, false);
      await tapName(tester, skipCell);
      expect(find.byType(Dialog), findsOneWidget);
      expect(bed.harness.remote.rpcCalls, isEmpty);
      expect(bed.harness.remote.updateCalls, isEmpty);
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  testWidgets('§5.9.8 A18c 체크리스트는 한 번의 호출로 체크가 풀리고 항목 날짜가 같이 옮겨진다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: {...schedule(), 'progress': 50},
      items: [
        {
          'id': 'i1',
          'is_checked': true,
          'start_local': '2027-03-08T09:00:00',
          'completed_at': '2026-11-10T08:00:00.000000+00:00',
        },
        {'id': 'i2', 'start_local': '2027-03-09T09:00:00'},
      ],
    );
    await openPopup(tester);
    await tapName(tester, skipCell);

    expect(bed.harness.remote.rpcCalls.single.name, 'apply_repeat_scope');
    expect(server(bed)['progress'], 0);
    expect(server(bed)['start_local'], '2027-03-09T09:00');
    expect(serverItem(bed, 'i1')['is_checked'], false);
    expect(serverItem(bed, 'i2')['is_checked'], false);
    expect(serverItem(bed, 'i1')['start_local'], '2027-03-09T09:00');
    expect(serverItem(bed, 'i2')['start_local'], '2027-03-10T09:00');
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('00 §8.3 A20b 팝업을 연 사이 다른 기기가 반복을 바꾸면 건너뛰지 않고 안내한다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: schedule());
    await openPopup(tester);
    otherWrites(bed, {'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester);
    await tapName(tester, skipCell);

    expect(bed.harness.remote.rpcCalls, isEmpty);
    expect(server(bed)['start_local'], '2027-03-08T09:00:00');
    expect(find.text(changedElsewhere).hitTestable(), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('00 §8.3 A20b 오프라인에서 건너뛴 것이 서버 값으로 돌아가면 안내한다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: schedule());
    offline = true;
    await openPopup(tester);
    await tapName(tester, skipCell);
    expect(find.text(changedElsewhere), findsNothing);
    otherWrites(bed, {'repeat_rule': 'RRULE:FREQ=WEEKLY;INTERVAL=1'});

    await reconnect(tester, bed);

    expect(server(bed)['start_local'], '2027-03-08T09:00:00');
    final local = await tester.runAsync(
      () => bed.harness.store.getRow('tasks', 't1'),
    );
    expect(local!['start_local'], '2027-03-08T09:00:00');
    expect(find.text(changedElsewhere).hitTestable(), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('00 §8.3 A20 오프라인에서 날짜를 옮기고 건너뛰면 복구 뒤 둘 다 반영하고 안내는 없다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: schedule());
    offline = true;
    bed.harness.remote.rejectUpdateFor['t1'] = const RemoteException.network();
    await openPopup(tester);
    await tapName(tester, '내일');
    await openPopup(tester);
    await tapName(tester, skipCell);

    await reconnect(tester, bed);

    expect(server(bed)['start_local'], '2026-11-12T09:00');
    expect(server(bed)['due_local'], '2026-11-12T11:00');
    expect(find.text(changedElsewhere), findsNothing);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets('00 §8.3 A20 오프라인에서 건너뛴 뒤 날짜를 옮기고 제목을 고쳐도 내 쓰기끼리 부딪히지 않는다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: schedule());
    offline = true;
    bed.harness.remote.rejectUpdateFor['t1'] = const RemoteException.network();
    await openPopup(tester);
    await tapName(tester, skipCell);
    await openPopup(tester);
    await tapName(tester, '내일');
    await tester.runAsync(
      () => bed.harness.engine.updateTask('t1', {'title': '새 제목'}),
    );
    await settle(tester);

    await reconnect(tester, bed);

    expect(server(bed)['start_local'], '2026-11-11T09:00');
    expect(server(bed)['due_local'], '2026-11-11T11:00');
    expect(server(bed)['title'], '새 제목');
    expect(find.text(changedElsewhere), findsNothing);
    await closeApp(tester, bed);
    handle.dispose();
  });

  for (final status in ['completed', 'abandoned']) {
    testWidgets('§5.9.7 팝업이 열린 사이 다른 기기가 닫으면($status) 건너뛰지 않고 안내한다', (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(tester, fields: schedule());
      await openPopup(tester);
      otherWrites(bed, {
        'status': status,
        'completed_at': '2026-11-10T09:30:00.000000+00:00',
      });
      await tester.runAsync(bed.harness.engine.pull);
      await settle(tester);
      await tapName(tester, skipCell);

      expect(bed.harness.remote.rpcCalls, isEmpty);
      expect(server(bed)['start_local'], '2027-03-08T09:00:00');
      expect(find.text(changedElsewhere).hitTestable(), findsOneWidget);
      await closeApp(tester, bed);
      handle.dispose();
    });
  }

  testWidgets('§5.1 팝업이 열린 사이 휴지통이 되면 건너뛰지 않고 거절 안내를 보인다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(tester, fields: schedule());
    await openPopup(tester);
    otherWrites(bed, {'deleted_at': '2026-11-10T09:30:00.000000+00:00'});
    await tester.runAsync(bed.harness.engine.pull);
    await settle(tester);
    await tapName(tester, skipCell);

    expect(bed.harness.remote.rpcCalls, isEmpty);
    expect(find.text('휴지통의 작업은 편집할 수 없습니다.'), findsOneWidget);
    await closeApp(tester, bed);
    handle.dispose();
  });

  testWidgets(
    '§5.9.8 A19 프리셋 매주 수를 다른 요일로 옮기면 묻지 않고 규칙을 맞춘다. 제외 날짜는 비우고 길이는 유지',
    (tester) async {
      final handle = tester.ensureSemantics();
      final bed = await openApp(
        tester,
        fields: {
          ...schedule(
            start: '2026-11-18T09:00:00',
            due: '2026-11-18T11:00:00',
            rule: 'RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=WE',
          ),
          'ex_dates': ['2026-11-25'],
        },
      );
      final rows = bed.harness.remote.tables['tasks']!.length;
      await openPopup(tester);
      await tapName(tester, '다음 월요일');

      expect(find.byType(Dialog), findsNothing);
      expect(server(bed)['start_local'], '2026-11-16T09:00');
      expect(server(bed)['due_local'], '2026-11-16T11:00');
      expect(
        server(bed)['repeat_rule'],
        'RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=MO',
      );
      expect(server(bed)['ex_dates'], isEmpty);
      expect(bed.harness.remote.tables['tasks'], hasLength(rows));
      expect(bed.harness.remote.insertCalls, 0);
      expect(bed.harness.remote.rpcCalls, isEmpty);

      final version = server(bed)['version'];
      await openPopup(tester);
      await tapName(tester, '다음 월요일');
      expect(server(bed)['version'], version);
      await closeApp(tester, bed);
      handle.dispose();
    },
  );

  testWidgets('§5.9.4 A19 마감일 기준은 날짜를 옮겨도 규칙이 그대로다', (tester) async {
    final handle = tester.ensureSemantics();
    final bed = await openApp(
      tester,
      fields: schedule(
        start: '2026-11-18T09:00:00',
        due: null,
        rule: 'RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=WE',
        basis: 'due',
      ),
    );
    await openPopup(tester);
    await tapName(tester, '다음 월요일');
    expect(server(bed)['start_local'], '2026-11-16T09:00');
    expect(server(bed)['repeat_rule'], 'RRULE:FREQ=WEEKLY;INTERVAL=1;BYDAY=WE');
    await closeApp(tester, bed);
    handle.dispose();
  });
}
