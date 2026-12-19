@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/local_db/blocking_pause.dart';

void main() {
  test(
    '§4.3 Q71 B8 blockingPause(안드로이드·VM)는 주어진 시간 이상 멈춘다 (WAL 전환 재시도의 쉼)',
    () {
      final watch = Stopwatch()..start();
      blockingPause(const Duration(milliseconds: 40));
      expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(40));
    },
  );
}
