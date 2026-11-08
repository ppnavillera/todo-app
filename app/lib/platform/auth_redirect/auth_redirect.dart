/// 비밀번호 재설정 메일의 "돌아올 주소" (00 §6 비밀번호 재설정, B-flutter §6 0단계).
///
/// - 웹: `<현재 origin>/reset-password` (재설정 화면 경로)
/// - 안드로이드: `io.github.ppnavillera.halilapp://reset-password` (앱 링크, 사용자 지정 주소 형식)
///
/// 경로 이름 `/reset-password` 와 사용자 지정 주소는 명세에 이름이 없어 스프린트 0 계약에서 정했다
/// (docs/open-questions.md Q16). 안드로이드 쪽 값은 `AndroidManifest.xml` 의 인텐트 필터와 같아야 한다.
library;

import 'package:flutter/foundation.dart';

/// 웹 재설정 화면 경로.
const String resetPasswordPath = '/reset-password';

/// 안드로이드 사용자 지정 주소의 scheme (AndroidManifest.xml 인텐트 필터와 같다).
const String androidLinkScheme = 'io.github.ppnavillera.halilapp';

/// 안드로이드 사용자 지정 주소의 host (AndroidManifest.xml 인텐트 필터와 같다).
const String androidResetPasswordHost = 'reset-password';

/// 재설정 메일 요청에 `redirectTo` 로 넘길 주소.
///
/// [isWeb] 과 [webBase] 는 테스트용이다. 기본은 실행 중인 플랫폼과 지금 주소(`Uri.base`)다.
String resetPasswordRedirectUrl({bool? isWeb, Uri? webBase}) {
  final web = isWeb ?? kIsWeb;
  if (!web) {
    return '$androidLinkScheme://$androidResetPasswordHost';
  }
  return '${(webBase ?? Uri.base).origin}$resetPasswordPath';
}
