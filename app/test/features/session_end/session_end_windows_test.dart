import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/data/sync/sync_notice.dart';
import 'package:todo_app/data/sync/typed_journal.dart';
import 'package:todo_app/features/auth/auth_service.dart';
import 'package:todo_app/features/auth/login_screen.dart';
import 'package:todo_app/features/auth/reset_password_screen.dart';
import 'package:todo_app/features/list_edit/list_edit_screen.dart';
import 'package:todo_app/features/menu/menu_panel.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';
import 'package:todo_app/features/reminder/reminder_strings.dart' as rm;
import 'package:todo_app/features/repeat/repeat_custom_screen.dart';
import 'package:todo_app/features/settings/settings_screen.dart';
import 'package:todo_app/features/task_detail/task_detail_view.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/fake_journal_storage.dart';
import '../../support/fake_remote.dart';
import '../../support/menu_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 세션이 끊기면 (§1, 사람 결정 2026-12-26): 로그인 화면 위에 앞 사람의 창·화면·글이 남지 않고, 뒤로 가도 보이지 않는다.
/// 치던 글은 같은 계정으로 다시 들어오면 되살아난다. 저장 단추가 있는 창의 글은 저절로 저장하지 않고 그 창을 다시 열면 칸에 있다.
/// 다른 계정이 들어오거나 스스로 로그아웃하면 버린다. 기록 장치가 없는 상태(안드로이드)로 본다. 웹 기록 장치는 따로 적는다.
void main() {
  late File fileA;
  late File fileB;

  setUp(() {
    final dir = Directory.systemTemp.createTempSync('session-end');
    addTearDown(() => dir.deleteSync(recursive: true));
    fileA = File('${dir.path}/a.sqlite');
    fileB = File('${dir.path}/b.sqlite');
  });

  DriftLocalStore openStore(File file) =>
      DriftLocalStore(AppDatabase(NativeDatabase(file)));

  const narrow = Size(500, 900);
  const middle = Size(900, 900);
  const wide = Size(1400, 900);

  Future<AppTestBed> open(
    WidgetTester tester,
    Size size, {
    int freeItems = 19,
    JournalStorage Function()? journal,
  }) => openChecklistApp(
    tester,
    size: size,
    freeItems: freeItems,
    store: openStore(fileA),
    seed: (bed) {
      bed.openJournal = journal;
      seedChecklistTask(bed, 'c1', '준비물', ['우유', '빵']);
      bed.harness.remote.tables['list_groups']!.add(
        tableRow(
          'list_groups',
          'g1',
          changedAt: '2026-11-10T08:00:05.000000+00:00',
          extra: {'name': '묶음폴더', 'sort_order': 1.0},
        ),
      );
      bed.harness.remote.addList(listRow('l1', 'Project', sortOrder: 2));
    },
  );

  Future<void> animate(WidgetTester tester) async {
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await animate(tester);
  }

  Future<void> type(WidgetTester tester, Finder field, String text) async {
    await tester.tap(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
    await settle(tester);
  }

  Finder fieldOf(String label) =>
      find.descendant(of: semantics(label), matching: find.byType(TextField));

  Finder dialogField() => find.descendant(
    of: find.byType(Dialog).last,
    matching: find.byType(TextField),
  );

  String textIn(WidgetTester tester, Finder field) =>
      tester.widget<TextField>(field).controller!.text;

  // ── 세션 끊김·다시 로그인 ──────────────────────────────────────

  Future<void> drop(WidgetTester tester, AppTestBed bed) async {
    bed.auth.signOutRemotely();
    await animate(tester);
    await tester.pump(const Duration(seconds: 6));
    await animate(tester);
  }

  const secrets = [
    '준비물',
    '장보기',
    '책 반납',
    'Project',
    '묶음폴더',
    '우유',
    '빵',
    '비밀글',
    'tester@example.com',
  ];

  void expectOnlyLogin(WidgetTester tester, {String reason = ''}) {
    expect(find.byType(LoginScreen), findsOneWidget, reason: '로그인 화면 $reason');
    for (final type in [
      Dialog,
      BottomSheet,
      TaskDetailView,
      ListEditScreen,
      SettingsScreen,
      MenuPanel,
      Drawer,
    ]) {
      expect(find.byType(type), findsNothing, reason: '$type $reason');
    }
    expect(
      find.byWidgetPredicate((w) => w is PopupMenuItem),
      findsNothing,
      reason: '팝업 메뉴 $reason',
    );
    for (final secret in secrets) {
      expect(
        find.textContaining(secret, skipOffstage: false),
        findsNothing,
        reason: '$secret $reason',
      );
    }
    expect(
      tester.state<NavigatorState>(find.byType(Navigator).first).canPop(),
      isFalse,
      reason: '뒤로 갈 곳 $reason',
    );
  }

  /// 로그인 화면만 남았고, 안드로이드 뒤로 가기를 눌러도 앞 화면이 돌아오지 않는다.
  Future<void> expectGone(WidgetTester tester) async {
    expectOnlyLogin(tester);
    await tester.binding.handlePopRoute();
    await animate(tester);
    expectOnlyLogin(tester, reason: '(뒤로 가기 뒤)');
  }

  /// 같은 계정으로 다시 로그인한다. 앞 묶음이 닫은 엔진·DB 대신 같은 DB 파일로 새 것을 연다.
  Future<List<SyncNoticeKind>> signInAgain(
    WidgetTester tester,
    AppTestBed bed, {
    FakeRemote? remote,
  }) async {
    final old = bed.harness;
    var made = 0;
    bed.harness = SyncHarness.create(
      store: openStore(fileA),
      remote: remote ?? old.remote,
      clock: old.clock,
      scheduler: old.scheduler,
      newId: () => 'again-${++made}',
    );
    bed.auth
      ..signedInUserId = 'user-a'
      ..signedInEmail = 'tester@example.com';
    final notices = <SyncNoticeKind>[];
    bed.harness.engine.notices.listen((n) => notices.add(n.kind));
    await tester.runAsync(
      () => bed.auth.signIn(email: 'a@example.com', password: 'x'),
    );
    await animate(tester);
    await tester.pump(const Duration(seconds: 1));
    await animate(tester);
    return notices;
  }

  Future<FakeRemote> signInAsOther(WidgetTester tester, AppTestBed bed) async {
    final old = bed.harness;
    final remote = FakeRemote(old.clock, userId: 'user-b')
      ..addList(
        serverList(
          id: 'inbox-b',
          changedAt: '2026-11-10T08:00:00.000000+00:00',
        ),
      );
    bed.harness = SyncHarness.create(
      userId: 'user-b',
      store: openStore(fileB),
      remote: remote,
      clock: old.clock,
      scheduler: old.scheduler,
    );
    bed.auth
      ..signedInUserId = 'user-b'
      ..signedInEmail = 'other@example.com';
    await tester.runAsync(
      () => bed.auth.signIn(email: 'b@example.com', password: 'x'),
    );
    await animate(tester);
    await tester.pump(const Duration(seconds: 1));
    await animate(tester);
    return remote;
  }

  // ── 창 열기 ────────────────────────────────────────────────────

  Future<void> openDrawer(WidgetTester tester) async {
    if (find.byType(MenuPanel).evaluate().isEmpty) {
      await tapOn(tester, find.byIcon(Icons.menu));
    }
  }

  Future<void> openDetail(WidgetTester tester) => openRow(tester, '준비물');

  Future<void> more(WidgetTester tester, String entry) async {
    await openDetail(tester);
    await tapOn(tester, semantics('상세 더보기'));
    await tapOn(tester, find.text(entry).last);
  }

  Future<void> menuAction(
    WidgetTester tester,
    String line,
    String action,
  ) async {
    await openDrawer(tester);
    await tester.longPress(menuLine(line));
    await animate(tester);
    await tapOn(tester, find.text(action));
  }

  Future<void> openNewTag(WidgetTester tester) async {
    await openDrawer(tester);
    await tapOn(tester, find.bySemanticsLabel('추가'));
    await tapOn(tester, find.text('새로 만들기'));
    await tapOn(
      tester,
      find.descendant(of: find.byType(SimpleDialog), matching: find.text('태그')),
    );
  }

  Future<void> openNewList(WidgetTester tester) async {
    await openDrawer(tester);
    await tapOn(tester, find.bySemanticsLabel('추가'));
    await tapOn(tester, find.text('새로 만들기'));
    await tapOn(
      tester,
      find.descendant(of: find.byType(SimpleDialog), matching: find.text('목록')),
    );
  }

  Finder listName() => find.descendant(
    of: find.byType(ListEditScreen),
    matching: find.byType(TextField),
  );

  // ── 글 칸이 없는 창: 닫히기만 하면 된다 ────────────────────────

  final closing = <(String, Size, Future<void> Function(WidgetTester))>[
    ('좁은 화면의 상세 시트', narrow, openDetail),
    ('중간 폭의 상세 팝업', middle, openDetail),
    ('넓은 화면의 상세 패널', wide, openDetail),
    (
      '이동 창',
      narrow,
      (t) async {
        await openDetail(t);
        await tapOn(t, semantics('목록 이동'));
      },
    ),
    (
      '⋮ 시트',
      narrow,
      (t) async {
        await openDetail(t);
        await tapOn(t, semantics('상세 더보기'));
      },
    ),
    ('「더 보기」 안쪽 시트', narrow, (t) => more(t, '더 보기')),
    (
      '첨부 카드(📎)',
      narrow,
      (t) async {
        await openDetail(t);
        await tapOn(t, semantics('첨부 추가'));
        expect(find.text('사진 선택'), findsOneWidget);
      },
    ),
    ('첨부 창(⋮)', narrow, (t) => more(t, '첨부')),
    ('부모 연결 창', narrow, (t) => more(t, '부모 작업 연결')),
    (
      '우선순위 메뉴',
      narrow,
      (t) async {
        await openDetail(t);
        await tapOn(t, semantics('우선순위'));
      },
    ),
    (
      '날짜 창 (상세 위에 띄운 것)',
      narrow,
      (t) async {
        await openDetail(t);
        final context = t.element(find.byType(TaskDetailView));
        // ignore: use_build_context_synchronously
        unawaited(
          showDatePicker(
            context: context,
            initialDate: DateTime(2026, 11, 10),
            firstDate: DateTime(2026),
            lastDate: DateTime(2027),
          ),
        );
        await animate(t);
        expect(find.byType(Dialog), findsWidgets);
      },
    ),
    ('메뉴 서랍', narrow, openDrawer),
    (
      '메뉴 줄의 팝업 메뉴',
      narrow,
      (t) async {
        await openDrawer(t);
        await t.longPress(menuLine('Project'));
        await animate(t);
        expect(find.text('편집'), findsOneWidget);
      },
    ),
    ('목록 삭제 확인 창', narrow, (t) => menuAction(t, 'Project', '삭제')),
    ('목록 삭제 확인 창 (넓은 화면)', wide, (t) => menuAction(t, 'Project', '삭제')),
    (
      '「추가」 창',
      narrow,
      (t) async {
        await openDrawer(t);
        await tapOn(t, find.bySemanticsLabel('추가'));
      },
    ),
    ('목록 옵션 메뉴', narrow, (t) => tapOn(t, semantics('목록 옵션'))),
    (
      '그룹 및 정렬 창',
      narrow,
      (t) async {
        await tapOn(t, semantics('목록 옵션'));
        await tapOn(t, find.text('그룹 및 정렬'));
      },
    ),
    (
      '설정 화면',
      narrow,
      (t) async {
        await openDrawer(t);
        await tapOn(t, semantics('설정'));
      },
    ),
    (
      '설정 화면 (넓은 화면, 상세 패널이 열린 채)',
      wide,
      (t) async {
        await openDetail(t);
        await tapOn(t, semantics('설정'));
      },
    ),
  ];

  // ── 5A·5B 의 창: 날짜·시간·반복·알림·빠른 지정 ─────────────────

  Future<void> openDateSheet(WidgetTester t) async {
    await openDetail(t);
    await tapOn(t, semantics('날짜 및 주의사항'));
    expect(find.byType(DateSheet), findsOneWidget);
  }

  Future<void> openReminderPicker(WidgetTester t) async {
    await openDateSheet(t);
    await tapOn(t, semantics('11월 12일')); // 날짜가 있어야 알림 줄이 있다
    await tapOn(t, semantics('알림 없음'));
    expect(find.text(rm.customRow), findsOneWidget);
  }

  Future<void> openRepeatPreset(WidgetTester t) async {
    await openDateSheet(t);
    await tapOn(t, semantics('반복 없음'));
    expect(semantics('사용자 설정'), findsOneWidget);
  }

  Future<void> openQuickPopup(WidgetTester t) async {
    await t.drag(find.text('장보기'), const Offset(-200, 0));
    await settle(t);
    await tapOn(t, semantics('장보기 날짜'));
    expect(semantics('날짜 선택'), findsOneWidget);
  }

  final scheduleWindows =
      <(String, Size, Future<void> Function(WidgetTester))>[
        ('달력 시트', narrow, openDateSheet),
        ('달력 시트 (넓은 화면)', wide, openDateSheet),
        (
          '시간 선택 창',
          narrow,
          (t) async {
            await openDateSheet(t);
            await tapOn(t, semantics('시간 없음'));
            expect(find.text('오후'), findsOneWidget);
          },
        ),
        ('반복 선택 창', narrow, openRepeatPreset),
        (
          '반복 사용자 설정 화면',
          narrow,
          (t) async {
            await openRepeatPreset(t);
            await tapOn(t, semantics('사용자 설정'));
            expect(find.byType(CustomRepeatScreen), findsOneWidget);
          },
        ),
        (
          '반복 종료 창',
          narrow,
          (t) async {
            await openRepeatPreset(t);
            await tapOn(t, semantics('매일'));
            await tapOn(t, semantics('반복 종료 없음'));
          },
        ),
        (
          '달력 시트의 「설정 열기」로 간 설정 화면',
          narrow,
          (t) async {
            await openDateSheet(t);
            await tapOn(t, semantics('지속 시간'));
            await tapOn(t, semantics('설정 열기'));
            expect(find.byType(SettingsScreen), findsOneWidget);
          },
        ),
        ('알림 선택 창', narrow, openReminderPicker),
        (
          '알림 사용자 설정 창',
          narrow,
          (t) async {
            await openReminderPicker(t);
            await tapOn(t, find.text(rm.customRow));
          },
        ),
        ('빠른 지정 팝업', narrow, openQuickPopup),
        ('빠른 지정 팝업 (넓은 화면)', wide, openQuickPopup),
        (
          '빠른 지정에서 연 달력 시트',
          narrow,
          (t) async {
            await openQuickPopup(t);
            await tapOn(t, semantics('날짜 선택'));
            expect(find.byType(DateSheet), findsOneWidget);
          },
        ),
        (
          '빠른 추가의 달력 시트',
          narrow,
          (t) async {
            await tapOn(t, semantics('빠른 추가 열기'));
            await tapOn(t, semantics('날짜'));
            expect(find.byType(DateSheet), findsOneWidget);
          },
        ),
      ];

  for (final (name, size, openWindow) in scheduleWindows) {
    testWidgets('§1 $name: 세션이 끊기면 닫히고 고르던 것은 저장되지 않는다', (tester) async {
      final bed = await open(tester, size);
      final before = [
        for (final row in bed.harness.remote.tables['tasks']!) {...row},
      ];
      await openWindow(tester);
      await drop(tester, bed);
      await expectGone(tester);
      expect(find.byType(DateSheet), findsNothing);
      expect(find.byType(CustomRepeatScreen), findsNothing);

      await signInAgain(tester, bed);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(CustomRepeatScreen), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
      expect(bed.harness.remote.tables['tasks'], before);
      await closeApp(tester, bed);
    });
  }

  for (final (name, size, openWindow) in closing) {
    testWidgets('§1 $name: 세션이 끊기면 닫히고, 뒤로 가도·다시 로그인해도 돌아오지 않는다', (
      tester,
    ) async {
      final bed = await open(tester, size);
      await openWindow(tester);
      await drop(tester, bed);
      await expectGone(tester);
      final lists = bed.harness.remote.tables['lists']!;
      expect(
        [
          for (final l in lists)
            if (l['deleted_at'] != null) l['id'],
        ],
        isEmpty,
        reason: '닫힌 확인 창은 아무것도 하지 않는다',
      );

      await signInAgain(tester, bed);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(TaskDetailView), findsNothing);
      expect(find.byType(SettingsScreen), findsNothing);
      await closeApp(tester, bed);
    });
  }

  // ── 상세의 글: 로컬 DB 에 내려가고 다시 들어오면 한 번만 있다 ──

  List<String> serverItems(AppTestBed bed) => [
    for (final r in bed.harness.remote.tables['checklist_items']!)
      if (r['task_id'] == 'c1' && r['deleted_at'] == null) '${r['title']}',
  ];

  for (final (name, size) in const [
    ('좁은 시트', narrow),
    ('중간 팝업', middle),
    ('넓은 패널', wide),
  ]) {
    testWidgets(
      '§1·§5.2 $name: 저장 전에 끊긴 제목·본문·항목 이름·「항목 추가」 글은 다시 들어오면 한 번만 있다',
      (tester) async {
        final bed = await open(tester, size);
        await openDetail(tester);
        await type(tester, detailTitleField, '비밀글 제목');
        await type(tester, itemFields.first, '비밀글 항목');
        await type(tester, detailBodyField, '비밀글 본문');
        await type(tester, itemFields.last, '비밀글 추가');
        await drop(tester, bed);
        await expectGone(tester);

        final notices = await signInAgain(tester, bed);
        final task = bed.harness.remote.serverTaskById('c1')!;
        expect(task['title'], '비밀글 제목');
        expect(task['content'], '비밀글 본문');
        expect(serverItems(bed), ['비밀글 항목', '빵', '비밀글 추가']);
        expect(notices, isEmpty);
        await closeApp(tester, bed);
      },
    );
  }

  testWidgets('§1·§5.2 좁은 시트: 끊긴 뒤 칠 칸이 남아 있으면 거기 친 글까지, 없으면 끊기기 전에 친 글이 남는다', (
    tester,
  ) async {
    final bed = await open(tester, narrow);
    await openDetail(tester);
    await type(tester, detailBodyField, '비밀글 끊기기 전');
    await drop(tester, bed);

    var typed = '비밀글 끊기기 전';
    if (detailBodyField.evaluate().isNotEmpty) {
      typed = '비밀글 끊긴 뒤';
      await type(tester, detailBodyField, typed);
    }
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((route) => route.isFirst);
    await animate(tester);

    await signInAgain(tester, bed);
    expect(bed.harness.remote.serverTaskById('c1')!['content'], typed);
    await closeApp(tester, bed);
  });

  testWidgets('§1·§5.2 상세 위에 이동 창이 덮인 채 끊겨도 치던 본문이 남는다', (tester) async {
    final bed = await open(tester, narrow);
    await openDetail(tester);
    await type(tester, detailBodyField, '비밀글 본문');
    await tapOn(tester, semantics('목록 이동'));
    await drop(tester, bed);
    await expectGone(tester);
    await signInAgain(tester, bed);
    expect(bed.harness.remote.serverTaskById('c1')!['content'], '비밀글 본문');
    await closeApp(tester, bed);
  });

  for (final web in [false, true]) {
    testWidgets(
      '§5.4·§1 ${web ? '웹 기록이 있는 앱' : '기록 장치가 없는 앱'}: 한도에 막힌 「항목 추가」 글은 다시 들어오면 칸에 한 번만 있다',
      (tester) async {
        final disk = JournalDisk();
        final bed = await open(
          tester,
          narrow,
          freeItems: 2,
          journal: web ? disk.open : null,
        );
        await openDetail(tester);
        await type(tester, itemFields.last, '비밀글 셋째');
        await drop(tester, bed);
        await expectGone(tester);

        await signInAgain(tester, bed);
        await openDetail(tester);
        expect(textIn(tester, itemFields.last), '비밀글 셋째');
        expect(serverItems(bed), ['우유', '빵']);
        await closeApp(tester, bed);
      },
    );
  }

  // ── 저장 단추가 있는 창의 글 ────────────────────────────────────

  /// (이름, 폭, 창을 열고 글을 친다, 다시 열어 칸의 글을 본다(`true` = 되살아남, `false` = 처음 값), 저절로 만들어지지 않았는지 본다)
  final drafts =
      <
        (
          String,
          Size,
          Future<void> Function(WidgetTester),
          Future<void> Function(WidgetTester, bool),
          void Function(AppTestBed),
        )
      >[
        for (final (name, size) in const [
          ('빠른 추가 (좁은)', narrow),
          ('빠른 추가 (넓은)', wide),
        ])
          (
            name,
            size,
            (t) async {
              await tapOn(t, semantics('빠른 추가 열기'));
              await type(t, fieldOf('새 할 일 제목'), '비밀글 할 일');
            },
            (t, back) async {
              await tapOn(t, semantics('빠른 추가 열기'));
              expect(textIn(t, fieldOf('새 할 일 제목')), back ? '비밀글 할 일' : '');
            },
            (bed) => expect(
              bed.harness.remote.tables['tasks']!.map((r) => r['title']),
              isNot(contains('비밀글 할 일')),
            ),
          ),
        (
          '하위 할 일 빠른 추가',
          narrow,
          (t) async {
            await more(t, '하위 할일 추가');
            await type(t, fieldOf('새 할 일 제목'), '비밀글 하위');
          },
          (t, back) async {
            await more(t, '하위 할일 추가');
            expect(textIn(t, fieldOf('새 할 일 제목')), back ? '비밀글 하위' : '');
          },
          (bed) => expect(
            bed.harness.remote.tables['tasks']!.map((r) => r['title']),
            isNot(contains('비밀글 하위')),
          ),
        ),
        for (final (name, size) in const [
          ('새 태그 이름 창', narrow),
          ('새 태그 이름 창 (넓은)', wide),
        ])
          (
            name,
            size,
            (t) async {
              await openNewTag(t);
              await type(t, dialogField(), '비밀글태그');
            },
            (t, back) async {
              await openNewTag(t);
              expect(textIn(t, dialogField()), back ? '비밀글태그' : '');
            },
            (bed) => expect(bed.harness.remote.tables['tags'], isEmpty),
          ),
        (
          '폴더 이름 바꾸기 창',
          narrow,
          (t) async {
            await menuAction(t, '묶음폴더', '이름 바꾸기');
            await type(t, dialogField(), '비밀글폴더');
          },
          (t, back) async {
            await menuAction(t, '묶음폴더', '이름 바꾸기');
            expect(textIn(t, dialogField()), back ? '비밀글폴더' : '묶음폴더');
          },
          (bed) => expect(
            bed.harness.remote.tables['list_groups']!.single['name'],
            '묶음폴더',
          ),
        ),
        for (final (name, size) in const [
          ('목록 추가 화면', narrow),
          ('목록 추가 창 (넓은)', wide),
        ])
          (
            name,
            size,
            (t) async {
              await openNewList(t);
              await type(t, listName(), '비밀글 목록');
            },
            (t, back) async {
              await openNewList(t);
              expect(textIn(t, listName()), back ? '비밀글 목록' : '');
            },
            (bed) => expect(
              bed.harness.remote.tables['lists']!.map((r) => r['name']),
              isNot(contains('비밀글 목록')),
            ),
          ),
        (
          '목록 편집 화면',
          narrow,
          (t) async {
            await menuAction(t, 'Project', '편집');
            await type(t, listName(), '비밀글 이름');
          },
          (t, back) async {
            await menuAction(t, 'Project', '편집');
            expect(textIn(t, listName()), back ? '비밀글 이름' : 'Project');
          },
          (bed) => expect(
            bed.harness.remote.serverListById('l1')!['name'],
            'Project',
          ),
        ),
        (
          '폴더 고르기 → 폴더 추가 창 (목록 추가 위에)',
          narrow,
          (t) async {
            await openNewList(t);
            await type(t, listName(), '비밀글 목록');
            await tapOn(t, find.text('더 보기'));
            await tapOn(t, find.text('폴더'));
            await tapOn(t, find.text('폴더 추가'));
            await type(t, dialogField().last, '비밀글새폴더');
          },
          (t, back) async {
            await openNewList(t);
            expect(textIn(t, listName()), back ? '비밀글 목록' : '');
            await tapOn(t, find.text('더 보기'));
            await tapOn(t, find.text('폴더'));
            await tapOn(t, find.text('폴더 추가'));
            expect(textIn(t, dialogField().last), back ? '비밀글새폴더' : '');
          },
          (bed) =>
              expect(bed.harness.remote.tables['list_groups'], hasLength(1)),
        ),
        (
          '태그 추가 창 (상세)',
          narrow,
          (t) async {
            await more(t, '태그');
            await type(t, dialogField(), '비밀글먼저');
            await t.testTextInput.receiveAction(TextInputAction.done);
            await animate(t);
            await type(t, dialogField(), '비밀글치던');
          },
          (t, back) async {
            await more(t, '태그');
            expect(textIn(t, dialogField()), back ? '비밀글치던' : '');
            expect(
              find.descendant(
                of: find.byType(Dialog),
                matching: find.text('비밀글먼저'),
              ),
              back ? findsOneWidget : findsNothing,
              reason: 'Enter 로 더해 둔 새 이름',
            );
          },
          (bed) => expect(bed.harness.remote.tables['tags'], isEmpty),
        ),
        (
          '상세 입력 막대의 태그 칸',
          narrow,
          (t) async {
            await openDetail(t);
            await tapOn(t, semantics('태그 입력'));
            await type(t, fieldOf('태그'), '비밀글칸');
          },
          (t, back) async {
            await openDetail(t);
            await tapOn(t, semantics('태그 입력'));
            expect(textIn(t, fieldOf('태그')), back ? '비밀글칸' : '');
          },
          (bed) => expect(bed.harness.remote.tables['tags'], isEmpty),
        ),
      ];

  for (final (name, size, write, expectRestored, expectNotSaved) in drafts) {
    testWidgets('§1·§5.7 $name: 저장 전 글은 저절로 저장되지 않고 같은 계정으로 다시 들어오면 칸에 있다', (
      tester,
    ) async {
      final bed = await open(tester, size);
      await write(tester);
      await drop(tester, bed);
      await expectGone(tester);

      await signInAgain(tester, bed);
      expectNotSaved(bed);
      await expectRestored(tester, true);
      await closeApp(tester, bed);
    });

    testWidgets('§1 $name: 끊긴 뒤 다른 계정이 들어오면 보이지 않고, 앞 계정으로 돌아와도 없다', (
      tester,
    ) async {
      final bed = await open(tester, size);
      await write(tester);
      await drop(tester, bed);

      final mine = bed.harness.remote;
      final other = await signInAsOther(tester, bed);
      for (final secret in secrets.take(secrets.length - 1)) {
        expect(
          find.textContaining(secret, skipOffstage: false),
          findsNothing,
          reason: 'B 의 화면에 $secret',
        );
      }
      expect(find.byType(Dialog), findsNothing);
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(TaskDetailView), findsNothing);
      expect(other.tables['tasks'], isEmpty);
      expect(other.tables['lists'], hasLength(1));
      expect(other.tables['tags'], isEmpty);

      await tester.binding.handlePopRoute();
      await animate(tester);
      expect(find.byType(TaskDetailView), findsNothing);

      await drop(tester, bed);
      await signInAgain(tester, bed, remote: mine);
      await expectRestored(tester, false);
      await closeApp(tester, bed);
    });
  }

  testWidgets('§1·§5.7 빠른 추가에서 고른 날짜는 글과 함께 남아 다시 들어와 저장하면 실린다', (tester) async {
    final bed = await open(tester, narrow);
    await tapOn(tester, semantics('빠른 추가 열기'));
    await type(tester, fieldOf('새 할 일 제목'), '비밀글 날짜');
    await tapOn(tester, semantics('날짜'));
    await tapOn(tester, semantics('11월 12일'));
    await tapOn(tester, semantics('저장'));
    await drop(tester, bed);
    await expectGone(tester);

    await signInAgain(tester, bed);
    await tapOn(tester, semantics('빠른 추가 열기'));
    expect(textIn(tester, fieldOf('새 할 일 제목')), '비밀글 날짜');
    await tapOn(tester, semantics('할 일 추가'));
    final made = bed.harness.remote.tables['tasks']!.firstWhere(
      (row) => row['title'] == '비밀글 날짜',
    );
    expect(made['start_local'], startsWith('2026-11-12'));
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 평소에 취소한 이름 창의 글은 지금처럼 버린다', (tester) async {
    final bed = await open(tester, narrow);
    await openNewTag(tester);
    await type(tester, dialogField(), '비밀글태그');
    await tapOn(tester, find.text('취소'));
    await openNewTag(tester);
    expect(textIn(tester, dialogField()), '');
    await closeApp(tester, bed);
  });

  // ── 스스로 로그아웃 ─────────────────────────────────────────────

  testWidgets('§1 ITEM-116 스스로 로그아웃하면 저장 전 글을 버린다', (tester) async {
    final bed = await open(tester, narrow);
    await tapOn(tester, semantics('빠른 추가 열기'));
    await type(tester, fieldOf('새 할 일 제목'), '비밀글 할 일');
    await tapOn(tester, find.byType(ModalBarrier).last);
    await openDrawer(tester);
    await tapOn(tester, semantics('설정'));
    await tapOn(tester, semantics('로그아웃'));
    await animate(tester);
    // 저장하지 않은 글이 있어 먼저 묻는다 (사람 결정 2026-12-27). 「로그아웃」을 눌러야 버린다.
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(bed.auth.signOutCalls, 0);
    await tapOn(tester, semantics('로그아웃하기'));
    await animate(tester);
    await expectGone(tester);

    await signInAgain(tester, bed);
    await tapOn(tester, semantics('빠른 추가 열기'));
    expect(textIn(tester, fieldOf('새 할 일 제목')), '');
    await closeApp(tester, bed);
  });

  testWidgets('§1 Q176 다른 탭에서 로그아웃해 끊기면 창을 닫고 그 창의 글을 버린다', (tester) async {
    final disk = JournalDisk();
    final bed = await open(tester, narrow, journal: disk.open);
    await tapOn(tester, semantics('빠른 추가 열기'));
    await type(tester, fieldOf('새 할 일 제목'), '비밀글 할 일');
    TypedJournal(
      storage: disk.open(),
      userId: 'user-a',
      enabled: () => true,
    ).eraseForLogout();
    await drop(tester, bed);
    await expectGone(tester);

    await signInAgain(tester, bed);
    await tapOn(tester, semantics('빠른 추가 열기'));
    expect(textIn(tester, fieldOf('새 할 일 제목')), '');
    await closeApp(tester, bed);
  });

  // ── 세션과 상관없는 화면·계정 직접 전환 ─────────────────────────

  testWidgets('§1 재설정 화면은 세션이 끊겨도 남고, 그 밑의 창은 닫힌다', (tester) async {
    final bed = await open(tester, narrow);
    await openDetail(tester);
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    navigator.pushNamed('/reset-password');
    await animate(tester);
    await drop(tester, bed);
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    expect(find.byType(TaskDetailView, skipOffstage: false), findsNothing);
    expect(find.byType(BottomSheet, skipOffstage: false), findsNothing);
    navigator.pop();
    await animate(tester);
    expectOnlyLogin(tester);
    await closeApp(tester, bed);
  });

  testWidgets('§1 로그인 화면 없이 다른 계정으로 바뀌어도 창이 닫히고 A 의 글이 B 의 서버로 가지 않는다', (
    tester,
  ) async {
    final bed = await open(tester, narrow);
    await openDetail(tester);
    await type(tester, detailBodyField, '비밀글 본문');
    final first = bed.harness.remote;
    final before = first.callLog.length + first.fetches.length;

    final other = await signInAsOther(tester, bed);
    expect(find.byType(TaskDetailView), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.textContaining('비밀글', skipOffstage: false), findsNothing);
    expect(
      first.callLog.length + first.fetches.length,
      before,
      reason: 'A 의 엔진은 더 보내지 않는다',
    );
    expect(other.tables['tasks'], isEmpty);

    await drop(tester, bed);
    await signInAgain(tester, bed, remote: first);
    expect(bed.harness.remote.serverTaskById('c1')!['content'], '비밀글 본문');
    await closeApp(tester, bed);
  });

  // ── 화면이 다시 그려지기 전에 이어서 온 인증 변화 (숨은 웹 탭) ──────

  SyncHarness nextHarness(AppTestBed bed, {FakeRemote? remote, File? file}) {
    var made = 0;
    return SyncHarness.create(
      userId: remote == null ? 'user-a' : remote.userId,
      store: openStore(file ?? fileA),
      remote: remote ?? bed.harness.remote,
      clock: bed.harness.clock,
      scheduler: bed.harness.scheduler,
      newId: () => 'next-${++made}',
    );
  }

  int bodyWrites(FakeRemote remote) =>
      remote.updateCalls.where((c) => c.changes.containsKey('content')).length;

  testWidgets('§1 다시 그려지기 전에 끊기고 같은 계정이 들어와도 새 묶음이 열리고 계속 보낸다', (tester) async {
    final bed = await open(tester, narrow);
    await openDetail(tester);
    await type(tester, detailBodyField, '비밀글 본문');
    final remote = bed.harness.remote;
    bed.harness = nextHarness(bed);

    bed.auth.signOutRemotely();
    unawaited(bed.auth.signIn(email: 'a@example.com', password: 'x'));
    await animate(tester);
    await tester.pump(const Duration(seconds: 1));
    await animate(tester);

    expect(bed.openSessionCalls, 2);
    expect(find.byType(TaskDetailView), findsNothing);
    expect(remote.serverTaskById('c1')!['content'], '비밀글 본문');
    expect(bodyWrites(remote), 1);

    await openDetail(tester);
    await type(tester, detailBodyField, '비밀글 그 뒤');
    await advanceApp(tester, bed, const Duration(seconds: 5));
    expect(remote.serverTaskById('c1')!['content'], '비밀글 그 뒤');
    await closeApp(tester, bed);
  });

  testWidgets('§1 다시 그려지기 전에 끊기고 다른 계정이 들어와도 A 의 것은 A 에게만 남는다', (tester) async {
    final bed = await open(tester, narrow);
    await openDetail(tester);
    await type(tester, detailBodyField, '비밀글 본문');
    final mine = bed.harness.remote;
    final other = FakeRemote(bed.harness.clock, userId: 'user-b')
      ..addList(
        serverList(
          id: 'inbox-b',
          changedAt: '2026-11-10T08:00:00.000000+00:00',
        ),
      );
    bed.harness = nextHarness(bed, remote: other, file: fileB);

    bed.auth.signOutRemotely();
    bed.auth.signedInUserId = 'user-b';
    unawaited(bed.auth.signIn(email: 'b@example.com', password: 'x'));
    await animate(tester);
    await tester.pump(const Duration(seconds: 1));
    await animate(tester);

    expect(bed.openSessionCalls, 2);
    expect(find.textContaining('비밀글', skipOffstage: false), findsNothing);
    expect(find.textContaining('준비물', skipOffstage: false), findsNothing);
    expect(bodyWrites(other), 0);

    await drop(tester, bed);
    await signInAgain(tester, bed, remote: mine);
    expect(mine.serverTaskById('c1')!['content'], '비밀글 본문');
    await closeApp(tester, bed);
  });

  testWidgets('§1·§8.3 본문을 보내는 중에 끊기면 대기열에 남고 다시 들어오면 한 번만 반영된다', (
    tester,
  ) async {
    final bed = await open(tester, narrow);
    final remote = bed.harness.remote;
    final version = remote.serverTaskById('c1')!['version']! as int;
    await openDetail(tester);
    final gate = remote.updateGate = Completer<void>();
    await type(tester, detailBodyField, '비밀글 본문');
    await advanceApp(tester, bed, const Duration(seconds: 5));
    expect(bodyWrites(remote), 1, reason: '보내는 중');

    await drop(tester, bed);
    await expectGone(tester);
    remote.updateErrors.add(const RemoteException.network('closed'));
    remote.updateGate = null;
    gate.complete();
    await animate(tester);
    expect(remote.serverTaskById('c1')!['content'], isNot('비밀글 본문'));

    final notices = await signInAgain(tester, bed);
    expect(remote.serverTaskById('c1')!['content'], '비밀글 본문');
    expect(remote.serverTaskById('c1')!['version'], version + 1);
    expect(notices, isEmpty);
    await closeApp(tester, bed);
  });

  testWidgets('§1 ITEM-116 로그아웃이 실패해 남았다가 나중에 끊기면 저장 전 글을 버리지 않는다', (
    tester,
  ) async {
    final bed = await open(tester, narrow);
    await tapOn(tester, semantics('빠른 추가 열기'));
    await type(tester, fieldOf('새 할 일 제목'), '비밀글 할 일');
    await tapOn(tester, find.byType(ModalBarrier).last);
    await openDrawer(tester);
    await tapOn(tester, semantics('설정'));
    bed.auth.signOutFailure = const AuthFailure(
      invalidCredentials: false,
      message: 'offline',
    );
    await tapOn(tester, semantics('로그아웃'));
    expect(find.byType(SettingsScreen), findsOneWidget);
    bed.auth.signOutFailure = null;

    await drop(tester, bed);
    await expectGone(tester);
    await signInAgain(tester, bed);
    await tapOn(tester, semantics('빠른 추가 열기'));
    expect(textIn(tester, fieldOf('새 할 일 제목')), '비밀글 할 일');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.12 태그 이름 바꾸기 창의 글도 같은 계정으로 다시 들어오면 칸에 있다', (tester) async {
    final bed = await openChecklistApp(
      tester,
      store: openStore(fileA),
      seed: (bed) => bed.harness.remote.tables['tags']!.add(
        tableRow(
          'tags',
          'tag1',
          changedAt: '2026-11-10T08:00:05.000000+00:00',
          extra: {'name': '업무', 'color': null, 'sort_order': 1.0},
        ),
      ),
    );
    await openDrawer(tester);
    await tapOn(tester, menuLine('태그'));
    await menuAction(tester, '업무', '이름 바꾸기');
    await type(tester, dialogField(), '비밀글태그');
    await drop(tester, bed);
    await expectGone(tester);
    await signInAgain(tester, bed);
    expect(bed.harness.remote.tables['tags']!.single['name'], '업무');
    await openDrawer(tester);
    if (menuLine('업무').evaluate().isEmpty) {
      await tapOn(tester, menuLine('태그'));
    }
    await menuAction(tester, '업무', '이름 바꾸기');
    expect(textIn(tester, dialogField()), '비밀글태그');
    await closeApp(tester, bed);
  });
}
