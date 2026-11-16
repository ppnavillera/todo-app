/// 반복 기준 값과 화면 기준의 대응 — spec.md §5.9.5 [확인].
library;

import 'repeat_rule.dart';

/// MVP API 의 `repeat.basis` 네 문자열 (이름은 새로 정함, 대응은 [확인]).
enum RepeatBasis {
  due('0'),
  completion('1'),
  dates('0'),
  preset('2');

  const RepeatBasis(this.stored);

  /// 원본 저장 값 (`due`↔"0", `completion`↔"1", `dates`↔"0"+날짜 목록 모드, `preset`↔"2").
  final String stored;
}

/// 저장된 값에서 API 이름으로. 날짜 목록 모드(규칙이 `ERULE:NAME=CUSTOM`)면 `dates`. 값이 없으면 `due`("0" 으로 본다).
RepeatBasis basisFromStored(String? stored, RepeatRule? rule) {
  if (rule != null && rule.isDatesMode) {
    return RepeatBasis.dates;
  }
  switch (stored) {
    case '1':
      return RepeatBasis.completion;
    case '2':
      return RepeatBasis.preset;
    default:
      return RepeatBasis.due;
  }
}

/// 뒷 회차 하나만 완료해서 생긴 완료 사본: 반복 기준 `"2"`, 반복 규칙 없음.
const String completedCopyBasis = '2';

enum CustomTab { due, completion, dates }

/// 사용자 지정 화면을 다시 열 때의 탭: 저장 값이 없으면 `"0"`. `"1"` 이면 완료일 탭, 날짜 목록 모드면 날짜 직접 선택 탭,
/// 나머지는 마감일 탭. 여는 쪽이 「마감일만 보이기」를 넘기면 마감일 탭으로 고정한다.
CustomTab customTabFor(String? stored, RepeatRule? rule, {bool dueOnly = false}) {
  if (dueOnly) {
    return CustomTab.due;
  }
  if (stored == '1') {
    return CustomTab.completion;
  }
  if (rule != null && rule.isDatesMode) {
    return CustomTab.dates;
  }
  return CustomTab.due;
}
