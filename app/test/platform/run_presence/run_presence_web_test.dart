@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/run_presence/run_presence.dart';

/// 실제 브라우저의 Web Locks (Q179). `flutter test --platform chrome test/platform/run_presence` 로 돌린다.
void main() {
  test('§8.3 Q179 이 페이지는 켜져 있고 없는 실행은 아니다', () async {
    final runs = createRunPresence()!;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(createRunPresence()!.runId, runs.runId);
    expect(await runs.isAlive(runs.runId), isTrue);
    expect(await runs.isAlive('gone-run'), isFalse);
  });
}
