import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/swipe_steps.dart';

/// 닫히는 중·삭제를 준비하는 중의 조작 (6A D20, §5.11.7).

/// [gate] 가 있는 동안 로컬 트랜잭션이 기다린다: 저장이나 삭제 준비가 끝나기 전의 순간을 만든다.
class _SlowStore extends DriftLocalStore {
  _SlowStore() : super(AppDatabase(NativeDatabase.memory()));

  Completer<void>? gate;

  /// 이 제목의 행은 쓰지 못한다.
  String? broken;

  /// 있으면 두 번째 실패부터는 이것이 끝난 뒤에 실패한다.
  Completer<void>? slowFailure;
  int _failures = 0;

  @override
  Future<void> putRow(String table, JsonRow row) async {
    if (broken != null && row['title'] == broken) {
      if (_failures++ > 0) {
        await slowFailure?.future;
      }
      throw StateError('disk');
    }
    return super.putRow(table, row);
  }

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    await gate?.future;
    return super.transaction(action);
  }
}

Future<AppTestBed> _open(WidgetTester tester, Size size, {_SlowStore? store}) =>
    openChecklistApp(
      tester,
      size: size,
      store: store,
      seed: (bed) => bed.harness.remote
        ..installSetTaskStatus()
        ..installPurgeTasks(),
    );

/// 닫히는 움직임이 시작된 지 60ms.
Future<void> _startClosing(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 60));
}

Future<void> _later(WidgetTester tester) async {
  await settle(tester, rounds: 10);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester, rounds: 10);
}

Future<void> _press(WidgetTester tester, String label) async {
  await tester.tap(semantics(label));
  await _later(tester);
}

void _expectHome() {
  expect(semantics('책 반납 열기'), findsOneWidget, reason: '홈이 남아 있다');
  expect(detailRoot, findsNothing);
}

void main() {
  for (final (name, size) in [
    ('시트', const Size(500, 900)),
    ('팝업', const Size(900, 900)),
  ]) {
    testWidgets('§5.11.7 $name: 뒤로가기로 닫히는 중에 목록의 그 줄을 지워도 홈은 남는다', (
      tester,
    ) async {
      final bed = await _open(tester, size);
      await openRow(tester, '장보기');
      await _startClosing(tester);
      await swipeRow(tester, '장보기', -190);
      await tester.tap(semantics('장보기 바로 삭제'), warnIfMissed: false);
      await _later(tester);
      _expectHome();
      expect(semantics('되돌리기'), findsOneWidget);
      await advanceApp(tester, bed, undoNoticeDuration);
      expect(bed.harness.remote.serverTaskById('t1')!['deleted_at'], isNotNull);
      await closeApp(tester, bed);
    });

    for (final menu in ['삭제', '계획 취소']) {
      testWidgets('§5.11.7 $name: ⋮ 「$menu」의 저장이 끝나기 전에 뒤로가기 해도 홈은 남는다', (
        tester,
      ) async {
        final store = _SlowStore();
        final bed = await _open(tester, size, store: store);
        await openRow(tester, '장보기');
        await tester.tap(detailTitleField);
        await tester.pump();
        await tester.enterText(detailTitleField, '치던 제목');
        await tester.pump();
        await tester.tap(semantics('상세 더보기'));
        await _later(tester);
        store.gate = Completer<void>();
        await tester.tap(semantics(menu));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500)); // 메뉴가 닫힌다
        await _startClosing(tester);
        store.gate!.complete();
        store.gate = null;
        await _later(tester);
        _expectHome();
        await advanceApp(tester, bed, undoNoticeDuration);
        final row = bed.harness.remote.serverTaskById('t1')!;
        expect(row['title'], '치던 제목');
        // 누른 것은 버려지지 않는다.
        if (menu == '삭제') {
          expect(row['deleted_at'], isNotNull);
        } else {
          expect(row['status'], 'abandoned');
        }
        await closeApp(tester, bed);
      });
    }
  }

  for (final menu in ['삭제', '계획 취소']) {
    for (final fails in [false, true]) {
      testWidgets(
        '§5.11.7 ⋮ 「$menu」: 상세가 다 닫힌 뒤에 저장이 끝난다 (${fails ? '실패하면 하지 않고 알린다' : '성공하면 한다'})',
        (tester) async {
          final store = _SlowStore();
          final bed = await _open(tester, const Size(500, 900), store: store);
          await openRow(tester, '장보기');
          await tester.tap(detailTitleField);
          await tester.pump();
          await tester.enterText(detailTitleField, '치던 제목');
          await tester.pump();
          await tester.tap(semantics('상세 더보기'));
          await _later(tester);
          store.gate = Completer<void>();
          await tester.tap(semantics(menu));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          await tester.binding.handlePopRoute();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          expect(detailRoot, findsNothing);
          store.broken = fails ? '치던 제목' : null;
          store.gate!.complete();
          store.gate = null;
          await _later(tester);
          await advanceApp(tester, bed, undoNoticeDuration);
          final row = bed.harness.remote.serverTaskById('t1')!;
          if (fails) {
            expect(row['deleted_at'], isNull);
            expect(row['status'], 'open');
            expect(find.text(str.saveFailedNotice), findsOneWidget);
          } else if (menu == '삭제') {
            expect(row['deleted_at'], isNotNull);
            expect(row['title'], '치던 제목');
          } else {
            expect(row['status'], 'abandoned');
          }
          store.broken = null;
          await closeApp(tester, bed);
        },
      );
    }
  }

  testWidgets('§5.11.7 ⋮ 「삭제」: 제목 저장이 실패하고 뒤의 본문 저장이 성공해도 지우지 않는다', (
    tester,
  ) async {
    final store = _SlowStore();
    final bed = await _open(tester, const Size(500, 900), store: store);
    await openRow(tester, '장보기');
    await tester.tap(detailTitleField);
    await tester.pump();
    await tester.enterText(detailTitleField, '치던 제목');
    await tester.pump();
    await tester.tap(semantics('상세 더보기'));
    await _later(tester);
    // 제목의 첫 저장은 바로 실패하고, 다시 하는 저장은 실패하기 전에 오래 걸린다.
    store.broken = '치던 제목';
    store.slowFailure = Completer<void>();
    await tester.tap(semantics('삭제'));
    await _later(tester);
    await tester.tap(detailBodyField);
    await tester.pump();
    await tester.enterText(detailBodyField, '치던 본문');
    await tester.pump();
    await tester.binding.handlePopRoute(); // 본문만 담은 저장이 뒤에 선다
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(detailRoot, findsNothing);
    store.slowFailure!.complete();
    await _later(tester);
    await advanceApp(tester, bed, undoNoticeDuration);
    final row = bed.harness.remote.serverTaskById('t1')!;
    expect(row['content'], '치던 본문', reason: '뒤의 본문 저장은 성공했다');
    expect(row['title'], '장보기');
    expect(row['deleted_at'], isNull);
    expect(find.text(str.saveFailedNotice), findsOneWidget);
    store.broken = null;
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 ⋮ 「삭제」: 저장에 실패한 제목을 원래 글로 되돌렸으면 남은 글이 없어 지운다', (
    tester,
  ) async {
    final store = _SlowStore();
    final bed = await _open(tester, const Size(500, 900), store: store);
    await openRow(tester, '장보기');
    store.broken = '치던 제목';
    await tester.tap(detailTitleField);
    await tester.pump();
    await tester.enterText(detailTitleField, '치던 제목');
    await advanceApp(tester, bed, const Duration(seconds: 3)); // 자동 저장이 실패한다
    expect(find.text(str.saveFailedNotice), findsOneWidget);
    await tester.enterText(detailTitleField, '장보기');
    await advanceApp(tester, bed, const Duration(seconds: 3));
    await tester.pump(noticeToastDuration);
    await tester.tap(detailBodyField);
    await tester.pump();
    await tester.enterText(detailBodyField, '치던 본문');
    await tester.pump();
    await tester.tap(semantics('상세 더보기'));
    await _later(tester);
    store.gate = Completer<void>(); // 본문 저장이 끝나기 전에 뒤로간다
    await tester.tap(semantics('삭제'));
    await _later(tester);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(detailRoot, findsNothing);
    store.gate!.complete();
    store.gate = null;
    await _later(tester);
    expect(find.text(str.saveFailedNotice), findsNothing);
    expect(semantics('되돌리기'), findsOneWidget);
    await advanceApp(tester, bed, undoNoticeDuration);
    final row = bed.harness.remote.serverTaskById('t1')!;
    expect(row['title'], '장보기');
    expect(row['content'], '치던 본문');
    expect(row['deleted_at'], isNotNull);
    store.broken = null;
    await closeApp(tester, bed);
  });

  testWidgets('§5.11.7 삭제를 준비하는 동안 같은 줄을 눌러도 상세가 열리지 않는다', (tester) async {
    final store = _SlowStore();
    final bed = await _open(tester, const Size(500, 900), store: store);
    store.gate = Completer<void>();
    await swipeRow(tester, '장보기', -190);
    await tester.tap(semantics('장보기 바로 삭제'));
    await tester.pump();
    await openRow(tester, '장보기');
    expect(detailRoot, findsNothing);
    store.gate!.complete();
    store.gate = null;
    await _later(tester);
    expect(detailRoot, findsNothing);
    expect(semantics('되돌리기'), findsOneWidget);
    await _press(tester, '되돌리기');
    await openRow(tester, '장보기');
    expect(detailRoot, findsOneWidget, reason: '↶ 뒤에는 다시 열린다');
    await closeApp(tester, bed);
  });
}
