import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/quick_date/postpone_label.dart';

import '../../../support/shared_cases.dart';

void main() {
  runCasesOnce(
    's5_6_postpone.json',
    '§5.6 미루기 프리셋 라벨·상대 시간 (shared-testdata)',
    (c) {
      final text = c.input['text'] as String;
      switch (c.input['op']) {
        case 'label':
          expect(postponeLabel(text), c.expect['label']);
        case 'relative':
          final r = RelativeTime.tryParse(text)!;
          expect(r.format(), c.expect['text']);
          expect(r.minutes, c.expect['minutes']);
        default:
          fail('모르는 op');
      }
    },
  );

  test('§5.6 숫자가 없는 입력과 형식이 아닌 상대 시간', () {
    expect(postponeLabel(''), 'Postpone 1 day');
    expect(RelativeTime.tryParse('10M'), isNull);
    expect(RelativeTime.tryParse('+M'), isNull);
  });
}
