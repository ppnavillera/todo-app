/// 로그인·가입 입력 규칙 — spec §6 (8~64자), Q81 (새로 정함). 순수 Dart.
///
/// 길이 8~64 는 원본의 6~64 와 달리 서버 설정(최소 8)을 지킨다 (spec §6, 수정안 D-3). 가입과 재설정에서 검사하고 로그인에서는 검사하지 않는다.
library;

/// 비밀번호 최소 길이 (spec §6, 서버 비밀번호 정책과 같다).
const int passwordMinLength = 8;

/// 비밀번호 최대 길이 (spec §6, 앱이 검사한다).
const int passwordMaxLength = 64;

/// 서버에 보내는 이메일: 앞뒤 공백을 지우고 소문자로 바꾼다 (Q81, 가입 여부 확인 R29 의 정리 규칙과 같다).
String normalizeEmail(String raw) => raw.trim().toLowerCase();

/// 「다음」을 누를 수 있는 이메일 꼴: 정리한 값이 `무엇@무엇` 이다 (Q81, 새로 정함). 공백과 둘째 `@` 는 없다.
bool isEmailShape(String raw) => RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(normalizeEmail(raw));

/// 비밀번호 길이가 8~64자인가 (글자 수는 코드 포인트 기준).
bool isPasswordLengthValid(String password) {
  final length = password.runes.length;
  return length >= passwordMinLength && length <= passwordMaxLength;
}
