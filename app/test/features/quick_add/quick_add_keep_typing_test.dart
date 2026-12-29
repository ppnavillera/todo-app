import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/app/screen_strings.dart' as str;
import 'package:todo_app/core/rules/quick_add/draft.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';
import 'package:todo_app/features/quick_add/quick_add.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';
import 'package:todo_app/platform/input_focus/input_focus.dart';
import 'package:todo_app/platform/input_focus/input_focus_stub.dart' as stub;
import 'package:todo_app/platform/input_focus/web/input_focus_web.dart' as web;

import '../../support/app_harness.dart';
import '../../support/memory_local_store.dart';
import '../../support/menu_steps.dart';
import '../../support/quick_add_steps.dart';

/// 저장이 끝나기 전에 이어 친 글 (spec §5.7·§5.5, Q228·Q230, 3C 재검수 G1·G3). 저장이 몇 초 늦어도(큰 당겨오기 중) 친 글은
/// 칸에 들어가고, 보낸 것·이어 친 것·고른 날짜가 섞이거나 없어지지 않는다.
///
/// 글은 `enterText` 로 넣지 않는다: 칸을 다시 누르고 글을 통째로 바꿔, 포커스가 빠진 것과 보낸 글 뒤에 붙는 것을 가린다.
/// 입력 연결이 살아 있는 칸에 지금 글 뒤로 덧붙인다 ([Panel.type]).
class Panel {
  Panel(this.tester, this.drafts, this.date);

  final WidgetTester tester;
  final QuickAddDrafts drafts;
  final QuickAddDate date;

  /// 저장으로 넘어온 것.
  final calls = <(String, ScheduleDraft?)>[];
  final pending = <Completer<String?>>[];

  /// 다음에 열 때의 하위 할 일 창의 부모.
  QuickAddOrigin? origin;

  /// 창이 닫히며 돌려준 값.
  String? result;
  bool closed = false;

  /// 저장으로 넘어온 만들 할 일 ID.
  final ids = <String?>[];

  Future<String?> submit(String text, ScheduleDraft? schedule, String? taskId) {
    ids.add(taskId);
    calls.add((text, schedule));
    final done = Completer<String?>();
    pending.add(done);
    return done.future;
  }

  TextField get field => tester.widget<TextField>(quickAddField);

  String get text => field.controller!.text;

  /// 자판으로 [more] 를 친다. 포커스가 없으면 글자는 갈 곳이 없다.
  Future<void> type(String more) async {
    if (quickAddField.evaluate().isEmpty || !field.focusNode!.hasFocus) {
      return;
    }
    final next = field.controller!.text + more;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.length),
      ),
    );
    await tester.pump();
  }

  Future<void> enter() async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
  }

  /// [n] 번째 저장이 끝난다.
  Future<void> finish([int n = 0, String? id = 'id']) async {
    pending[n].complete(id);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
  }

  Future<void> esc() async {
    await closeQuickAddWithEsc(tester);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
  }
}

const Key _open = Key('open-quick-add');

ScheduleDraft day(int d) =>
    ScheduleDraft(date: DateSpec(start: DateTime(2026, 11, d), isAllDay: true));

Future<Panel> open(
  WidgetTester tester, {
  Size size = const Size(1400, 900),
  bool resultMode = false,
  Future<ScheduleDraft?> Function(BuildContext context)? pick,
  QuickAddDrafts? drafts,
  QuickAddOrigin? origin,
  QuickAddFocusReturner? focusReturner,
  QuickAddInputAction? inputAction,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final panel = Panel(
    tester,
    drafts ?? QuickAddDrafts(),
    QuickAddDate((context, _) async => pick?.call(context)),
  )..origin = origin;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            key: _open,
            onPressed: () async {
              panel.closed = false;
              panel.result = await showQuickAdd(
                context,
                wide: size.width >= 600,
                store: MemoryLocalStore(),
                drafts: panel.drafts,
                draftKey: resultMode
                    ? QuickAddDraftKey.subtask
                    : QuickAddDraftKey.general,
                resultMode: resultMode,
                date: panel.date,
                origin: panel.origin,
                onSubmit: panel.submit,
                focusReturner: focusReturner ?? returnFocusToTextField,
                inputAction: inputAction ?? keepTypingInputAction,
              );
              panel.closed = true;
            },
            child: const Text('열기'),
          ),
        ),
      ),
    ),
  );
  await reopen(tester);
  return panel;
}

Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 500));
  await tester.tap(finder);
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester);
}

Finder inSheet(String name) => find.descendant(
  of: find.byType(DateSheet),
  matching: find.bySemanticsLabel(name),
);

Future<void> reopen(WidgetTester tester) async {
  await tester.tap(find.byKey(_open));
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
  await settle(tester);
}

Future<void> done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await settle(tester, rounds: 8);
}

/// 「장보기」를 친다 (칸은 열릴 때 포커스를 가진다).
Future<void> send(Panel p, {bool button = false}) async {
  await p.type('장보기');
  if (button) {
    await p.tester.tap(quickAddSend);
    await p.tester.pump();
  } else {
    await p.enter();
  }
  await settle(p.tester);
}

void main() {
  for (final button in [false, true]) {
    testWidgets(
      '§5.7 Q230 저장 중에도 칸의 포커스와 입력 연결이 그대로다 · ${button ? '보내기 단추' : 'Enter'}',
      (tester) async {
        final p = await open(tester);
        await send(p, button: button);
        expect(p.calls.map((c) => c.$1), ['장보기']);
        expect(p.field.focusNode!.hasFocus, isTrue);
        expect(tester.testTextInput.hasAnyClients, isTrue);
        await p.finish();
        await done(tester);
      },
    );

    testWidgets(
      '§5.7 Q230 저장이 늦는 사이 친 다음 글만 칸에 남는다 · ${button ? '보내기 단추' : 'Enter'}',
      (tester) async {
        final p = await open(tester);
        await send(p, button: button);
        await p.type('세');
        await tester.pump(const Duration(seconds: 3));
        await p.type('탁소');
        expect(p.text, '세탁소');
        await p.finish();
        expect(p.text, '세탁소');
        expect(p.field.focusNode!.hasFocus, isTrue);
        await done(tester);
      },
    );
  }

  testWidgets('§5.7 한글 조합 중의 Enter: 글 전체를 한 번 보내고 비운 칸에 조합이 남지 않는다', (
    tester,
  ) async {
    final p = await open(tester);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '계란',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 1, end: 2),
      ),
    );
    await tester.pump();
    await p.enter();
    await settle(tester);
    expect(p.calls.map((c) => c.$1), ['계란']);
    expect(p.text, '');
    expect(tester.testTextInput.editingState!['text'], '');
    expect(tester.testTextInput.editingState!['composingBase'], -1);
    expect(p.field.focusNode!.hasFocus, isTrue);
    await p.finish();
    expect(p.text, '');
    expect(p.calls, hasLength(1));
    await p.esc();
    await done(tester);
  });

  // 접근성 켠 웹: 입력 연결을 닫았다 다시 열면 브라우저의 입력 요소가 떨어져 나가 친 글이 앱에 닿지 않는다 (R1·Q254).
  // 브라우저 포커스는 위젯 시험에서 볼 수 없어, 연결을 다시 열지 않는지를 본다.
  for (final (name, resultMode) in [('일반', false), ('하위 할 일', true)]) {
    testWidgets('§5.5 R1 접근성 켠 웹의 $name 창: Enter 가 입력 연결을 다시 열지 않는다', (
      tester,
    ) async {
      final p = await open(
        tester,
        resultMode: resultMode,
        inputAction: web.keepTypingInputAction,
      );
      await p.type('장보기');
      final configured = tester.testTextInput.setClientArgs!['inputAction'];
      tester.testTextInput.log.clear();

      await tester.testTextInput.receiveAction(
        TextInputAction.values.firstWhere((a) => '$a' == configured),
      );
      await tester.pump();

      final methods = [for (final c in tester.testTextInput.log) c.method];
      expect(methods, isNot(contains('TextInput.clearClient')));
      expect(methods, isNot(contains('TextInput.setClient')));
      expect(p.calls.single.$1, '장보기');
      expect(p.field.focusNode!.hasFocus, isTrue);
      await p.finish();
      await done(tester);
    });
  }

  testWidgets('§5.5 R1 접근성을 끈 웹·안드로이드의 자판 동작은 「완료」 그대로다', (tester) async {
    expect(
      web.keepTypingInputAction(semanticsEnabled: () => false),
      TextInputAction.done,
    );
    expect(
      web.keepTypingInputAction(semanticsEnabled: () => true),
      TextInputAction.unspecified,
    );
    expect(
      stub.keepTypingInputAction(semanticsEnabled: () => true),
      TextInputAction.done,
    );
  });

  testWidgets('§5.7 빈 칸의 Enter 는 전처럼 칸의 포커스를 놓는다', (tester) async {
    final p = await open(tester);
    await p.enter();
    await settle(tester);
    expect(p.field.focusNode!.hasFocus, isFalse);
    expect(p.calls, isEmpty);
    await done(tester);
  });

  testWidgets('§5.7 Q230 저장 중의 빈 Enter 는 포커스를 놓지 않는다: 이어 친 글이 남는다', (
    tester,
  ) async {
    final p = await open(tester);
    await send(p);
    await p.enter();
    await settle(tester);
    expect(p.field.focusNode!.hasFocus, isTrue);
    await p.type('세탁소');
    await p.finish();
    expect(p.text, '세탁소');
    await done(tester);
  });

  testWidgets('§5.7 Q230 저장 중에 Enter 를 또 쳐도 할 일은 하나다', (tester) async {
    final p = await open(tester);
    await send(p);
    await p.enter();
    await settle(tester);
    await p.finish();
    expect(p.calls, hasLength(1));
    await done(tester);
  });

  testWidgets('§5.7 Q230 저장 중에 다음 글과 Enter: 둘이 차례로, 섞이지 않는다', (tester) async {
    final p = await open(tester);
    await send(p);
    await p.type('세탁소');
    await p.enter();
    await settle(tester);
    await p.finish(0);
    await p.finish(1);
    expect(p.calls.map((c) => c.$1), ['장보기', '세탁소']);
    expect(p.text, '');
    await done(tester);
  });

  group('§5.7 저장이 늦게 실패하면 친 글이 모두 남는다', () {
    for (final more in [false, true]) {
      final want = more ? '장보기 세탁소' : '장보기';

      testWidgets('창이 열려 있음 · ${more ? '이어 친 글 있음' : '이어 친 글 없음'}', (
        tester,
      ) async {
        final p = await open(tester);
        p.date.chosen = day(11);
        await send(p);
        if (more) {
          await p.type('세탁소');
        }
        await p.finish(0, null);
        expect(p.text, want);
        expect(p.date.chosen?.date.start, DateTime(2026, 11, 11));
        await done(tester);
      });

      testWidgets('창을 닫은 뒤 · ${more ? '이어 친 글 있음' : '이어 친 글 없음'}', (
        tester,
      ) async {
        final p = await open(tester);
        p.date.chosen = day(11);
        await send(p);
        if (more) {
          await p.type('세탁소');
        }
        await p.esc();
        await p.finish(0, null);
        expect(p.drafts.restore(QuickAddDraftKey.general), want);
        expect(
          p.drafts.restoreSchedule(QuickAddDraftKey.general)?.date.start,
          DateTime(2026, 11, 11),
        );
        await done(tester);
      });

      testWidgets('닫고 다시 연 뒤 · ${more ? '이어 친 글 있음' : '이어 친 글 없음'}', (
        tester,
      ) async {
        final p = await open(tester);
        await send(p);
        await p.esc();
        await reopen(tester);
        if (more) {
          await p.type('세탁소');
        }
        await p.finish(0, null);
        expect(p.text, want);
        await p.esc();
        expect(p.drafts.restore(QuickAddDraftKey.general), want);
        await done(tester);
      });
    }

    testWidgets('차례로 보낸 둘이 모두 실패하면 보낸 순서로 남고, 그 뒤에 치던 글이 온다', (tester) async {
      final p = await open(tester);
      await send(p);
      await p.type('세탁소');
      await p.enter();
      await settle(tester);
      await p.type('우체국');
      await p.finish(0, null);
      await p.finish(1, null);
      expect(p.text, '장보기 세탁소 우체국');
      await done(tester);
    });
  });

  group('§5.7 날짜는 글과 함께 간다 (merge-5b-check 1번)', () {
    testWidgets('날짜가 다른 둘을 저장 중에 이어 보내면 각자의 날짜로 저장된다', (tester) async {
      final p = await open(tester);
      p.date.chosen = day(11);
      await send(p);
      expect(p.date.chosen, isNull);
      p.date.chosen = day(12);
      await p.type('세탁소');
      await p.enter();
      await settle(tester);
      await p.finish(0);
      await p.finish(1);
      expect([for (final c in p.calls) c.$2?.date.start?.day], [11, 12]);
      await done(tester);
    });

    testWidgets('날짜를 고른 뒤 보내고 이어 보내면 둘째는 날짜가 없다', (tester) async {
      final p = await open(tester);
      p.date.chosen = day(11);
      await send(p);
      await p.type('세탁소');
      await p.enter();
      await settle(tester);
      await p.finish(0);
      await p.finish(1);
      expect([for (final c in p.calls) c.$2?.date.start?.day], [11, null]);
      await done(tester);
    });

    testWidgets('저장 전에 닫으면 다시 열 때 다음 글만 있고 앞의 날짜는 없다', (tester) async {
      final p = await open(tester);
      p.date.chosen = day(11);
      await send(p);
      await p.type('세탁소');
      await p.esc();
      await p.finish();
      expect(p.drafts.restore(QuickAddDraftKey.general), '세탁소');
      expect(p.drafts.restoreSchedule(QuickAddDraftKey.general), isNull);
      await done(tester);
    });

    testWidgets('저장 중에 고른 다음 날짜는 저장이 끝나도 남는다', (tester) async {
      final p = await open(tester);
      p.date.chosen = day(11);
      await send(p);
      p.date.chosen = day(12);
      await p.finish();
      expect(p.date.chosen?.date.start?.day, 12);
      await done(tester);
    });
  });

  group('§5.5 Q228 하위 할 일 창 · Enter(✓)는 창을 열어 두고 다음 하위 할 일을 받는다', () {
    const line = 'abcdefghijklmnopqrstuvwxyzabcdefghijklmn'; // 40자

    for (final (name, size) in [
      ('아래 시트', const Size(500, 900)),
      ('가운데 대화상자', const Size(1400, 900)),
    ]) {
      for (final ms in [100, 200, 300]) {
        testWidgets(
          '§5.5 Q228 ✓ 뒤 ${ms}ms 간격으로 치는 사이 3초 걸린 저장이 끝나도 한 글자도 빠지지 않는다 · $name',
          (tester) async {
            final p = await open(tester, size: size, resultMode: true);
            await send(p);
            var waited = 0;
            for (var i = 0; i < line.length; i++) {
              await tester.pump(Duration(milliseconds: ms));
              waited += ms;
              if (waited >= 3000 && !p.pending[0].isCompleted) {
                p.pending[0].complete('id');
                await settle(tester);
              }
              await p.type(line[i]);
            }
            await settle(tester);
            expect(p.pending[0].isCompleted, isTrue, reason: '저장이 치는 중에 끝났다');
            expect(p.closed, isFalse);
            expect(p.text, line);
            expect(p.field.focusNode!.hasFocus, isTrue);
            expect(tester.testTextInput.hasAnyClients, isTrue);
            await p.enter();
            await settle(tester);
            expect(p.calls.map((c) => c.$1), ['장보기', line]);
            await p.finish(1);
            expect(p.text, '');
            expect(p.closed, isFalse);
            expect(p.field.focusNode!.hasFocus, isTrue);
            await p.esc();
            expect(p.closed, isTrue);
            expect(p.result, isNull, reason: '부모 상세에 남는다');
            await done(tester);
          },
        );
      }
    }

    testWidgets('§5.5 Q228 저장 중의 연속 Enter 는 줄마다 순서대로 만든다', (tester) async {
      final p = await open(tester, resultMode: true);
      await send(p);
      await p.type('세탁소');
      await p.enter();
      await settle(tester);
      await p.type('우체국');
      await p.enter();
      await settle(tester);
      expect(p.calls.map((c) => c.$1), ['장보기', '세탁소', '우체국']);
      expect(p.text, '');
      await p.finish(0);
      await p.finish(1);
      await p.finish(2);
      expect(p.closed, isFalse);
      await p.esc();
      await done(tester);
    });

    testWidgets('§5.5 Q228 저장에 실패하면 창은 열린 채 보낸 글과 이어 친 글이 남는다', (tester) async {
      final p = await open(tester, resultMode: true);
      await send(p);
      await p.type('세탁소');
      await p.finish(0, null);
      expect(p.closed, isFalse);
      expect(p.text, '장보기 세탁소');
      await p.esc();
      expect(p.drafts.restore(QuickAddDraftKey.subtask), '장보기 세탁소');
      await done(tester);
    });

    for (final (how, leave) in <(String, Future<void> Function(Panel))>[
      ('Esc', (p) => p.esc()),
      (
        '뒤로 가기',
        (p) async {
          await p.tester.binding.handlePopRoute();
          await settle(p.tester);
          await p.tester.pump(const Duration(seconds: 1));
          await settle(p.tester);
        },
      ),
    ]) {
      testWidgets('§5.5 Q228 저장 중에 $how 로 닫으면 이어 친 글은 다시 열 때 있다', (
        tester,
      ) async {
        final p = await open(tester, resultMode: true);
        await send(p);
        await p.type('세탁소');
        await leave(p);
        expect(p.closed, isTrue);
        expect(p.result, isNull);
        await p.finish();
        expect(p.drafts.restore(QuickAddDraftKey.subtask), '세탁소');
        await done(tester);
      });
    }

    testWidgets('§5.5 Q228 저장 중에 앱이 가려지면(홈) 이어 친 글을 적는다', (tester) async {
      final kept = <String, Map<String, String>?>{};
      final drafts = QuickAddDrafts()..save = kept.addAll;
      final p = await open(tester, resultMode: true, drafts: drafts);
      await send(p);
      await p.type('세탁소');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(kept['subtask']?['text'], '세탁소');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await p.finish();
      expect(p.closed, isFalse);
      expect(p.text, '세탁소');
      await p.esc();
      await done(tester);
    });

    testWidgets('§5.5 Q248 Enter 저장 중에 다음 글과 보내기 단추: 둘 다 만들고 둘째로 닫힌다', (
      tester,
    ) async {
      final p = await open(tester, resultMode: true);
      await send(p);
      await p.type('세탁소');
      await tester.tap(quickAddSend);
      await tester.pump();
      await settle(tester);
      expect(p.calls.map((c) => c.$1), ['장보기', '세탁소']);
      await p.finish(0, 'first');
      expect(p.closed, isFalse);
      await p.finish(1, 'second');
      expect(p.closed, isTrue);
      expect(p.result, 'second');
      await done(tester);
    });

    testWidgets('§5.5 Q248 앞서 Enter 로 보낸 것이 실패해도 단추 저장 중에는 더 만들지 않는다', (
      tester,
    ) async {
      final p = await open(tester, resultMode: true);
      await send(p);
      await p.type('세탁소');
      await tester.tap(quickAddSend);
      await tester.pump();
      await settle(tester);
      await p.finish(0, null);
      expect(p.text, '장보기');
      await p.enter();
      await settle(tester);
      expect(p.calls, hasLength(2));
      await p.finish(1, 'second');
      expect(p.closed, isTrue);
      expect(p.result, 'second');
      expect(p.drafts.restore(QuickAddDraftKey.subtask), '장보기');
      await done(tester);
    });

    for (final again in ['Enter', '보내기 단추']) {
      testWidgets('§5.5 Q248 보내기 단추 저장 중의 $again 는 더 만들지 않고 글이 남는다', (
        tester,
      ) async {
        final p = await open(tester, resultMode: true);
        await send(p, button: true);
        await p.type('세탁소');
        if (again == 'Enter') {
          await p.enter();
        } else {
          await tester.tap(quickAddSend);
          await tester.pump();
        }
        await settle(tester);
        expect(p.calls, hasLength(1));
        expect(p.text, '세탁소');
        await p.finish();
        expect(p.closed, isTrue);
        expect(p.drafts.restore(QuickAddDraftKey.subtask), '세탁소');
        await done(tester);
      });
    }
  });

  group('§5.5 Q248 하위 할 일 창 · 보내기 단추는 저장한 뒤 창을 닫는다', () {
    for (final (name, size) in [
      ('아래 시트', const Size(500, 900)),
      ('가운데 대화상자', const Size(1400, 900)),
    ]) {
      testWidgets('저장 중 친 글은 창이 닫힌 뒤 보관함에 있다 · $name', (tester) async {
        final p = await open(tester, size: size, resultMode: true);
        await send(p, button: true);
        await p.type('세탁소');
        await p.finish();
        expect(p.closed, isTrue);
        expect(p.result, 'id');
        expect(p.calls, hasLength(1));
        expect(p.drafts.restore(QuickAddDraftKey.subtask), '세탁소');
        await done(tester);
      });
    }

    for (final late in [false, true]) {
      testWidgets(
        '§5.5 Q248 웹의 늦은 포커스 되돌리기(60ms): ${late ? '저장이 늦으면 칸이 다시 잡는다' : '창이 닫히기 시작한 뒤에는 돌지 않는다'}',
        (tester) async {
          var returned = 0;
          // 웹 구현의 모양: 놓았다가 60ms 뒤에 다시 잡는다 (platform/input_focus/web).
          final p = await open(
            tester,
            resultMode: true,
            focusReturner:
                ({required focusNode, required controller, required cursor}) {
                  focusNode.unfocus();
                  return Timer(const Duration(milliseconds: 60), () {
                    returned++;
                    focusNode.requestFocus();
                  });
                },
          );
          await p.type('장보기');
          await tester.tap(quickAddSend);
          await tester.pump();
          if (late) {
            await tester.pump(const Duration(milliseconds: 100));
            expect(returned, 1);
            expect(p.field.focusNode!.hasFocus, isTrue);
          }
          p.pending[0].complete('id');
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(returned, late ? 1 : 0);
          await tester.pump(const Duration(seconds: 1));
          await settle(tester);
          expect(p.closed, isTrue);
          await done(tester);
        },
      );
    }

    testWidgets('§5.5 Q248 단추 저장이 늦게 실패하면 창은 열린 채 보낸 글과 이어 친 글이 남는다', (
      tester,
    ) async {
      final p = await open(tester, resultMode: true);
      await send(p, button: true);
      await p.type('세탁소');
      await p.finish(0, null);
      expect(p.closed, isFalse);
      expect(p.text, '장보기 세탁소');
      expect(p.field.focusNode!.hasFocus, isTrue);
      await p.esc();
      await done(tester);
    });

    testWidgets('저장 중에 Enter 를 또 쳐도 둘째를 만들지 않고 글이 남는다', (tester) async {
      final p = await open(tester, resultMode: true);
      await send(p, button: true);
      await p.type('세탁소');
      await p.enter();
      await settle(tester);
      expect(p.calls, hasLength(1));
      expect(p.text, '세탁소');
      await p.finish();
      expect(p.drafts.restore(QuickAddDraftKey.subtask), '세탁소');
      await done(tester);
    });

    testWidgets('저장 중에 연 날짜 창은 저장이 끝나도 닫히지 않고, 닫은 뒤에 하위 창이 닫힌다', (
      tester,
    ) async {
      final p = await open(
        tester,
        resultMode: true,
        pick: (context) => showDialog<ScheduleDraft>(
          context: context,
          builder: (context) => AlertDialog(
            content: TextButton(
              onPressed: () => Navigator.of(context).pop(day(12)),
              child: const Text('고르기'),
            ),
          ),
        ),
      );
      await send(p, button: true);
      await tester.tap(semantics('날짜'));
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      await p.finish();
      expect(find.text('고르기'), findsOneWidget);
      expect(p.closed, isFalse);
      await tester.tap(find.text('고르기'));
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(p.closed, isTrue);
      expect(p.result, 'id');
      await done(tester);
    });

    testWidgets('창을 닫는 중에 저장이 끝나도 아래 화면은 남는다', (tester) async {
      final p = await open(tester, resultMode: true);
      await send(p, button: true);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 30)); // 닫히는 중
      p.pending[0].complete('id');
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(find.byKey(_open), findsOneWidget);
      expect(quickAddField, findsNothing);
      expect(tester.takeException(), isNull);
      await done(tester);
    });
  });

  group('§5.5 Q228 되살아난 글이 어느 부모의 것인지 알린다', () {
    const a = (parentId: 'a', title: '이사 준비');
    const b = (parentId: 'b', title: '');
    final note = find.text('「이사 준비」에 추가하려던 글입니다.');

    Future<Panel> openA(WidgetTester tester) =>
        open(tester, resultMode: true, origin: a);

    Future<void> openUnder(Panel p, QuickAddOrigin origin) async {
      p.origin = origin;
      await reopen(p.tester);
    }

    testWidgets('Q251 어느 부모의 글인지 알리는 줄은 본문 글자색이다', (tester) async {
      final p = await openA(tester);
      await send(p, button: true);
      await p.type('세탁소');
      await p.finish();
      await openUnder(p, b);
      expect(tester.widget<Text>(note).style!.color, popupTextColor);
      await done(tester);
    });

    testWidgets('저장 중에 친 글: 다른 부모에서는 줄이 보이고 같은 부모에서는 없다', (tester) async {
      final p = await openA(tester);
      await send(p, button: true);
      await p.type('세탁소');
      await p.finish();
      await openUnder(p, a);
      expect(p.text, '세탁소');
      expect(note, findsNothing);
      await p.esc();
      await openUnder(p, b);
      expect(p.text, '세탁소');
      expect(note, findsOneWidget);
      await p.esc();
      await done(tester);
    });

    testWidgets('보지 않고 닫아도 부모는 처음 것으로 남는다', (tester) async {
      final p = await openA(tester);
      await p.type('세탁소');
      await p.esc();
      await openUnder(p, b);
      await p.type(' 하나');
      await p.esc();
      await openUnder(p, b);
      expect(note, findsOneWidget);
      await p.esc();
      await done(tester);
    });

    testWidgets('글을 지우거나 보내면 줄이 사라지고 그 뒤의 글은 지금 부모의 것이다', (tester) async {
      final p = await openA(tester);
      await p.type('세탁소');
      await p.esc();
      await openUnder(p, b);
      expect(note, findsOneWidget);
      await p.enter();
      await settle(tester);
      expect(note, findsNothing);
      await p.type('새 글');
      await p.finish();
      await p.esc();
      await openUnder(p, b);
      expect(p.text, '새 글');
      expect(note, findsNothing);
      await p.esc();
      await done(tester);
    });

    testWidgets('보낸 것이 실패해 다른 부모의 창에 돌아와도 줄이 보인다', (tester) async {
      final p = await openA(tester);
      await send(p);
      await p.esc();
      await openUnder(p, b);
      await p.finish(0, null);
      expect(p.text, '장보기');
      expect(note, findsOneWidget);
      await p.esc();
      await done(tester);
    });
  });

  group('§5.7 연달아 보낸 둘은 보낸 순서로 만든다', () {
    testWidgets('날짜 있는 첫째가 시간대 읽기를 기다려도 날짜 없는 둘째가 앞지르지 않는다', (tester) async {
      final handle = tester.ensureSemantics();
      final zone = Completer<String?>();
      final bed = await openMenuApp(
        tester,
        size: const Size(1400, 900),
        readTimeZoneName: () => zone.future,
      );
      await openQuickAdd(tester);
      await tapOn(tester, semantics('날짜'));
      await tapOn(tester, inSheet('내일'));
      await tapOn(tester, inSheet('저장'));
      expect(find.byType(DateSheet), findsNothing);
      await typeAndSend(tester, '첫째');
      await typeAndSend(tester, '둘째');
      zone.complete('Asia/Seoul');
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester, rounds: 12);
      expect(
        [
          for (final row in bed.harness.remote.insertedPayloads)
            (row['title'], row['start_local']),
        ],
        [('첫째', '2026-11-11T00:00'), ('둘째', null)],
      );
      await closeQuickAddWithEsc(tester);
      await tester.pump(const Duration(seconds: 1));
      await closeApp(tester, bed);
      handle.dispose();
    });
  });

  group('§5.7 닫자마자 다시 연 창 (닫히는 움직임이 끝나기 전)', () {
    /// Esc 로 닫기 시작하고, 옛 창이 아직 화면에 있을 때 다시 연다.
    Future<void> closeAndReopenAtOnce(Panel p) async {
      final tester = p.tester;
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.byKey(_open));
      await tester.pump();
      expect(quickAddField, findsNWidgets(2), reason: '옛 창이 아직 닫히는 중이다');
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(quickAddField, findsOneWidget);
    }

    testWidgets('되살린 글을 보낸 뒤에는 새 창에 다시 나오지 않는다', (tester) async {
      final drafts = QuickAddDrafts()..keep(QuickAddDraftKey.general, '장보기');
      final p = await open(tester, drafts: drafts);
      expect(p.text, '장보기');
      await p.enter();
      await settle(tester);
      await closeAndReopenAtOnce(p);
      expect(p.text, '');
      await p.finish();
      expect(p.text, '');
      expect(p.calls.map((c) => c.$1), ['장보기']);
      await p.esc();
      await done(tester);
    });

    for (final (name, size, resultMode) in <(String, Size, bool)>[
      ('가운데 대화상자', const Size(1400, 900), false),
      ('아래 시트', const Size(400, 800), false),
      ('하위 할 일 창', const Size(1400, 900), true),
    ]) {
      testWidgets('보내지 않은 글은 새 창에 있고, 그대로 닫아도 남는다 · $name', (tester) async {
        final p = await open(tester, size: size, resultMode: resultMode);
        await p.type('보내지 않은 글');
        await closeAndReopenAtOnce(p);
        expect(p.text, '보내지 않은 글');
        await p.esc();
        await reopen(tester);
        expect(p.text, '보내지 않은 글');
        await p.esc();
        await done(tester);
      });
    }

    testWidgets('새 창에서 더 친 글은 옛 창이 덮지 않는다: 둘이 잇달아 닫혀도 남는다', (tester) async {
      final p = await open(tester);
      await p.type('계란');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.tap(find.byKey(_open));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      final fresh = tester.widget<TextField>(quickAddField.last);
      fresh.controller!.text = '${fresh.controller!.text} 우유';
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(quickAddField, findsNothing);
      await reopen(tester);
      expect(p.text, '계란 우유');
      await p.esc();
      await done(tester);
    });

    testWidgets('닫히는 중에 실패한 것은 새 창의 칸에 돌아오고 남는다', (tester) async {
      final p = await open(tester);
      await send(p);
      await p.type('우유');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.tap(find.byKey(_open));
      await tester.pump();
      p.pending[0].complete(null);
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(p.text, '장보기 우유');
      await p.esc();
      await reopen(tester);
      expect(p.text, '장보기 우유');
      await p.esc();
      await done(tester);
    });

    testWidgets('글을 넘긴 창은 닫히는 동안 다시 적지 않는다 (가려져도)', (tester) async {
      final kept = <String, Map<String, String>?>{};
      final drafts = QuickAddDrafts()..save = kept.addAll;
      final p = await open(tester, drafts: drafts);
      await p.type('계란');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.tap(find.byKey(_open));
      await tester.pump();
      tester.widget<TextField>(quickAddField.last).controller!.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(quickAddField, findsWidgets, reason: '옛 창이 아직 있다');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      expect(kept['general'], isNull);
      await done(tester);
    });
  });

  testWidgets('§5.7 A64 글을 친 뒤에 날짜만 골라도 그 일정이 적는 줄에 들어간다', (tester) async {
    final saved = <String, Map<String, String>?>{};
    final drafts = QuickAddDrafts()..save = saved.addAll;
    final panel = await open(
      tester,
      drafts: drafts,
      pick: (context) async => day(12),
    );
    await panel.type('우유');
    await tapOn(tester, find.bySemanticsLabel(str.a11yQuickAddDate));
    await settle(tester);
    expect(saved['general']?['text'], '우유');
    expect(saved['general']?['schedule'], day(12).encode());
  });

  testWidgets('§5.7 A65 보내면 만들 할 일 ID 를 「만드는 중」 줄에 적고 저장에 넘긴다', (tester) async {
    final rows = <Map<String, Map<String, String>?>>[];
    var next = 0;
    final drafts = QuickAddDrafts()
      ..save = rows.add
      ..newId = () => 'task-${++next}';
    final panel = await open(tester, drafts: drafts);
    await panel.type('우유');
    await panel.enter();
    expect(panel.ids, ['task-1']);
    expect(
      rows.expand((r) => r.entries).where((e) => e.key == 'general:send:1'),
      [
        isA<MapEntry<String, Map<String, String>?>>().having(
          (e) => e.value?['task'],
          'task',
          'task-1',
        ),
      ],
    );
    await panel.finish(0, null); // 실패: 되살려 다시 보낼 때는 새 ID
    await panel.enter();
    expect(panel.ids, ['task-1', 'task-2']);
    await panel.finish(1);
  });
}
