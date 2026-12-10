@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 4A-1 평가자 권장 수정 5 (K7 (가), 계약 A65): 0단계 확인 화면(`lib/dev`)에 기대는 파일은 `main.dart` 와 `app/app.dart`(어댑터) 둘뿐이다.
/// 정식 화면·데이터·규칙 파일에서 `lib/dev` 를 지워도(0단계 화면을 지울 때) 그 파일들은 고칠 곳이 없어야 한다.
void main() {
  test(
    'B-flutter §2 lib/dev 를 가져오는 파일은 main.dart 와 app/app.dart 뿐이다 (4A-2 K7, A65)',
    () {
      final dartFiles = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      final allowed = {'lib/main.dart', 'lib/app/app.dart'};
      final offenders = <String>[];
      for (final f in dartFiles) {
        final path = f.path.replaceAll(r'\', '/');
        if (path.startsWith('lib/dev/') || allowed.contains(path)) {
          continue;
        }
        // 평가자 검사(계약 A65)는 파일 안의 글자 `dev/` 를 그대로 찾는다. 주석에도 쓰지 않는다.
        if (f.readAsStringSync().contains('dev/')) {
          offenders.add(path);
        }
      }
      expect(offenders, isEmpty, reason: 'lib/dev 에 기대는 파일: $offenders');
    },
  );

  test(
    'B-flutter §2 auth_link_state.dart 는 features/auth 의 링크 이벤트 인터페이스만 안다 (4A-2 K7)',
    () {
      final source = File('lib/app/auth_link_state.dart').readAsStringSync();
      expect(source, contains('features/auth/auth_link_events.dart'));
      expect(source.contains('ProbeAuth'), isFalse);
    },
  );
}
