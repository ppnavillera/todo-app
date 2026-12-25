/// 날짜·반복 화면 시험이 함께 쓰는 틀: 고정 시계(2026-12-24 목 정오, 서울), 화면 크기, 창을 여는 단추.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:todo_app/core/clock/clock.dart';
import 'package:todo_app/core/clock/time_zone_database.dart';
import 'package:todo_app/core/clock/time_zones.dart';

DateTime d(int y, int m, int day, [int h = 0, int min = 0]) =>
    DateTime.utc(y, m, day, h, min);

final DateTime testNow = DateTime.utc(2026, 12, 24, 3);

/// 휴대폰·중간·넓은 폭 (계약 A22 의 세 폭).
const List<Size> screenSizes = [
  Size(360, 640),
  Size(800, 600),
  Size(1280, 800),
];

Clock testClock() => FakeClock(testNow);

TimeZones testZones() {
  ensureTimeZoneDatabase();
  final seoul = tz.getLocation('Asia/Seoul');
  return FakeTimeZones(appZone: seoul, deviceZone: seoul);
}

/// [open] 을 누르는 단추 하나짜리 앱을 띄우고 누른다. 닫힌 결과는 [results] 에 쌓인다.
Future<List<T?>> openFrom<T>(
  WidgetTester tester,
  Future<T?> Function(BuildContext context) open, {
  Size size = const Size(420, 900),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final results = <T?>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(await open(context)),
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
  return results;
}

/// 접근성 이름이 [label] 인 것을 누른다 (스크롤해 보이게 한 뒤).
Future<void> press(WidgetTester tester, String label) async {
  final finder = find.bySemanticsLabel(label);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
