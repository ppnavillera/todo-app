import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/data/remote/remote.dart';
import 'package:todo_app/features/menu/menu_panel.dart';

import 'app_harness.dart';
import 'rows.dart';
import 'sync_harness.dart';

/// 메뉴·목록 화면 위젯 테스트용 도우미 (4A-1 단계 3). 서버 행을 넣고 앱을 연다.
/// [seed] 는 `tester.runAsync` 안에서 불린다 (가짜 원격 채우기).
Future<AppTestBed> openMenuApp(
  WidgetTester tester, {
  void Function(AppTestBed bed)? seed,
  Size? size,
  SyncHarness? harness,
  Future<String?> Function()? readTimeZoneName,
}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final bed = AppTestBed(signedInUserId: 'user-a', harness: harness)
    ..readTimeZoneName = readTimeZoneName;
  await tester.runAsync(() async {
    bed.harness.remote.addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'));
    seed?.call(bed);
  });
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return bed;
}



/// 일반 목록 서버 행.
JsonRow listRow(String id, String name, {String? groupId, bool closed = false, double sortOrder = 0}) => {
  ...serverList(id: id, changedAt: '2026-11-10T08:00:0${id.length % 9}.000000+00:00', name: name, isInbox: false),
  'group_id': groupId,
  'is_closed': closed,
  'sort_order': sortOrder,
};

/// 오늘로 넣는 할 일 (시작 날짜 = 시계의 날짜, `SyncHarness` 시계는 2026-11-10).
JsonRow taskIn(String id, String listId, {String title = '제목', double sortOrder = 0, String? start, String kind = 'text', String? parentId, String status = 'open', List<String> tags = const []}) => {
  ...serverTask(id: id, changedAt: '2026-11-10T09:00:0${id.length % 9}.000000+00:00', title: title, listId: listId, sortOrder: sortOrder),
  'start_local': start,
  'kind': kind,
  'parent_id': parentId,
  'status': status,
  'tags': tags,
};

/// 설정 행 (`smartListVisibility` 값 맵).
JsonRow settingsRow(Map<String, String> visibility) =>
    tableRow('user_settings', 's1', changedAt: '2026-11-10T08:00:09.000000+00:00', extra: {'data': {'smartListVisibility': visibility}});

/// 메뉴 줄 (메뉴 패널 안의 글자). 화면 제목과 겹치지 않게 패널 안에서만 찾는다.
Finder menuLine(String name) => find.descendant(of: find.byType(MenuPanel), matching: find.text(name));

/// 메뉴 줄의 개수 글자: 그 줄의 접근성 노드 옆 `개수 n` 노드를 읽는다.
Finder menuCountOf(WidgetTester tester, int count) => find.bySemanticsLabel('개수 $count');

/// 여섯 개 중 한 줄이 그려졌는가.
bool hasLine(String name) => menuLine(name).evaluate().isNotEmpty;

/// 메뉴 줄 글자들의 위(y) 위치 순서.
List<String> lineOrder(WidgetTester tester, List<String> names) {
  final present = [for (final n in names) if (hasLine(n)) n];
  present.sort((a, b) => tester.getTopLeft(menuLine(a)).dy.compareTo(tester.getTopLeft(menuLine(b)).dy));
  return present;
}


/// 메뉴 줄 오른쪽의 개수 글자 (그 줄의 글자와 같은 줄에 있다).
String? countOf(WidgetTester tester, String name) {
  final row = find.ancestor(of: menuLine(name), matching: find.byType(Row)).first;
  final texts = [for (final t in tester.widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))) t.data];
  return texts.length > 1 ? texts.last : null;
}

/// 메뉴 줄이 고른 줄(강조)인가.
bool isSelectedLine(WidgetTester tester, String name) {
  final node = tester.getSemantics(find.bySemanticsLabel('메뉴 $name'));
  return node.flagsCollection.isSelected == Tristate.isTrue;
}
