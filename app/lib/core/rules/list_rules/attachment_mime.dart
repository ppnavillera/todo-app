/// 첨부 파일의 `mime_type` 과 크기 글자 — spec.md §4.7 `mime_type`·`size`, Q130. 순수 Dart.
///
/// `file_picker` 는 확장자만 주고 `mime` 패키지는 허락 목록에 없으므로 확장자 표([attachmentMimeByExtension], `[추정]`)로 정한다.
library;

import '../policies/policies.dart';

/// 표에 없는 확장자·확장자 없는 이름의 `mime_type`.
const String attachmentUnknownMimeType = 'application/octet-stream';

/// 파일 크기 환산: 1 KB = 1024 B (정책 값이 아니다).
const int bytesPerKiB = 1024;

/// §4.7 파일 이름의 확장자(마지막 점 뒤, 소문자)로 `mime_type` 을 정한다. `a.tar.gz` 는 마지막 확장자 `gz` 를 보므로 표에 없다.
/// 점으로 시작하고 다른 점이 없는 이름(`.png`)은 확장자가 없는 것으로 본다.
String attachmentMimeType(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot <= 0 || dot == fileName.length - 1) {
    return attachmentUnknownMimeType;
  }
  final extension = fileName.substring(dot + 1).toLowerCase();
  return attachmentMimeByExtension[extension] ?? attachmentUnknownMimeType;
}

/// 이미지 첨부인가 (`mime_type` 이 `image/` 로 시작). 칸의 아이콘이 이미지와 그 밖 두 가지다.
bool attachmentIsImage(String mimeType) => mimeType.startsWith('image/');

/// 크기 글자: 1 KB 미만은 `N B`, 1 MB 미만은 `N.N KB`, 그 이상은 `N.N MB`. 소수 첫째 자리는 **버린다**(1023.9 KB 가 1024.0 KB 로 올림되지 않게).
String formatFileSize(int bytes) {
  if (bytes < bytesPerKiB) {
    return '$bytes B';
  }
  const bytesPerMiB = bytesPerKiB * bytesPerKiB;
  if (bytes < bytesPerMiB) {
    return '${_oneDecimal(bytes, bytesPerKiB)} KB';
  }
  return '${_oneDecimal(bytes, bytesPerMiB)} MB';
}

String _oneDecimal(int value, int unit) {
  final tenths = value * 10 ~/ unit;
  return '${tenths ~/ 10}.${tenths % 10}';
}
