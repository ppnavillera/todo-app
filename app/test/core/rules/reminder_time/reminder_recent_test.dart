import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/reminder_time/reminder_recent.dart';

void main() {
  List<String> after(
    List<String> recent,
    List<String> before,
    List<String> next, {
    bool isAllDay = false,
  }) => recentRemindersAfter(
    recent,
    before: before,
    after: next,
    isAllDay: isAllDay,
  );

  group('§5.10.2 최근 사용 알림', () {
    test('§5.10.2 새로 고른 사용자 알림이 앞에 오고 최대 2개', () {
      expect(after([], [], ['TRIGGER:-PT1H30M']), ['TRIGGER:-PT1H30M']);
      expect(
        after(['TRIGGER:-PT2H', 'TRIGGER:-PT3H'], [], ['TRIGGER:-PT1H30M']),
        ['TRIGGER:-PT1H30M', 'TRIGGER:-PT2H'],
      );
      expect(after(['TRIGGER:-PT2H'], [], ['TRIGGER:-PT120M']), [
        'TRIGGER:-PT120M',
      ]);
    });

    test('§5.10.2 프리셋과 원래 있던 알림은 넣지 않는다', () {
      const recent = ['TRIGGER:-PT2H'];
      expect(
        after(recent, ['TRIGGER:-PT7M'], ['TRIGGER:-PT7M', 'TRIGGER:-PT5M']),
        recent,
      );
      expect(after(recent, [], ['TRIGGER:-PT15H'], isAllDay: true), recent);
    });
  });
}
