import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';

import 'app_harness.dart';
import 'rows.dart';

Future<AppTestBed> openLogin(WidgetTester tester, {bool seedInbox = false}) async {
  final bed = AppTestBed();
  if (seedInbox) {
    await tester.runAsync(() async {
      bed.harness.remote.addList(serverList(id: 'list-inbox', changedAt: '2026-11-10T08:00:00.000000+00:00'));
    });
  }
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return bed;
}

Finder get field => find.byType(TextField);

Future<void> tapText(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(FilledButton, label));
  await settle(tester);
}

/// 첫 화면에서 「이메일로 로그인」 을 눌러 이메일 화면까지 간다.
Future<void> toEmailScreen(WidgetTester tester) async {
  await tester.tap(semantics('이메일로 로그인'));
  await settle(tester);
}

/// 이메일을 넣고 「다음」 까지 누른다.
Future<void> submitEmail(WidgetTester tester, String email) async {
  await tester.enterText(field, email);
  await tester.pump();
  await tapText(tester, '다음');
}

FilledButton buttonOf(WidgetTester tester, String label) => tester.widget<FilledButton>(find.widgetWithText(FilledButton, label));
