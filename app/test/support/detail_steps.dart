import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/task_detail/checklist_section.dart';

import 'app_harness.dart';
import 'detail_engine.dart';
import 'menu_steps.dart';
import 'rows.dart';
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

/// 체크리스트·속성 위젯 테스트용: 서버 R9·R10 흉내와 한도 행이 있는 상태로 앱을 연다 (4B-1 단계 4·5).
/// 기본 데이터는 [openDetailApp] 과 같다. [seed] 로 서버 행을 더한다.
Future<AppTestBed> openChecklistApp(
  WidgetTester tester, {
  bool pro = false,
  int freeItems = 19,
  int freeTasks = 99,
  Size size = const Size(500, 900),
  void Function(AppTestBed bed)? seed,
  LocalStore? store,
}) async {
  late SyncHarness h;
  await tester.runAsync(() async {
    h = await detailEngineHarness(
      pro: pro,
      freeItems: freeItems,
      freeTasks: freeTasks,
      seedInbox: false,
      store: store,
    );
  });
  return openDetailApp(tester, size: size, harness: h, seed: seed);
}

/// 서버에 체크리스트 할 일(항목은 제목 목록, `done` 은 체크된 항목의 색인)을 더한다. 앱을 열기 전에 [seed] 안에서 부른다.
void seedChecklistTask(
  AppTestBed bed,
  String id,
  String title,
  List<String> items, {
  Set<int> done = const {},
  String listId = SyncHarness.inboxId,
  double sortOrder = 9,
}) {
  bed.harness.remote.addTask({
    ...taskIn(
      id,
      listId,
      title: title,
      sortOrder: sortOrder,
      kind: 'checklist',
    ),
  });
  for (var i = 0; i < items.length; i++) {
    bed.harness.remote.tables['checklist_items']!.add(
      tableRow(
        'checklist_items',
        '$id-i$i',
        changedAt: '2026-11-10T09:00:0${i % 9}.000000+00:00',
        extra: {
          'task_id': id,
          'title': items[i],
          'is_checked': done.contains(i),
          'sort_order': i + 1.0,
        },
      ),
    );
  }
  if (done.isNotEmpty) {
    final task = bed.harness.remote.serverTaskById(id)!;
    task['progress'] = (done.length * 100 / items.length).floor();
    if (done.length == items.length) {
      task['status'] = 'completed';
    }
  }
}

/// 체크리스트 칸의 항목 글 칸 (항목 추가 칸은 빼고, 보이는 순서대로).
Finder get itemFields => find.descendant(
  of: find.byType(ChecklistSection),
  matching: find.byType(TextField),
);

/// 보이는 항목 제목들 (항목 추가 칸은 마지막이라 뺀다).
List<String> itemTitles(WidgetTester tester) {
  final fields = tester.widgetList<TextField>(itemFields).toList();
  if (fields.isEmpty) {
    return const [];
  }
  return [for (final f in fields.take(fields.length - 1)) f.controller!.text];
}
