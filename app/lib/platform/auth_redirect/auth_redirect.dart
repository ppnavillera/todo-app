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

/// SDK 에 넘겨 처리하게 할 링크인가 (보안 검토 S1, 사람 결정 2026-12-26): 재설정 주소의 것만, `code` 나 오류가 든 것만.
/// 토큰이 든 링크는 받지 않는다 — SDK 는 PKCE 방식이어도 `access_token` 이 든 주소로 로그인해, 남이 만든 링크 하나로 앱이 그
/// 사람의 계정으로 바뀐다. 재설정 메일은 `code` 로 온다.
///
/// [isWeb] 은 테스트용이다. 웹은 `…/reset-password` 경로, 안드로이드는 사용자 지정 주소만 받는다.
bool isResetPasswordLink(Uri link, {bool? isWeb}) {
  final address = isWeb ?? kIsWeb
      ? (link.isScheme('https') || link.isScheme('http')) &&
            link.path == resetPasswordPath
      : link.scheme == androidLinkScheme &&
            link.host == androidResetPasswordHost &&
            (link.path.isEmpty || link.path == '/');
  if (!address) {
    return false;
  }
  final Map<String, String> values;
  try {
    // SDK 가 읽는 모양으로 본다: `#` 뒤도 질의로 읽는다.
    values = Uri.parse(
      link.toString().replaceAll('#', link.hasQuery ? '&' : '?'),
    ).queryParameters;
  } on FormatException {
    return false;
  }
  if (values.containsKey('access_token') ||
      values.containsKey('refresh_token')) {
    return false;
  }
  return const [
    'code',
    'error',
    'error_code',
    'error_description',
  ].any(values.containsKey);
}
