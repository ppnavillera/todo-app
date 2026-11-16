import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/edit_scope/edit_scope.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

import '../../../support/shared_cases.dart';

void main() {
  runCasesOnce('s5_9_8_scope.json', '§5.9.8 편집·삭제 범위 판정 (shared-testdata)', (c) {
    final i = c.input;
    bool b(String k, [bool d = false]) => (i[k] ?? d) as bool;
    final decision = i['op'] == 'change'
        ? decideDateChangeScope(
            isRepeating: b('isRepeating'),
            repeatRemoved: b('repeatRemoved'),
            onlyReminderChanged: b('onlyReminderChanged'),
            basis: i['basis'] as String?,
            ruleChangedDirectly: b('ruleChangedDirectly'),
            isFirstOccurrence: b('isFirstOccurrence', true),
            fromCalendar: b('fromCalendar'),
            onlyTimeChanged: b('onlyTimeChanged'),
            web: b('web'),
          )
        : decideDeleteScope(
            isRepeating: b('isRepeating'),
            basis: i['basis'] as String?,
            deleteTypeDay: b('deleteTypeDay'),
            isFirstOccurrence: b('isFirstOccurrence', true),
            fromCalendar: b('fromCalendar'),
            web: b('web'),
          );
    final e = c.expect;
    expect(decision.applies, e['applies']);
    expect(decision.ask, e['ask']);
    expect(decision.scope?.name, e['scope']);
    expect([for (final s in decision.choices) s.name], (e['choices'] as List).cast<String>());
  });

  test('§5.9.8 범위 선택지 문구는 policies 상수의 순서를 따른다 (현재 반복 / 지금부터 모든 반복 / 모든 반복)', () {
    expect(editScopeLabel(EditScope.thisOnly), editScopeChoiceLabels[0]);
    expect(editScopeLabel(EditScope.thisAndFuture), '지금부터 모든 반복');
    expect(editScopeLabel(EditScope.all), '모든 반복');
  });
}
