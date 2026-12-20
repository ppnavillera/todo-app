import 'package:file_picker/file_picker.dart';

import 'file_picker_port.dart';

/// 실제 구현: `file_picker` 13.x 의 한 파일 고르기 (`FilePicker.pickFile`, 4B-3 단계 3).
///
/// - 안드로이드: 시스템 문서 선택 창(SAF)이라 저장소 권한이 필요 없다. 고르는 순간 앱 캐시로 복사하고 크기를 바로 준다.
///   바이트는 한도 검사 **뒤에** [PickedFile.readBytes] 가 읽는다.
/// - 웹: 브라우저 파일 대화상자. 이 패키지의 웹 구현은 고르는 순간 바이트를 메모리로 읽는다 (바이트 전에 크기만 받는 길은
///   `file_picker_web` 직접 의존이 필요해 쓰지 않는다 — Q130 알려진 한계).
class PluginFilePicker implements FilePickerPort {
  const PluginFilePicker();

  @override
  Future<PickedFile?> pick(PickKind kind) async {
    final PlatformFile? file;
    try {
      file = await FilePicker.pickFile(
        type: kind == PickKind.image ? FileType.image : FileType.any,
      );
    } on Object {
      throw const FilePickException();
    }
    if (file == null) {
      return null;
    }
    final int? size;
    try {
      size = file.lengthSync() ?? await file.length();
    } on Object {
      throw const FilePickException('size');
    }
    if (size == null) {
      throw const FilePickException('size');
    }
    return PickedFile(name: file.name, size: size, readBytes: file.readAsBytes);
  }

  @override
  Future<void> clearTemporaryFiles() async {
    try {
      await FilePicker.clearTemporaryFiles();
    } on Object {
      // 캐시 정리는 최선이다. 실패해도 올리기 결과에 영향이 없다.
    }
  }
}
