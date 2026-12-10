import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';

/// 목록 색 칩 일곱 개의 저장 값 (spec §4.2 `lists.color`, Q96, 4A-2 계약 8장 새 값 표 `listColorChoices`).
void main() {
  group('§4.2 목록 색: 칩 일곱 개 (없음 + 여섯 색)와 저장 값', () {
    test('§4.2 Q96 색 칩은 빨강·주황·노랑·연두·초록·파랑 여섯 개이고 「없음」은 색을 비운다 (이 표에 없다)', () {
      expect(listColorChoices.keys.toList(), ['빨강', '주황', '노랑', '연두', '초록', '파랑']);
      expect(listColorChoices.containsKey('없음'), isFalse);
    });

    test('§4.2 Q96 저장 값은 `#RRGGBB` 문자열이다 (캡처 `20-list-new` 칩에서 읽은 근사값)', () {
      for (final hex in listColorChoices.values) {
        expect(RegExp(r'^#[0-9A-F]{6}$').hasMatch(hex), isTrue, reason: hex);
      }
      expect(listColorChoices['빨강'], '#FF6161');
    });

    test('§4.2 같은 색 값이 둘이 아니다 (칩을 눌러 색이 구별된다)', () {
      expect(listColorChoices.values.toSet().length, listColorChoices.length);
    });
  });
}
