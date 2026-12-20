import 'dart:async';
import 'dart:typed_data';

import 'package:todo_app/platform/files/file_picker_port.dart';
import 'package:todo_app/platform/links/link_opener_port.dart';

/// 가짜 파일 고르기 포트 (4B-3): 다음에 고를 파일·취소(null)·오류를 정하고 부른 횟수를 센다. 실제 플러그인은 부르지 않는다.
class FakeFilePicker implements FilePickerPort {
  /// 호출한 종류의 순서.
  final List<PickKind> pickCalls = [];
  int clearCalls = 0;

  /// 다음 [pick] 이 돌려줄 파일. null 이면 취소.
  PickedFile? next;

  /// 설정하면 [pick] 이 이 오류로 실패한다 (읽기 실패).
  Object? pickError;

  /// 설정하면 [pick] 이 이것이 끝날 때까지 기다린다 (고르는 도중 상태를 보려고).
  Completer<void>? gate;

  /// 읽은 횟수와 읽을 때 낼 오류.
  int readCalls = 0;
  Object? readError;

  /// 바이트가 [size] 만큼인 가짜 파일 (실제 바이트를 만들지 않으려고 [bytes] 가 있으면 그것을 쓴다).
  PickedFile file(String name, {int? size, Uint8List? bytes}) {
    final data = bytes ?? Uint8List(size ?? 4);
    return PickedFile(
      name: name,
      size: size ?? data.length,
      readBytes: () async {
        readCalls++;
        final error = readError;
        if (error != null) {
          throw error;
        }
        return data;
      },
    );
  }

  @override
  Future<PickedFile?> pick(PickKind kind) async {
    pickCalls.add(kind);
    await gate?.future;
    final error = pickError;
    if (error != null) {
      throw error;
    }
    return next;
  }

  @override
  Future<void> clearTemporaryFiles() async => clearCalls++;
}

/// 가짜 주소 열기 포트: 연 주소를 기록하고 결과를 정한다.
class FakeLinkOpener implements LinkOpenerPort {
  final List<Uri> opened = [];
  bool result = true;

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return result;
  }
}
