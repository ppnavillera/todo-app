import 'dart:ui' show Tristate;

import 'package:flutter/material.dart' show EditableText, IconButton;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/errors/error_messages.dart';

import '../../support/app_harness.dart';
import '../../support/detail_steps.dart';
import '../../support/menu_steps.dart';
import '../../support/sync_harness.dart';

/// 부모 연결 화면 (spec §5.5 「부모 연결」·F5 7, §7.6 `parentId`, 원본 화면 `22`, 4B-2 A30·A31, H-s).
/// 후보는 로컬 DB 에서 같은 규칙으로 찾는다 (Q121 (1)).
void main() {
  Future<void> tapAt(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  /// 기본 데이터(t1 장보기·t2 책 반납·t3 메모 노트)에 더해: t1 의 하위 c1(조사)·손자 g1(비교), 다른 목록 「업무」의 후보, 제외 대상들,
  /// 조상이 3개인 d3 (d0←d1←d2←d3).
  void seed(AppTestBed b) {
    b.harness.remote
      ..addList(listRow('l-work', '업무', sortOrder: 1))
      ..addList(listRow('l-closed', '보관함', closed: true, sortOrder: 2))
      ..addTask(taskIn('c1', SyncHarness.inboxId, title: '조사', parentId: 't1'))
      ..addTask(taskIn('g1', SyncHarness.inboxId, title: '비교', parentId: 'c1'))
      ..addTask(
        taskIn(
          'p1',
          'l-work',
          title: '프로젝트',
          sortOrder: 1,
          start: '2026-11-10',
        ),
      )
      ..addTask(taskIn('p2', 'l-work', title: 'Report', sortOrder: 2))
      ..addTask(taskIn('x-done', 'l-work', title: '끝난 일', status: 'completed'))
      ..addTask(taskIn('x-closed', 'l-closed', title: '보관된 일'))
      ..addTask({
        ...taskIn('x-trash', SyncHarness.inboxId, title: '지운 일'),
        'deleted_at': '2026-11-10T08:30:00.000000+00:00',
      })
      ..addTask(taskIn('d0', 'l-work', title: '깊이0', sortOrder: 5))
      ..addTask(taskIn('d1', 'l-work', title: '깊이1', parentId: 'd0'))
      ..addTask(taskIn('d2', 'l-work', title: '깊이2', parentId: 'd1'))
      ..addTask(taskIn('d3', 'l-work', title: '깊이3', parentId: 'd2'));
  }

  Future<AppTestBed> openApp(
    WidgetTester tester, {
    Size size = const Size(500, 900),
  }) => openDetailApp(tester, size: size, seed: seed);

  Future<void> openScreen(WidgetTester tester, String taskTitle) async {
    await openRow(tester, taskTitle);
    await tapAt(tester, semantics('상세 더보기'));
    await tapAt(tester, semantics('부모 작업 연결'));
  }

  Future<Map<String, Object?>> localTask(
    WidgetTester tester,
    AppTestBed bed,
    String id,
  ) async => (await tester.runAsync(() => bed.harness.localTask(id)))!;

  bool confirmEnabled(WidgetTester tester) =>
      tester
          .widget<IconButton>(
            find.descendant(
              of: semantics('부모 연결 확인'),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed !=
      null;

  Finder candidate(String title) => semantics('부모 후보 $title');

  for (final (frame, size) in const [
    ('아래 시트(500)', Size(500, 900)),
    ('오른쪽 패널(1400)', Size(1400, 900)),
  ]) {
    group('§5.5 A30 부모 연결 화면 $frame', () {
      testWidgets('§5.5 A30 머리(✕·제목·✓ 회색)·검색 칸·「다른 상위 작업 연결」 머리 글이 있다', (
        tester,
      ) async {
        final bed = await openApp(tester, size: size);
        await openScreen(tester, '장보기');
        expect(semantics('부모 연결 화면'), findsOneWidget);
        expect(semantics('부모 연결 닫기'), findsOneWidget);
        expect(semantics('부모 연결 확인'), findsOneWidget);
        expect(semantics('부모 검색'), findsWidgets);
        expect(find.text('부모 작업 연결'), findsWidgets);
        expect(find.text('다른 상위 작업 연결'), findsOneWidget);
        expect(find.text('검색'), findsOneWidget);
        expect(confirmEnabled(tester), isFalse);
        await closeApp(tester, bed);
      });

      testWidgets(
        '§7.6 A30 후보는 모든 목록의 미완료 할 일이고 자기·자손·노트·휴지통·보관 목록·완료된 것은 없다 (조상은 있다)',
        (tester) async {
          final bed = await openApp(tester, size: size);
          await openScreen(tester, '장보기');
          for (final name in ['책 반납', '프로젝트', 'Report', '깊이0', '깊이3']) {
            expect(candidate(name), findsOneWidget, reason: name);
          }
          for (final name in [
            '장보기',
            '조사',
            '비교',
            '메모',
            '끝난 일',
            '보관된 일',
            '지운 일',
          ]) {
            expect(candidate(name), findsNothing, reason: name);
          }
          expect(find.text('업무'), findsWidgets, reason: '목록 이름이 보조 글자로 보인다');
          await closeApp(tester, bed);
        },
      );

      testWidgets('§7.6 A30 조상은 후보에 있다 (하위에서 연 상세의 부모)', (tester) async {
        final bed = await openApp(tester, size: size);
        await openRow(tester, '장보기');
        await tapAt(tester, semantics('하위 조사 열기'));
        await tapAt(tester, semantics('상세 더보기'));
        await tapAt(tester, semantics('부모 작업 연결'));
        expect(candidate('장보기'), findsOneWidget);
        expect(candidate('조사'), findsNothing);
        expect(candidate('비교'), findsNothing, reason: '자손');
        await closeApp(tester, bed);
      });

      testWidgets('§7.6 A30 제목 일부로 거르고 대소문자를 가리지 않는다', (tester) async {
        final bed = await openApp(tester, size: size);
        await openScreen(tester, '장보기');
        await tester.enterText(
          find.descendant(
            of: semantics('부모 검색'),
            matching: find.byType(EditableText),
          ),
          'rEPo',
        );
        await settle(tester);
        expect(candidate('Report'), findsOneWidget);
        expect(candidate('프로젝트'), findsNothing);
        await closeApp(tester, bed);
      });

      testWidgets(
        '§5.5 A30 H-s 후보를 누르면 고른 표시만 되고 연결되지 않는다 (한 번에 하나, 다시 누르면 해제)',
        (tester) async {
          final bed = await openApp(tester, size: size);
          await openScreen(tester, '장보기');
          await tapAt(tester, candidate('프로젝트'));
          expect(confirmEnabled(tester), isTrue);
          expect(
            tester.getSemantics(candidate('프로젝트')).flagsCollection.isSelected,
            Tristate.isTrue,
          );
          expect((await localTask(tester, bed, 't1'))['parent_id'], isNull);
          await tapAt(tester, candidate('책 반납'));
          expect(
            bed.harness.remote.serverTaskById('t1')!['parent_id'],
            isNull,
            reason: '서버 parent_id 불변',
          );
          await tapAt(tester, candidate('책 반납'));
          expect(confirmEnabled(tester), isFalse, reason: '해제하면 ✓ 가 꺼진다');
          await closeApp(tester, bed);
        },
      );

      testWidgets('§5.5 A30 ✕·Esc 는 연결 없이 닫고 상세는 남는다', (tester) async {
        final bed = await openApp(tester, size: size);
        await openScreen(tester, '장보기');
        await tapAt(tester, candidate('프로젝트'));
        await tapAt(tester, semantics('부모 연결 닫기'));
        expect(semantics('부모 연결 화면'), findsNothing);
        expect(detailRoot, findsOneWidget);
        expect((await localTask(tester, bed, 't1'))['parent_id'], isNull);
        await tapAt(tester, semantics('상세 더보기'));
        await tapAt(tester, semantics('부모 작업 연결'));
        await pressEscape(tester);
        expect(semantics('부모 연결 화면'), findsNothing);
        expect(detailRoot, findsOneWidget);
        expect((await localTask(tester, bed, 't1'))['parent_id'], isNull);
        await closeApp(tester, bed);
      });
    });
  }

  testWidgets('§5.5 A30 시스템 뒤로가기는 연결 없이 화면만 닫는다', (tester) async {
    final bed = await openApp(tester);
    await openScreen(tester, '장보기');
    await tapAt(tester, candidate('프로젝트'));
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    expect(semantics('부모 연결 화면'), findsNothing);
    expect(detailRoot, findsOneWidget);
    expect((await localTask(tester, bed, 't1'))['parent_id'], isNull);
    await closeApp(tester, bed);
  });

  testWidgets(
    '§5.5 §7.6 A31 ✓: 먼저 저장하고, 다른 목록의 부모면 자기와 자손이 부모의 목록으로 함께 옮겨지며 parent_id 가 바뀐다 (H-k)',
    (tester) async {
      final bed = await openApp(tester);
      await openRow(tester, '장보기');
      await tester.enterText(detailTitleField, '장보기 고침');
      await tester.pump();
      await tapAt(tester, semantics('상세 더보기'));
      await tapAt(tester, semantics('부모 작업 연결'));
      await tapAt(tester, candidate('프로젝트'));
      await tapAt(tester, semantics('부모 연결 확인'));
      expect(semantics('부모 연결 화면'), findsNothing);
      final t1 = await localTask(tester, bed, 't1');
      expect(t1['title'], '장보기 고침', reason: '먼저 저장');
      expect(t1['parent_id'], 'p1');
      for (final id in ['t1', 'c1', 'g1']) {
        expect(
          (await localTask(tester, bed, id))['list_id'],
          'l-work',
          reason: id,
        );
      }
      await tester.runAsync(() => bed.harness.engine.flush(force: true));
      await settle(tester);
      expect(bed.harness.remote.serverTaskById('t1')!['parent_id'], 'p1');
      expect(bed.harness.remote.serverTaskById('g1')!['list_id'], 'l-work');
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.5 A31 같은 목록의 부모면 목록은 그대로이고 parent_id 만 바뀐다', (tester) async {
    final bed = await openApp(tester);
    await openScreen(tester, '장보기');
    await tapAt(tester, candidate('책 반납'));
    await tapAt(tester, semantics('부모 연결 확인'));
    final t1 = await localTask(tester, bed, 't1');
    expect(t1['parent_id'], 't2');
    expect(t1['list_id'], SyncHarness.inboxId);
    await closeApp(tester, bed);
  });

  testWidgets(
    '§5.5 A31 깊이 5 검사: 조상 3개인 후보에 하위가 있는 할 일을 붙이면 ✓ 에서 안내로 막히고 화면은 열린 채 바뀌는 것이 없다',
    (tester) async {
      final bed = await openApp(tester);
      await openScreen(tester, '장보기'); // 장보기→조사→비교: 높이 3
      await tapAt(tester, candidate('깊이3'));
      await tapAt(tester, semantics('부모 연결 확인'));
      expect(semantics('부모 연결 화면'), findsOneWidget);
      expect(find.text(depthRejectionText), findsOneWidget);
      expect(
        semantics('상세 안내'),
        findsOneWidget,
        reason: '§5.5 A32 막힘 안내의 접근성 이름은 「상세 안내」 다 (웹 getByRole 로 찾는 이름)',
      );
      expect(confirmEnabled(tester), isTrue, reason: '✓ 는 그대로');
      final t1 = await localTask(tester, bed, 't1');
      expect(t1['parent_id'], isNull);
      expect(t1['list_id'], SyncHarness.inboxId);
      await closeApp(tester, bed);
    },
  );

  testWidgets('§5.5 A31 경계: 하위 없는 할 일은 조상 3개인 후보에 붙일 수 있다', (tester) async {
    final bed = await openApp(tester);
    await openScreen(tester, '책 반납');
    await tapAt(tester, candidate('깊이3'));
    await tapAt(tester, semantics('부모 연결 확인'));
    expect(semantics('부모 연결 화면'), findsNothing);
    expect((await localTask(tester, bed, 't2'))['parent_id'], 'd3');
    await closeApp(tester, bed);
  });

  testWidgets('§5.5 Q120 (2) 노트의 ⋮ 시트에는 「부모 작업 연결」 줄이 없다', (tester) async {
    final bed = await openApp(tester);
    await openRow(tester, '메모');
    await tapAt(tester, semantics('상세 더보기'));
    expect(find.text('부모 작업 연결'), findsNothing);
    await closeApp(tester, bed);
  });
}
