import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/platform/files/file_picker_port.dart';

import '../../support/fake_ports.dart';

/// §5.8 파일 고르기 포트 (4B-3 단계 3, A21): 가짜 포트의 모양 — 취소·읽기 실패·크기 0·공백·한글 이름. 실제 플러그인은 부르지 않는다.
void main() {
  test('§5.8 취소하면 null 이고 고른 종류가 기록된다', () async {
    final picker = FakeFilePicker();
    expect(await picker.pick(PickKind.image), isNull);
    expect(await picker.pick(PickKind.any), isNull);
    expect(picker.pickCalls, [PickKind.image, PickKind.any]);
  });

  test('§5.8 이름·크기는 바이트를 읽기 전에 알고, 바이트는 읽을 때만 읽는다', () async {
    final picker = FakeFilePicker()
      ..next = FakeFilePicker().file('사진 1.png', size: 12);
    final picked = (await picker.pick(PickKind.any))!;
    expect(picked.name, '사진 1.png');
    expect(picked.size, 12);
    expect(picker.readCalls, 0);
    expect((await picked.readBytes()), isA<Uint8List>());
  });

  test('§5.8 크기가 0 바이트인 파일도 고를 수 있다', () async {
    final source = FakeFilePicker();
    final picker = FakeFilePicker()..next = source.file('빈.txt', size: 0);
    expect((await picker.pick(PickKind.any))!.size, 0);
  });

  test('§5.8 읽기 실패는 예외로 알린다', () async {
    final picker = FakeFilePicker()..pickError = const FilePickException();
    expect(() => picker.pick(PickKind.any), throwsA(isA<FilePickException>()));
  });
}
