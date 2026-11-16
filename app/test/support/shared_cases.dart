/// `shared-testdata/*.json` 에서 생성한 상수(`generated/shared_testdata.g.dart`)를 읽는다 (Q2).
///
/// 규칙: 케이스마다 `id`·`source`(근거 §)가 있고, `zones` 는 `source` 에 `Q38` 이 든 서머타임 경계 케이스에만 있다.
/// 표 기반 테스트는 [runCases] 로 모든 케이스를 돌고 돈 수를 단정한다.
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'generated/shared_testdata.g.dart';
import 'zones.dart';

class SharedCase {
  SharedCase(this.fileName, this.raw);

  final String fileName;
  final Map<String, dynamic> raw;

  String get id => raw['id'] as String;
  String get source => raw['source'] as String;
  String? get note => raw['note'] as String?;
  Map<String, dynamic> get input => (raw['input'] as Map).cast<String, dynamic>();
  Map<String, dynamic> get expect => (raw['expect'] as Map).cast<String, dynamic>();
  List<String>? get zones => (raw['zones'] as List?)?.cast<String>();

  /// 이 케이스가 [zoneName] 에서 도는가 (`zones` 가 없으면 모든 시간대).
  bool runsIn(String zoneName) => zones == null || zones!.contains(zoneName);

  String get title => '$source $id';
}

/// 한 파일의 모든 케이스.
List<SharedCase> loadCases(String fileName) {
  final text = sharedTestdata[fileName];
  if (text == null) {
    throw StateError('shared-testdata/$fileName 이 생성 상수에 없습니다. dart run tool/gen_shared_data.dart');
  }
  final doc = jsonDecode(text) as Map<String, dynamic>;
  return [for (final c in (doc['cases'] as List)) SharedCase(fileName, (c as Map).cast<String, dynamic>())];
}

/// [fileName] 의 모든 케이스를 [zoneNames] 의 각 시간대에서 한 번씩 돌고(시간대 그룹마다 `[시간대] …` 이름),
/// 돈 케이스 수가 JSON 의 (해당 시간대) 케이스 수와 같다고 단정한다. `zones` 없는 케이스 수는 시간대마다 같다.
void runCases(
  String fileName,
  String groupName,
  void Function(SharedCase c, tz.Location zone) check, {
  List<String> zoneNames = testZones,
}) {
  final cases = loadCases(fileName);
  for (final zoneName in zoneNames) {
    final expected = cases.where((c) => c.runsIn(zoneName)).length;
    group('[$zoneName] $groupName', () {
      var ran = 0;
      for (final c in cases.where((c) => c.runsIn(zoneName))) {
        test(c.title, () {
          ran++;
          check(c, zoneOf(zoneName));
        });
      }
      tearDownAll(() {
        expect(ran, expected, reason: '$fileName: 돈 케이스 수가 JSON 과 다릅니다 (건너뛴 케이스 없음)');
      });
    });
  }
}

/// 시간대와 상관없는 모듈(오류 코드·집중 합산 등)을 한 번만 돈다.
void runCasesOnce(String fileName, String groupName, void Function(SharedCase c) check) {
  final cases = loadCases(fileName);
  group(groupName, () {
    var ran = 0;
    for (final c in cases) {
      test(c.title, () {
        ran++;
        check(c);
      });
    }
    tearDownAll(() {
      expect(ran, cases.length, reason: '$fileName: 돈 케이스 수가 JSON 과 다릅니다 (건너뛴 케이스 없음)');
    });
  });
}
