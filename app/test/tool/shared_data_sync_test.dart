@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/gen_shared_data.dart';

String get repoRoot => Directory.current.parent.path;

/// 저장소의 JSON·생성 파일을 임시 폴더로 복사한다 (작업 폴더를 건드리지 않고 변조 시험).
Directory copyRepoData() {
  final tmp = Directory.systemTemp.createTempSync('shared_data_sync_');
  for (final dir in ['shared-testdata', 'shared-data']) {
    final src = Directory('$repoRoot/$dir');
    if (!src.existsSync()) continue;
    Directory('${tmp.path}/$dir').createSync(recursive: true);
    for (final f in src.listSync().whereType<File>()) {
      f.copySync('${tmp.path}/$dir/${f.uri.pathSegments.last}');
    }
  }
  for (final out in [testdataOutput, holidaysOutput]) {
    final f = File('$repoRoot/$out');
    if (f.existsSync()) {
      File('${tmp.path}/$out').createSync(recursive: true);
      f.copySync('${tmp.path}/$out');
    }
  }
  return tmp;
}

void main() {
  group('§5.2 Q2 공유 테스트 데이터 생성 상수 일치 (B-flutter §5.2)', () {
    test('§5.2 Q2 저장소의 JSON 과 커밋된 생성 파일이 일치한다', () {
      expect(checkAll(repoRoot), isEmpty, reason: 'dart run tool/gen_shared_data.dart 를 돌려 생성 파일을 커밋한다');
    });

    test('§5.2 Q2 변조 시험: JSON 한 값을 고치고 생성을 잊으면 불일치로 보고한다', () {
      final tmp = copyRepoData();
      addTearDown(() => tmp.deleteSync(recursive: true));
      final first = Directory('${tmp.path}/shared-testdata')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .first;
      final text = first.readAsStringSync();
      // 첫 번째 "id" 값을 바꾼다.
      first.writeAsStringSync(text.replaceFirst(RegExp(r'"id": "'), '"id": "변조-'));
      final bad = checkAll(tmp.path);
      expect(bad, contains(testdataOutput));
      expect(bad, contains('shared-testdata/${first.uri.pathSegments.last}')); // 어긋난 JSON 파일 이름도 알려 준다
    });

    test('§5.2 Q2 변조 시험: 공휴일 표 값을 고치면 불일치로 보고한다', () {
      final tmp = copyRepoData();
      addTearDown(() => tmp.deleteSync(recursive: true));
      final f = File('${tmp.path}/shared-data/holidays-kr.json');
      f.writeAsStringSync(f.readAsStringSync().replaceFirst('2026-01-01', '2026-01-02'));
      expect(checkAll(tmp.path), contains(holidaysOutput));
    });

    test('§5.2 Q2 형식 시험: 모든 케이스에 id·source 가 있고 id 가 유일하며 zones 는 Q38 케이스에만 있다', () {
      final dir = Directory('$repoRoot/shared-testdata');
      final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList();
      expect(files, isNotEmpty);
      for (final f in files) {
        expect(validateCaseFile(f.uri.pathSegments.last, f.readAsStringSync()), isEmpty, reason: f.path);
      }
    });

    test('§5.2 Q2 형식 시험: id·source 없음, id 겹침, spec 예시 케이스의 zones 는 오류다', () {
      String doc(String cases) => '{"section":"§5.2","title":"t","cases":[$cases]}';
      expect(validateCaseFile('a.json', doc('{"source":"§5.2","input":{},"expect":{}}')), isNotEmpty);
      expect(validateCaseFile('a.json', doc('{"id":"x","input":{},"expect":{}}')), isNotEmpty);
      expect(
        validateCaseFile('a.json', doc('{"id":"x","source":"§5.2"},{"id":"x","source":"§5.2"}')),
        isNotEmpty,
      );
      expect(
        validateCaseFile('a.json', doc('{"id":"x","source":"§5.6 예","zones":["America/New_York"]}')),
        isNotEmpty,
      );
      expect(
        validateCaseFile('a.json', doc('{"id":"x","source":"Q38 서머타임","zones":["America/New_York"]}')),
        isEmpty,
      );
      expect(validateCaseFile('a.json', doc('{"id":"x","source":"§5.2","input":{"n":9007199254740993}}')), isNotEmpty);
    });

    test('§5.2 Q2 생성은 결정적이다 (두 번 만들어도 같다)', () {
      expect(buildOutputs(repoRoot), buildOutputs(repoRoot));
    });
  });
}
