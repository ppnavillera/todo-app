import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/features/common/confirm_dialogs.dart';

/// 단추를 누르면 [open] 을 부르고 결과를 [results] 에 담는다.
Future<List<bool>> _host(
  WidgetTester tester,
  Future<bool> Function(BuildContext) open,
) async {
  final results = <bool>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(await open(context)),
          child: const Text('열기'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
  return results;
}

Future<void> _press(WidgetTester tester, String text) async {
  await tester.tap(find.widgetWithText(TextButton, text));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('§5.11.8 6B A64 휴지통 비우기 창의 글은 `6-14` 그대로, 취소·확인', (tester) async {
    final results = await _host(tester, confirmEmptyTrash);
    expect(find.text('휴지통 비우기'), findsOneWidget);
    expect(find.text('그 내용은 영구히 삭제될 것이다. 휴지통을 비우시겠습니까?'), findsOneWidget);
    await _press(tester, '취소');
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await _press(tester, '확인');
    expect(results, [false, true]);
  });

  testWidgets('§5.11.8 6B A62 영구 삭제 1개: 원본 글, 빨간 「삭제」', (tester) async {
    final results = await _host(
      tester,
      (c) => confirmPurge(c, count: 1, note: false),
    );
    expect(find.text('영구 삭제'), findsOneWidget);
    expect(find.text('해당 할 일은 영원히 삭제됩니다. 정말 이 할 일을 삭제하시겠습니까?'), findsOneWidget);
    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, '삭제'),
    );
    // `6-14a` 에서 읽은 색.
    expect(button.style!.foregroundColor!.resolve({}), const Color(0xFFF2262E));
    await _press(tester, '삭제');
    expect(results, [true]);
  });

  testWidgets('§5.11.8 6B A63 여러 개·노트의 글', (tester) async {
    await _host(tester, (c) => confirmPurge(c, count: 3, note: false));
    expect(find.text('3개의 작업을 삭제하시겠습니까?'), findsOneWidget);
    await _press(tester, '취소');
    await _host(tester, (c) => confirmPurge(c, count: 1, note: true));
    expect(find.text('이 노트는 영구히 지워질 것이다. 삭제하시겠습니까?'), findsOneWidget);
  });

  testWidgets('§5.11.7 선택 삭제 50개 확인, 바깥을 누르면 취소', (tester) async {
    final results = await _host(tester, (c) => confirmBulkDelete(c, count: 50));
    expect(find.text('50개의 작업을 삭제하시겠습니까?'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(results, [false]);
  });

  testWidgets('§5.8 6B A79 첨부 삭제 확인 (`26`)', (tester) async {
    final results = await _host(tester, confirmAttachmentDelete);
    expect(find.text('삭제 확인'), findsOneWidget);
    expect(find.text('정말 해당 파일을 삭제하시겠습니까?'), findsOneWidget);
    await _press(tester, '삭제');
    expect(results, [true]);
  });

  testWidgets('§5.11.8 `6-14`·`6-14a` 확인 창의 높이는 원본과 같이 약 173dp', (
    tester,
  ) async {
    final fonts = FontLoader(appFontFamily);
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      fonts.addFont(
        Future.value(
          ByteData.sublistView(
            File(
              'assets/fonts/NotoSansKR/NotoSansKR-$weight.otf',
            ).readAsBytesSync(),
          ),
        ),
      );
    }
    await fonts.load();
    // 캡처와 같은 화면 (1080×2205, 2.625).
    tester.view.physicalSize = const Size(1080, 2205);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    Size dialog() => tester.getSize(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Material),
          )
          .first,
    );
    for (final open in <Future<bool> Function(BuildContext)>[
      confirmEmptyTrash,
      (c) => confirmPurge(c, count: 1, note: false),
    ]) {
      await _host(tester, open);
      expect(dialog().height, closeTo(173.5, 3));
      expect(dialog().width, closeTo(367.5, 1));
      // 눌리는 높이는 48 을 지킨다.
      expect(
        tester.getSize(find.widgetWithText(TextButton, '취소')).height,
        greaterThanOrEqualTo(48),
      );
      await _press(tester, '취소');
    }
  });
}
