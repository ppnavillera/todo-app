import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/features/closed_lists/closed_strings.dart' as cs;

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/swipe_steps.dart';
import '../../support/sync_harness.dart';

/// 목록 화면의 선택 모드 (§4.10·§5.11.6·§5.11.7, ITEM-193·194, 6A A28~A32·A35·A36·A92).
/// 기본 데이터: `t1` 장보기, `t2` 책 반납, `t3` 메모(노트).
void main() {
  Future<AppTestBed> open(
    WidgetTester tester, {
    Size size = const Size(500, 900),
    void Function(AppTestBed bed)? seed,
  }) => openDetailApp(
    tester,
    size: size,
    seed: (bed) {
      bed.harness.remote.installSetTaskStatus();
      seed?.call(bed);
    },
  );

  Future<void> press(WidgetTester tester, String label) async {
    await tester.tap(semantics(label));
    await settle(tester, rounds: 10);
  }

  Future<void> longPress(WidgetTester tester, String title) async {
    await tester.longPress(semantics('$title 열기'));
    await settle(tester, rounds: 10);
  }

  Future<void> more(WidgetTester tester, String item) async {
    await press(tester, cs.a11ySelectionMore);
    await tester.tap(find.text(item).last);
    await settle(tester, rounds: 12);
  }

  Finder selecting() => semantics(cs.a11ySelectionArea);
  Finder count(int n) => find.text(cs.selectedCountTitle(n));
  Object? server(AppTestBed bed, String id, String field) =>
      bed.harness.remote.serverTaskById(id)![field];

  testWidgets('§5.11.6 A28 길게 눌렀다 떼면 「1 선택됨」, ← 와 뒤로가기로 끝난다', (tester) async {
    final bed = await open(tester);
    await longPress(tester, '장보기');
    expect(selecting(), findsOneWidget);
    expect(count(1), findsOneWidget);
    expect(semantics(str.a11yQuickAddOpen), findsNothing);
    await press(tester, cs.a11yEndSelection);
    expect(selecting(), findsNothing);
    await longPress(tester, '책 반납');
    await tester.binding.handlePopRoute();
    await settle(tester, rounds: 10);
    expect(selecting(), findsNothing);
    expect(semantics('책 반납 열기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A28 PC 에서 오른쪽 클릭해도 그 줄을 골라 들어간다', (tester) async {
    final bed = await open(tester, size: const Size(1400, 900));
    await tester.tap(semantics('책 반납 열기'), buttons: kSecondaryButton);
    await settle(tester, rounds: 10);
    expect(count(1), findsOneWidget);
    expect(semantics('할 일 상세'), findsNothing);
    await closeApp(tester, bed);
  });

  testWidgets('§4.10 A29 길게 누른 뒤 움직이면 순서를 바꾸고 선택 모드가 되지 않는다', (tester) async {
    final bed = await open(tester);
    final from = tester.getCenter(semantics('장보기 열기'));
    final to = tester.getCenter(semantics('책 반납 열기'));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 1; i <= 8; i++) {
      await gesture.moveTo(Offset(from.dx, from.dy + (to.dy - from.dy + 10) * i / 8));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    await settle(tester, rounds: 10);
    expect(selecting(), findsNothing);
    expect(
      tester.getCenter(semantics('장보기 열기')).dy,
      greaterThan(tester.getCenter(semantics('책 반납 열기')).dy),
    );
    await closeApp(tester, bed);
  });

  testWidgets('§4.10 A28 끌기가 없는 보기(전체)와 완료 칸의 줄도 길게 눌러 고른다', (tester) async {
    final bed = await open(
      tester,
      size: const Size(1400, 900),
      seed: (bed) {
        bed.harness.remote.addTask({
          ...taskIn('d1', SyncHarness.inboxId, title: '끝난 일'),
          'status': 'completed',
          'completed_at': '2026-11-10T08:00:00.000000+00:00',
        });
        bed.harness.remote.tables['user_settings']!.add(
          settingsRow({'all': 'show'}),
        );
      },
    );
    await tester.longPress(semantics('끝난 일'));
    await settle(tester, rounds: 10);
    expect(count(1), findsOneWidget);
    await press(tester, cs.a11yEndSelection);
    await tester.tap(menuLine('전체'));
    await settle(tester, rounds: 10);
    await tester.pumpAndSettle();
    await longPress(tester, '장보기');
    expect(count(1), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.9 A92 ⋮ 은 숨기기, 그룹 및 정렬, 선택 순서이고 「선택」은 「0 선택됨」', (tester) async {
    final bed = await open(tester);
    await press(tester, str.a11yListOptions);
    await tester.pumpAndSettle();
    final hide = tester.getCenter(find.text(str.menuHideCompleted)).dy;
    final sort = tester.getCenter(find.text(str.a11yGroupAndSort)).dy;
    final select = tester.getCenter(find.text(cs.menuSelect)).dy;
    expect(hide < sort && sort < select, isTrue);
    await tester.tap(find.text(cs.menuSelect));
    await tester.pumpAndSettle();
    await settle(tester, rounds: 10);
    expect(count(0), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A31 더보기 「완료」 → 모두 완료, 선택 모드 끝, ↶ 로 모두 미완료', (tester) async {
    final bed = await open(tester);
    await longPress(tester, '장보기');
    await press(tester, cs.a11ySelectRow('책 반납'));
    await more(tester, cs.moreComplete);
    expect(selecting(), findsNothing);
    expect(server(bed, 't1', 'status'), 'completed');
    expect(server(bed, 't2', 'status'), 'completed');
    await press(tester, str.a11yUndo);
    expect(server(bed, 't1', 'status'), 'open');
    expect(server(bed, 't2', 'status'), 'open');
    expect(semantics('장보기 열기'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 6A V5 반복이 섞인 일괄 완료는 반복을 두고 안내한다', (tester) async {
    final bed = await open(
      tester,
      seed: (bed) => bed.harness.remote.addTask({
        ...taskIn('r1', SyncHarness.inboxId, title: '운동', sortOrder: 4),
        'repeat_rule': 'RRULE:FREQ=DAILY',
        'start_local': '2026-11-10T00:00',
        'is_all_day': true,
      }),
    );
    await longPress(tester, '장보기');
    await press(tester, cs.a11ySelectRow('운동'));
    await more(tester, cs.moreComplete);
    expect(server(bed, 't1', 'status'), 'completed');
    expect(server(bed, 'r1', 'status'), 'open');
    expect(find.text(str.repeatCompleteBlockedNotice), findsOneWidget);
    await tester.pump(noticeToastDuration);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 결A14 실패한 개수는 목록의 안내 줄에 보인다', (tester) async {
    final bed = await open(tester);
    bed.harness.engine.noticeBulkFailed(3);
    await settle(tester, rounds: 6);
    expect(find.text('3개의 작업을 바꾸지 못했습니다.'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 ITEM-194 「선택 삭제」는 줄이 빠지고 ↶, 시간이 지나면 모두 휴지통', (tester) async {
    final bed = await open(tester);
    await longPress(tester, '장보기');
    await press(tester, cs.a11ySelectRow('책 반납'));
    await press(tester, cs.a11ySelectionDelete);
    expect(selecting(), findsNothing);
    expect(semantics('장보기 열기'), findsNothing);
    expect(semantics('책 반납 열기'), findsNothing);
    expect(semantics(str.a11yUndo), findsOneWidget);
    expect(server(bed, 't1', 'deleted_at'), isNull);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(server(bed, 't1', 'deleted_at'), isNotNull);
    expect(server(bed, 't2', 'deleted_at'), isNotNull);
    expect(server(bed, 't3', 'deleted_at'), isNull);
    expect(bed.harness.remote.trashCalls, 1);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 A103 상세에서 치던 글은 일괄 삭제 뒤 ↶ 에도 남는다', (tester) async {
    final bed = await open(tester, size: const Size(1400, 900));
    await openRow(tester, '장보기');
    await tester.enterText(detailTitleField, '장보기 치던 글');
    await longPress(tester, '책 반납');
    await press(tester, cs.a11ySelectRow('장보기'));
    await press(tester, cs.a11ySelectionDelete);
    expect(semantics('할 일 상세'), findsNothing);
    await press(tester, str.a11yUndo);
    expect(semantics('장보기 치던 글 열기'), findsOneWidget);
    expect(server(bed, 't1', 'title'), '장보기 치던 글');
    expect(server(bed, 't1', 'deleted_at'), isNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 상세에서 치던 글은 일괄 완료 뒤에도 남는다', (tester) async {
    final bed = await open(tester, size: const Size(1400, 900));
    await openRow(tester, '장보기');
    await tester.enterText(detailTitleField, '장보기 치던 글');
    await longPress(tester, '책 반납');
    await press(tester, cs.a11ySelectRow('장보기'));
    await more(tester, cs.moreComplete);
    await advanceApp(tester, bed, const Duration(seconds: 5));
    expect(server(bed, 't1', 'status'), 'completed');
    expect(server(bed, 't1', 'title'), '장보기 치던 글');
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 고른 뒤 다른 기기에서 지우거나 옮긴 것은 선택에서 빠지고 건드리지 않는다', (tester) async {
    final bed = await open(
      tester,
      seed: (bed) =>
          bed.harness.remote.addList(listRow('list-other', '장볼 곳')),
    );
    await longPress(tester, '장보기');
    await press(tester, cs.a11ySelectRow('책 반납'));
    await press(tester, cs.a11ySelectRow('메모'));
    expect(count(3), findsOneWidget);
    await tester.runAsync(() async {
      final remote = bed.harness.remote;
      bed.harness.clock.advance(const Duration(seconds: 5));
      for (final (id, change) in [
        ('t1', {'deleted_at': remote.nowText}),
        ('t2', {'list_id': 'list-other'}),
      ]) {
        final row = remote.serverTaskById(id)!;
        row
          ..addAll(change)
          ..['version'] = (row['version']! as int) + 1
          ..['changed_at'] = remote.nowText;
      }
      await bed.harness.engine.pull();
      await bed.harness.engine.idle();
    });
    await settle(tester, rounds: 10);
    expect(count(1), findsOneWidget);
    await press(tester, cs.a11ySelectionDelete);
    await advanceApp(tester, bed, undoNoticeDuration);
    expect(server(bed, 't3', 'deleted_at'), isNotNull);
    expect(server(bed, 't2', 'deleted_at'), isNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 삭제 대기 중인 줄은 선택 화면에 없고 「모두 선택」에 들지 않는다', (tester) async {
    final bed = await open(tester);
    await swipeDelete(tester, '장보기');
    await longPress(tester, '책 반납');
    expect(semantics(cs.a11ySelectRow('장보기')), findsNothing);
    await tester.tap(find.text(cs.selectAll));
    await settle(tester, rounds: 6);
    expect(count(2), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.6 A30 접은 묶음의 줄은 선택에서 빠져 개수가 보이는 것과 같다', (tester) async {
    final bed = await open(
      tester,
      seed: (bed) => bed.harness.remote.addTask({
        ...taskIn('d1', SyncHarness.inboxId, title: '끝난 일'),
        'status': 'completed',
        'completed_at': '2026-11-10T08:00:00.000000+00:00',
      }),
    );
    await longPress(tester, '장보기');
    await tester.tap(find.text(cs.selectAll));
    await settle(tester, rounds: 6);
    expect(count(4), findsOneWidget);
    await press(tester, str.a11yHeaderCollapse(cs.completedTitle));
    expect(count(3), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('§5.6 A36 결A7 「선택 날짜」 → 내일: 고른 것이 모두 내일이고 반복도 범위 창 없이', (tester) async {
    final bed = await open(
      tester,
      seed: (bed) => bed.harness.remote.addTask({
        ...taskIn('r1', SyncHarness.inboxId, title: '운동', sortOrder: 4),
        'repeat_rule': 'RRULE:FREQ=DAILY',
        'start_local': '2026-11-01T00:00',
        'is_all_day': true,
        'time_zone': 'Asia/Seoul',
        'repeat_basis': '2',
      }),
    );
    await longPress(tester, '장보기');
    await press(tester, cs.a11ySelectRow('운동'));
    await press(tester, cs.a11ySelectionDate);
    await tester.pumpAndSettle();
    await tester.tap(semantics('내일'));
    await tester.pumpAndSettle();
    await settle(tester, rounds: 12);
    expect(selecting(), findsNothing);
    expect('${server(bed, 't1', 'start_local')}', startsWith('2026-11-11'));
    expect('${server(bed, 'r1', 'start_local')}', startsWith('2026-11-11'));
    expect(server(bed, 'r1', 'repeat_rule'), 'RRULE:FREQ=DAILY');
    expect(server(bed, 't2', 'start_local'), isNull);
    await closeApp(tester, bed);
  });

  testWidgets('§5.6 「선택 날짜」를 닫으면 고른 것이 남고 아무것도 바꾸지 않는다', (tester) async {
    final bed = await open(tester);
    await longPress(tester, '장보기');
    await press(tester, cs.a11ySelectionDate);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await settle(tester, rounds: 6);
    expect(count(1), findsOneWidget);
    expect(server(bed, 't1', 'version'), 1);
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.11 A34 「선택 이동」은 고른 것을 대상 목록으로 옮긴다', (tester) async {
    final bed = await open(
      tester,
      seed: (bed) =>
          bed.harness.remote.addList(listRow('list-other', '장볼 곳')),
    );
    await longPress(tester, '장보기');
    await press(tester, cs.a11ySelectRow('책 반납'));
    await press(tester, cs.a11ySelectionMove);
    await tester.pumpAndSettle();
    await settle(tester, rounds: 10);
    await tester.pumpAndSettle();
    await tester.tap(find.text('장볼 곳').last);
    await tester.pumpAndSettle();
    await settle(tester, rounds: 12);
    expect(selecting(), findsNothing);
    expect(server(bed, 't1', 'list_id'), 'list-other');
    expect(server(bed, 't2', 'list_id'), 'list-other');
    await closeApp(tester, bed);
  });

  /// 다른 기기에서 지운 것을 당겨온다.
  Future<void> otherDeletes(
    WidgetTester tester,
    AppTestBed bed,
    List<String> ids,
  ) async {
    await tester.runAsync(() async {
      final remote = bed.harness.remote;
      bed.harness.clock.advance(const Duration(seconds: 5));
      for (final id in ids) {
        final row = remote.serverTaskById(id)!;
        row
          ..['deleted_at'] = remote.nowText
          ..['version'] = (row['version']! as int) + 1
          ..['changed_at'] = remote.nowText;
      }
      await bed.harness.engine.pull();
      await bed.harness.engine.idle();
    });
    await settle(tester, rounds: 10);
  }

  for (final gone in [1, 2]) {
    testWidgets('§5.11.11 결A14 이동 창을 연 사이 $gone개가 사라지면 그 수를 알린다', (tester) async {
      final bed = await open(
        tester,
        seed: (bed) =>
            bed.harness.remote.addList(listRow('list-other', '장볼 곳')),
      );
      await longPress(tester, '장보기');
      await press(tester, cs.a11ySelectRow('책 반납'));
      await press(tester, cs.a11ySelectionMove);
      await tester.pumpAndSettle();
      await settle(tester, rounds: 10);
      await tester.pumpAndSettle();
      await otherDeletes(tester, bed, ['t1', if (gone == 2) 't2']);
      await tester.tap(find.text('장볼 곳').last);
      await tester.pumpAndSettle();
      await settle(tester, rounds: 12);
      expect(find.text('$gone개의 작업을 바꾸지 못했습니다.'), findsOneWidget);
      expect(
        server(bed, 't2', 'list_id'),
        gone == 2 ? SyncHarness.inboxId : 'list-other',
      );
      await closeApp(tester, bed);
    });

    testWidgets('§5.6 결A14 날짜 창을 연 사이 $gone개가 사라지면 그 수를 알린다', (tester) async {
      final bed = await open(tester);
      await longPress(tester, '장보기');
      await press(tester, cs.a11ySelectRow('책 반납'));
      await press(tester, cs.a11ySelectionDate);
      await tester.pumpAndSettle();
      await otherDeletes(tester, bed, ['t1', if (gone == 2) 't2']);
      await tester.tap(semantics('내일'));
      await tester.pumpAndSettle();
      await settle(tester, rounds: 12);
      expect(find.text('$gone개의 작업을 바꾸지 못했습니다.'), findsOneWidget);
      expect(
        server(bed, 't2', 'start_local'),
        gone == 2 ? isNull : isNotNull,
      );
      await closeApp(tester, bed);
    });
  }

  testWidgets('§5.11.7 A7 선택 모드에서 ↶ 는 아래 줄을 가리지 않는다', (tester) async {
    final bed = await open(tester, size: const Size(1400, 900));
    await swipeDelete(tester, '장보기');
    await longPress(tester, '책 반납');
    final undo = tester.getRect(semantics(str.a11yUndo));
    final all = tester.getRect(find.text(cs.selectAll));
    expect(undo.overlaps(all), isFalse);
    await advanceApp(tester, bed, undoNoticeDuration);
    await closeApp(tester, bed);
  });
}
