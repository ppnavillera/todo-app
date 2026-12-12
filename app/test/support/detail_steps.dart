import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/remote/remote.dart';

import 'app_harness.dart';
import 'menu_steps.dart';
import 'sync_harness.dart';

/// 상세 화면 위젯 테스트용 도우미 (4B-1 단계 2·3). 기본함에 할 일 몇 개를 넣고 앱을 연다.
/// 기본 데이터: `t1` 「장보기」(본문 「우유」), `t2` 「책 반납」, `t3` 「메모」(노트).
Future<AppTestBed> openDetailApp(
  WidgetTester tester, {
  Size size = const Size(500, 900),
  void Function(AppTestBed bed)? seed,
  SyncHarness? harness,
}) {
  return openMenuApp(
    tester,
    size: size,
    harness: harness,
    seed: (bed) {
      bed.harness.remote
        ..addTask({
          ...taskIn('t1', SyncHarness.inboxId, title: '장보기', sortOrder: 1),
          'content': '우유',
        })
        ..addTask(
          taskIn('t2', SyncHarness.inboxId, title: '책 반납', sortOrder: 2),
        )
        ..addTask(
          taskIn(
            't3',
            SyncHarness.inboxId,
            title: '메모',
            sortOrder: 3,
            kind: 'note',
          ),
        );
      seed?.call(bed);
    },
  );
}

/// 행 제목 영역(접근성 이름 `{제목} 열기`)을 눌러 상세를 연다.
Future<void> openRow(WidgetTester tester, String title) async {
  await tester.tap(semantics('$title 열기'));
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500)); // 열리는 전환이 끝나게
  await settle(tester);
}

/// 상세 루트 노드 (`할 일 상세`).
Finder get detailRoot => semantics('할 일 상세');

/// 상세 제목 칸 (`상세 제목`)·본문 칸 (`상세 본문`)의 글 칸.
Finder get detailTitleField =>
    find.descendant(of: semantics('상세 제목'), matching: find.byType(TextField));
Finder get detailBodyField =>
    find.descendant(of: semantics('상세 본문'), matching: find.byType(TextField));

/// 시계를 [by] 만큼 돌리고(가짜 시계·가짜 예약 실행기) 화면이 가라앉게 한다.
Future<void> advanceApp(
  WidgetTester tester,
  AppTestBed bed,
  Duration by,
) async {
  bed.harness.scheduler.advance(by);
  await settle(tester);
}

/// Esc 로 닫는다.
Future<void> pressEscape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester);
}

/// 서버 행 한 건에 값을 덮어쓴 복사본.
JsonRow withFields(JsonRow row, Map<String, Object?> fields) => {
  ...row,
  ...fields,
};
