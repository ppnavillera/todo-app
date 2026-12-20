/// 파일 고르기 포트 (spec §5.8 첨부, 4B-3 단계 3). **순수 Dart 인터페이스** — 플러그인(`file_picker`)은 이 폴더의
/// `file_picker_plugin.dart` 만 가져온다 (CLAUDE.md §8, 4B-3 A2). 동기화 엔진·화면은 이 인터페이스만 안다.
library;

import 'dart:typed_data';

/// 무엇을 고르는가. 카드의 「사진 선택」 = [image], 「파일」 = [any] (H-f', 캡처 `23`).
enum PickKind { image, any }

/// 고른 파일 하나. 이름·크기는 바로 알고, 바이트는 **크기 한도 검사가 끝난 뒤에** [readBytes] 로 읽는다 (R12).
class PickedFile {
  const PickedFile({
    required this.name,
    required this.size,
    required this.readBytes,
  });

  /// 확장자를 포함한 파일 이름.
  final String name;

  /// 바이트 수.
  final int size;

  /// 바이트를 읽는다. 읽다 실패하면 예외를 던진다 (엔진이 「파일을 읽지 못했습니다」 안내로 바꾼다).
  final Future<Uint8List> Function() readBytes;
}

/// 고르기 창을 열었다가 읽다 난 오류 (엔진이 이 오류와 그 밖의 모든 오류를 같은 안내로 바꾼다).
class FilePickException implements Exception {
  const FilePickException([this.reason = 'pick']);

  /// 사람이 읽는 값이 아니라 종류 표지다 (파일 이름·경로를 담지 않는다).
  final String reason;

  @override
  String toString() => 'FilePickException($reason)';
}

abstract interface class FilePickerPort {
  /// 시스템 파일 선택 창을 열어 파일 **하나**를 고르게 한다 (`attachmentPickSingleFile`). 취소하면 null.
  /// 고르거나 읽다 실패하면 예외를 던질 수 있다.
  Future<PickedFile?> pick(PickKind kind);

  /// 안드로이드가 고르는 순간 앱 캐시에 복사해 둔 파일을 지운다. 올리기가 끝난 뒤 부른다. 다른 플랫폼은 아무 일도 안 한다.
  Future<void> clearTemporaryFiles();
}
