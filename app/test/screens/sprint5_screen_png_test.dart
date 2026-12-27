/// 스프린트 5 새 화면(5A·5B)을 411×840 PNG 로 그려 원본 캡처와 나란히 놓는 눈 확인용 도구. 판정하는 시험이 아니다.
///
/// 환경 변수를 준 때만 돈다. 없으면 건너뛴다. 그림은 git 제외 폴더에만 둔다.
///
/// ```sh
/// SCREEN_PNG_DIR=../harness/checks/artifacts/sprint-5-screens SCREEN_REF_DIR=<원본 캡처 폴더> \
///   flutter test -j 2 test/screens/sprint5_screen_png_test.dart
/// ```
///
/// 글꼴은 앱에 든 Noto Sans KR 과 Flutter 의 Material 아이콘을 시험에서 읽는다. 캡처가 없으면 비교 그림은 만들지 않는다.
@TestOn('vm')
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app_theme.dart';
import 'package:todo_app/core/rules/quick_date/quick_date.dart';
import 'package:todo_app/core/rules/quick_date/quick_date_popup.dart';
import 'package:todo_app/core/rules/recurrence/custom_draft.dart';
import 'package:todo_app/core/rules/recurrence/preset.dart';
import 'package:todo_app/core/rules/schedule/schedule_draft.dart';
import 'package:todo_app/features/quick_date/date_sheet.dart';
import 'package:todo_app/features/quick_date/korean_time_picker.dart';
import 'package:todo_app/features/quick_date/quick_date_popup.dart';
import 'package:todo_app/features/reminder/reminder_picker_dialog.dart';
import 'package:todo_app/features/repeat/repeat_custom_screen.dart';
import 'package:todo_app/features/repeat/repeat_end_dialog.dart';
import 'package:todo_app/features/repeat/repeat_preset_dialog.dart';

import '../features/quick_date/date_test_harness.dart';

final String? _out = Platform.environment['SCREEN_PNG_DIR'];
final String? _ref = Platform.environment['SCREEN_REF_DIR'];

const Size _screen = Size(411, 840);
const double _scale = 2;
const Key _boundary = Key('screen');

Future<void> _loadFonts() async {
  final text = FontLoader(appFontFamily);
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    text.addFont(
      rootBundle.load('assets/fonts/NotoSansKR/NotoSansKR-$weight.otf'),
    );
  }
  await text.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

Future<void> _writePng(ui.Image image, String name) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$_out/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  image.dispose();
}

/// 지금 화면을 `<name>.png`(411×840)로, 캡처 [reference] 가 있으면 왼쪽 원본·오른쪽 우리 화면인 `cmp-<name>.png` 로 저장한다.
Future<void> _save(WidgetTester tester, String name, String? reference) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  await tester.runAsync(() async {
    await _writePng(await boundary.toImage(), name);
    final source = File('${_ref ?? ''}/${reference ?? ''}');
    if (_ref == null || reference == null || !source.existsSync()) {
      return;
    }
    final codec = await ui.instantiateImageCodec(source.readAsBytesSync());
    final original = (await codec.getNextFrame()).image;
    final ours = await boundary.toImage(pixelRatio: _scale);
    const gap = 24.0;
    final width = _screen.width * _scale;
    final height = _screen.height * _scale;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width * 2 + gap, height),
      Paint()..color = const Color(0xFFE000E0),
    );
    canvas.drawImageRect(
      original,
      Rect.fromLTWH(
        0,
        0,
        original.width.toDouble(),
        original.height.toDouble(),
      ),
      Rect.fromLTWH(0, 0, width, height),
      Paint()..filterQuality = FilterQuality.high,
    );
    canvas.drawImage(ours, Offset(width + gap, 0), Paint());
    final picture = recorder.endRecording();
    await _writePng(
      await picture.toImage((width * 2 + gap).round(), height.round()),
      'cmp-$name',
    );
    original.dispose();
    ours.dispose();
  });
}

/// 빈 화면에서 [open] 을 부르고, [then] 으로 더 누른 뒤 저장한다.
void _shot(
  String name,
  String? reference,
  Future<Object?> Function(BuildContext context) open, {
  Future<void> Function(WidgetTester tester)? then,
}) {
  testWidgets(name, (tester) async {
    debugDisableShadows = false;
    try {
      final semantics = tester.ensureSemantics();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = _screen;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        RepaintBoundary(
          key: _boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(),
            home: Scaffold(
              body: Builder(
                // 누르는 단추는 그림에 남지 않게 투명하게 둔다. 투명해도 눌린다.
                builder: (context) => Center(
                  child: Opacity(
                    opacity: 0,
                    child: TextButton(
                      onPressed: () => open(context),
                      child: const Text('열기'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      await then?.call(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await _save(tester, name, reference);
      semantics.dispose();
    } finally {
      debugDisableShadows = true;
    }
  });
}

final DateTime _now = d(2026, 12, 24, 15, 31);

Future<Object?> _picker(
  BuildContext context, {
  bool allDay = false,
  DateTime? due,
  List<String> current = const [],
  List<String> recent = const [],
}) => showReminderPicker(
  context,
  isAllDay: allDay,
  start: allDay ? d(2026, 12, 24) : d(2026, 12, 24, 16),
  due: due,
  current: current,
  recent: recent,
  limit: 2,
  proLimit: 5,
  now: _now,
);

Future<Object?> _sheet(
  BuildContext context,
  ScheduleDraft initial, {
  bool pro = true,
  bool fromQuickAdd = false,
}) => showDateSheet(
  context,
  initial: initial,
  clock: testClock(),
  zones: testZones(),
  pro: ValueNotifier(pro),
  onOpenSettings: () {},
  fromQuickAdd: fromQuickAdd,
);

ScheduleDraft _timedRepeat() => ScheduleDraft(
  date: DateSpec(start: d(2026, 12, 24, 16)),
  rule: 'RRULE:FREQ=DAILY;INTERVAL=1;COUNT=5',
  basis: '2',
);

Future<Object?> _custom(BuildContext context, {String? rule, String? basis}) {
  final start = d(2026, 12, 24, 16);
  return showCustomRepeatScreen(
    context,
    initial: CustomDraft.from(
      rule: rule,
      basis: basis,
      start: start,
      today: d(2026, 12, 24),
    ),
    today: d(2026, 12, 24),
  );
}

Future<void> Function(WidgetTester) _presses(List<String> labels) =>
    (tester) async {
      for (final label in labels) {
        await press(tester, label);
      }
    };

void main() {
  if (_out == null) {
    // 건너뛴 시험으로 잡히지 않게 통과하는 시험 하나만 둔다.
    test(
      '§5.6·§5.10 화면 PNG 는 SCREEN_PNG_DIR 를 준 때만 만든다',
      () => expect(_out, isNull),
    );
    return;
  }
  setUpAll(() async {
    Directory(_out!).createSync(recursive: true);
    await _loadFonts();
  });

  group('5B 알림', () {
    _shot(
      '5b-picker-timed',
      '41-reminder-timed.png',
      (c) => _picker(c, current: ['TRIGGER:PT0S']),
    );
    _shot(
      '5b-picker-allday',
      '42-reminder-allday.png',
      (c) => _picker(c, allDay: true),
    );
    _shot(
      '5b-picker-existing',
      '52-reminder-existing.png',
      (c) => _picker(c, current: ['TRIGGER:PT0S', 'TRIGGER:-PT15M']),
    );
    _shot(
      '5b-picker-end-recent',
      '41-reminder-timed.png',
      (c) => _picker(
        c,
        due: d(2026, 12, 24, 17),
        current: ['TRIGGER:PT0S'],
        recent: ['TRIGGER:-PT1H30M', 'TRIGGER:-P2D'],
      ),
    );
    _shot(
      '5b-custom-timed',
      '43-reminder-custom.png',
      _picker,
      then: _presses(['사용자 설정']),
    );
    _shot(
      '5b-custom-end',
      '43-reminder-custom.png',
      (c) => _picker(c, due: d(2026, 12, 24, 17)),
      then: _presses(['사용자 설정']),
    );
    _shot(
      '5b-custom-allday-days',
      '43b-reminder-custom-allday.png',
      (c) => _picker(c, allDay: true),
      then: _presses(['사용자 설정']),
    );
    _shot(
      '5b-custom-allday-weeks',
      '43c-reminder-custom-weeks.png',
      (c) => _picker(c, allDay: true),
      then: _presses(['사용자 설정', '-위크']),
    );
    _shot(
      '5b-limit',
      '44-reminder-limit.png',
      (c) => _picker(c, current: ['TRIGGER:PT0S', 'TRIGGER:-PT5M']),
      then: _presses(['30분 일찍']),
    );
  });

  group('5A 날짜', () {
    _shot(
      '5a-sheet-dated',
      '30c-date-rows-dated.png',
      (c) => _sheet(c, _timedRepeat()),
    );
    _shot(
      '5a-sheet-nodate',
      '29-date-from-detail.png',
      (c) => _sheet(c, ScheduleDraft()),
    );
    _shot(
      '5a-sheet-quickadd',
      '55-quickadd-date.png',
      (c) => _sheet(c, ScheduleDraft(), fromQuickAdd: true),
    );
    _shot(
      '5a-duration-locked',
      '34-duration.png',
      (c) => _sheet(
        c,
        ScheduleDraft(date: DateSpec(start: d(2026, 12, 24, 16))),
        pro: false,
      ),
      then: _presses(['지속 시간']),
    );
    _shot(
      '5a-duration-pro',
      '34-duration.png',
      (c) =>
          _sheet(c, ScheduleDraft(date: DateSpec(start: d(2026, 12, 24, 16)))),
      then: _presses(['지속 시간']),
    );
    _shot(
      '5a-time-picker',
      '33-time-pick.png',
      (c) => pickTimeOfDay(c, initialMinute: 16 * 60),
    );
    _shot(
      '5a-time-wheel',
      '68-time-wheel.png',
      (c) => pickTimeOfDay(c, initialMinute: 20 * 60),
      then: _presses(['휠로 입력']),
    );
    _shot(
      '5a-quick-basic',
      '31-quickdate-grid.png',
      (c) => showQuickDatePopup(
        c,
        current: const DateSpec(),
        mode: QuickDateMode.basic,
        canSkip: false,
        clock: testClock(),
        zones: testZones(),
        onModeChanged: (_) {},
      ),
    );
    _shot(
      '5a-quick-advanced',
      '31-quickdate-grid.png',
      (c) => showQuickDatePopup(
        c,
        current: DateSpec(start: d(2026, 12, 24, 16)),
        mode: QuickDateMode.advanced,
        canSkip: true,
        clock: testClock(),
        zones: testZones(),
        onModeChanged: (_) {},
      ),
    );
  });

  group('5A 반복', () {
    _shot(
      '5a-preset',
      '35-repeat-presets.png',
      (c) => showRepeatPresetDialog(
        c,
        start: d(2026, 12, 24, 16),
        checked: Preset.none,
      ),
    );
    _shot('5a-custom-week', '36-repeat-custom-week.png', _custom);
    _shot(
      '5a-custom-type-list',
      '36b-repeat-type-list.png',
      _custom,
      then: _presses(['반복 유형 만기일별로 정렬하기']),
    );
    _shot(
      '5a-custom-month',
      '37-repeat-custom-month.png',
      (c) => _custom(c, rule: 'RRULE:FREQ=MONTHLY;BYMONTHDAY=24', basis: '0'),
    );
    _shot(
      '5a-custom-month-nth',
      '37b-repeat-month-nth.png',
      (c) => _custom(c, rule: 'RRULE:FREQ=MONTHLY;BYMONTHDAY=24', basis: '0'),
      then: _presses(['On the ...']),
    );
    _shot(
      '5a-custom-month-workday',
      '37c-repeat-month-workday.png',
      (c) => _custom(c, rule: 'RRULE:FREQ=MONTHLY;BYMONTHDAY=24', basis: '0'),
      then: _presses(['Workday']),
    );
    _shot(
      '5a-custom-completion',
      '38-repeat-completion.png',
      // 원본 38 은 개월 단위다.
      (c) => _custom(c, rule: 'RRULE:FREQ=MONTHLY', basis: '1'),
    );
    _shot(
      '5a-custom-dates',
      '39-repeat-dates.png',
      (c) => _custom(c, rule: 'ERULE:NAME=CUSTOM;BYDATE=20261224', basis: '0'),
    );
    _shot(
      '5a-end-date',
      '40-repeat-end.png',
      (c) => showRepeatEndDialog(
        c,
        rule: 'RRULE:FREQ=DAILY;INTERVAL=1',
        taskDate: d(2026, 12, 24),
        currentYear: 2026,
      ),
    );
    _shot(
      '5a-end-count',
      '40b-repeat-end-count.png',
      (c) => showRepeatEndDialog(
        c,
        rule: 'RRULE:FREQ=DAILY;INTERVAL=1',
        taskDate: d(2026, 12, 24),
        currentYear: 2026,
      ),
      then: _presses(['카운트로 종료']),
    );
  });
}
