import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/autosave/autosave_delay.dart';

import '../../../support/shared_cases.dart';

void main() {
  runCasesOnce('s5_2_autosave.json', '§5.2 자동 저장 지연 (shared-testdata)', (c) {
    final delay = AutosaveDelay();
    var at = DateTime.utc(2026, 11, 2, 9);
    final result = <int>[];
    for (final gap in (c.input['gapsMs'] as List).cast<int>()) {
      at = at.add(Duration(milliseconds: gap));
      result.add(delay.next(at).inMilliseconds);
    }
    expect(result, (c.expect['delaysMs'] as List).cast<int>());
  });
}
