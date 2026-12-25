import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/reminder_time/reminder_time.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';

ReminderTrigger t(String text) => ReminderTrigger.parse(text);

List<ReminderOption> options(
  ReminderSelection selection, {
  List<String> recent = const [],
}) => buildReminderOptions(
  isAllDay: false,
  start: parseWall('2026-10-21T09:00'),
  due: null,
  existing: selection.known,
  recent: recent,
);

List<String>? confirm(ReminderSelection selection, {int limit = 5}) =>
    selection.confirmed(options(selection), limit: limit);

void main() {
  group('§5.10.2 선택 창의 값', () {
    test('§5.10.2 손대지 않으면 저장돼 있던 문자열·순서 그대로 (-PT60M 을 -PT1H 로 바꿔 쓰지 않는다)', () {
      final s = ReminderSelection(['TRIGGER:-PT60M', 'trigger:pt0s']);
      expect(s.changed, isFalse);
      expect(confirm(s), ['TRIGGER:-PT60M', 'trigger:pt0s']);
    });

    test('§5.10.2 하나를 더해도 손대지 않은 알림은 원래 문자열이고, 결과는 목록 순서', () {
      final s = ReminderSelection([
        'TRIGGER:-PT60M',
      ]).toggled(t('TRIGGER:-PT5M'), limit: 5)!;
      expect(confirm(s), ['TRIGGER:-PT5M', 'TRIGGER:-PT60M']);
    });

    test('§5.10.2 「없음」+확인은 빈 목록', () {
      final s = ReminderSelection(['TRIGGER:PT0S', 'TRIGGER:-PT5M']).cleared();
      expect(confirm(s), isEmpty);
    });

    test('§5.10.2 체크를 풀면 결과에서 빠지고, 근사 밀리초가 같은 것은 함께 빠진다', () {
      final s = ReminderSelection([
        'TRIGGER:-PT1H',
        'TRIGGER:-PT60M',
        'TRIGGER:PT0S',
      ]).toggled(t('TRIGGER:-PT1H'), limit: 5)!;
      expect(confirm(s), ['TRIGGER:PT0S']);
    });

    test('§5.10.2 체크를 풀었다가 다시 체크하면 원래 문자열', () {
      final s = ReminderSelection(['TRIGGER:-PT60M'])
          .toggled(t('TRIGGER:-PT1H'), limit: 2)!
          .toggled(t('TRIGGER:-PT1H'), limit: 2)!;
      expect(s.changed, isFalse);
      expect(confirm(s), ['TRIGGER:-PT60M']);
    });

    test('§5.10.2 사용자 설정으로 만든 알림은 체크돼 들어가고, 풀어도 줄은 남는다', () {
      var s = ReminderSelection([]).withCustom(t('TRIGGER:-PT15M'), limit: 2)!;
      expect(confirm(s), ['TRIGGER:-PT15M']);
      s = s.toggled(t('TRIGGER:-PT15M'), limit: 2)!;
      expect(
        options(s).where((o) => o.kind == ReminderOptionKind.existing).length,
        1,
      );
      expect(confirm(s), isEmpty);
    });

    test('§5.10.2 사용자 설정 값이 프리셋과 같으면 프리셋 자리에 체크하고 줄을 새로 만들지 않는다', () {
      final s = ReminderSelection([]).withCustom(t('TRIGGER:-PT1H'), limit: 2)!;
      expect(
        options(s).where((o) => o.kind == ReminderOptionKind.existing),
        isEmpty,
      );
      expect(
        options(s).where((o) => s.isChecked(o.trigger ?? t('TRIGGER:PT0S'))),
        isNotEmpty,
      );
      expect(confirm(s), ['TRIGGER:-PT1H']);
    });
  });

  group('§5.10.1 개수 한도 (값은 인자)', () {
    test('§5.10.1 무료 2: 셋째를 고르면 null (안내), 이미 고른 것을 푸는 것은 된다', () {
      final s = ReminderSelection(['TRIGGER:PT0S', 'TRIGGER:-PT5M']);
      expect(s.toggled(t('TRIGGER:-PT30M'), limit: 2), isNull);
      expect(s.withCustom(t('TRIGGER:-PT15M'), limit: 2), isNull);
      expect(s.toggled(t('TRIGGER:PT0S'), limit: 2), isNotNull);
    });

    test('§5.10.1 Pro 5: 여섯째를 고르면 null', () {
      var s = ReminderSelection([]);
      for (final text in timedPresetTriggers) {
        s = s.toggled(t(text), limit: 5)!;
      }
      expect(s.selected.length, 5);
      expect(s.withCustom(t('TRIGGER:-PT15M'), limit: 5), isNull);
    });

    test('§5.10.1 무료인데 이미 4개: 바꾸지 않은 확인은 그대로, 3개로 바꾸면 null, 2개로 줄이면 저장', () {
      final four = [
        'TRIGGER:PT0S',
        'TRIGGER:-PT5M',
        'TRIGGER:-PT30M',
        'TRIGGER:-PT1H',
      ];
      final s = ReminderSelection(four);
      expect(confirm(s, limit: 2), four);
      final three = s.toggled(t('TRIGGER:-PT1H'), limit: 2)!;
      expect(confirm(three, limit: 2), isNull);
      final two = three.toggled(t('TRIGGER:-PT30M'), limit: 2)!;
      expect(confirm(two, limit: 2), ['TRIGGER:PT0S', 'TRIGGER:-PT5M']);
    });
  });
}
