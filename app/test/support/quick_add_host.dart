import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/quick_add/draft.dart';
import 'package:todo_app/features/quick_add/quick_add.dart';
import 'package:todo_app/platform/input_focus/input_focus.dart';

import 'app_harness.dart';
import 'memory_local_store.dart';

/// 빠른 추가 창만 따로 띄우는 시험 자리 (4B-3 단계 1): 화면 크기·태그·포커스 되돌리기 가짜·키보드 높이를 고른다.
/// 앱 전체를 올리지 않으므로 창이 열린 채 입력 칸·후보 카드·시트 위치를 정확히 잰다.
class QuickAddHost {
  QuickAddHost({
    required this.store,
    required this.drafts,
    required this.submitted,
  });

  final MemoryLocalStore store;
  final QuickAddDrafts drafts;

  /// 보내기로 넘어온 글.
  final List<String> submitted;

  /// 창이 닫혔는지 (닫힐 때 값이 정해진다).
  bool closed = false;
}

const Key quickAddHostOpenKey = Key('quick-add-host-open');

/// 창을 열고 움직임이 끝날 때까지 기다린다. [size] 가 600 이상이면 가운데 대화상자, 아니면 아래 시트다.
Future<QuickAddHost> openQuickAddHost(
  WidgetTester tester, {
  required Size size,
  List<String> tags = const ['home', 'work', '업무'],
  QuickAddFocusReturner? focusReturner,
  double keyboardHeight = 0,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboardHeight);
  addTearDown(tester.view.reset);

  final store = MemoryLocalStore();
  await tester.runAsync(() async {
    for (var i = 0; i < tags.length; i++) {
      await store.putRow('tags', {
        'id': 'tg$i',
        'name': tags[i],
        'deleted_at': null,
      });
    }
  });
  final host = QuickAddHost(
    store: store,
    drafts: QuickAddDrafts(),
    submitted: [],
  );
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              key: quickAddHostOpenKey,
              onPressed: () async {
                await showQuickAdd(
                  context,
                  wide: size.width >= 600,
                  store: store,
                  drafts: host.drafts,
                  focusReturner: focusReturner ?? returnFocusToTextField,
                  onSubmit: (text, _, _) async {
                    host.submitted.add(text);
                    return 'id';
                  },
                );
                host.closed = true;
              },
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(quickAddHostOpenKey));
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester);
  return host;
}

/// 시험이 끝나면 화면을 내려 남은 타이머를 비운다.
Future<void> closeQuickAddHost(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await settle(tester, rounds: 8);
}
