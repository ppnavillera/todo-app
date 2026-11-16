import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/focus/focus.dart';

import '../../../support/shared_cases.dart';

void main() {
  runCasesOnce('s5_14_2_end_types.json', '§5.14.2 뽀모도로 끝내기 종료 유형 (shared-testdata)', (c) {
    final state = PomoState.values.byName(c.input['state'] as String);
    final r = resolveEnd(
      from: state,
      endType: c.input['endType'] as int,
      sum: Duration(seconds: c.input['sumSec'] as int),
    );
    final e = c.expect;
    expect(r.action.name, e['action']);
    expect(r.recordedType, e['recordedType']);
    expect(r.returnValue, e['returnValue']);
    expect(r.trySave, e['trySave']);
  });

  group('§5.14.2 일시정지 → 대기는 유형과 관계없이 저장을 시도한다', () {
    test('§5.14.2 유형 2(버림)이어도 저장 처리를 거친다 (그때 무효로 표시됨)', () {
      expect(resolveEnd(from: PomoState.paused, endType: 2, sum: const Duration(minutes: 30)).trySave, isTrue);
    });

    test('§5.14.2 집중 합 30초 미만 유형 0·5 의 대기도 저장 시도', () {
      expect(resolveEnd(from: PomoState.paused, endType: 0, sum: const Duration(seconds: 5)).trySave, isTrue);
      expect(resolveEnd(from: PomoState.paused, endType: 5, sum: const Duration(seconds: 5)).trySave, isTrue);
    });
  });

  test('§5.14.2 Q40 (1) 일시정지 상태의 표에 없는 유형(4)도 규칙이 정하지 않은 입력이다', () {
    expect(resolveEnd(from: PomoState.paused, endType: 4, sum: const Duration(minutes: 1)).action, EndAction.undecided);
  });
}
