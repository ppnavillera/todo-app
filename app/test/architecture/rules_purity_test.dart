@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('B-flutter §5.1 core/rules 는 Flutter·Supabase·drift·Riverpod·dart:ui 를 가져오지 않는다', () {
    final banned = RegExp(
      r'''^\s*(import|export)\s+['"](dart:ui|package:(flutter|flutter_test|flutter_riverpod|riverpod|supabase|supabase_flutter|drift|go_router)/)''',
      multiLine: true,
    );
    final files = Directory('lib/core/rules')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    final offenders = [
      for (final f in files)
        if (banned.hasMatch(f.readAsStringSync())) f.path,
    ];

    expect(files, isNotEmpty);
    expect(offenders, isEmpty, reason: 'core/rules 는 순수 Dart 여야 한다 (CLAUDE.md §3)');
  });

  test('CLAUDE.md §3 core/rules 는 시계를 직접 읽지 않는다 (DateTime.now 금지)', () {
    final files = Directory('lib/core/rules')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    final offenders = [
      for (final f in files)
        if (f.readAsStringSync().contains('DateTime.now(')) f.path,
    ];

    expect(offenders, isEmpty);
  });

  group('스프린트 2 계약 A11 · A8: 규칙 코드는 기기 시계·시간대·입출력·타이머에 기대지 않는다', () {
    List<File> ruleFiles() => Directory('lib/core/rules')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    /// 주석을 뺀 코드 줄만 (한 줄 주석 `//` 이후는 버린다).
    String code(File f) => [
          for (final line in f.readAsLinesSync()) line.replaceFirst(RegExp(r'//.*$'), ''),
        ].join('\n');

    Map<String, RegExp> banned() => {
          'dart:io': RegExp(r"""^\s*(import|export)\s+['"]dart:io['"]""", multiLine: true),
          'Timer(': RegExp(r'(?<![A-Za-z_.])Timer\('),
          'Future.delayed(': RegExp(r'Future\.delayed\('),
          'toLocal(': RegExp(r'\.toLocal\('),
          'timeZoneOffset': RegExp(r'\.timeZoneOffset'),
          'DateTime( 로컬 생성자': RegExp(r'(?<![A-Za-z_.])DateTime\('),
          'DateTime.parse(': RegExp(r'DateTime\.parse\('),
        };

    for (final entry in banned().entries) {
      test('B-flutter §5.2 core/rules 에 ${entry.key} 가 없다 (생성된 holidays_kr.g.dart 포함)', () {
        final offenders = [
          for (final f in ruleFiles())
            if (entry.value.hasMatch(code(f))) f.path,
        ];
        expect(ruleFiles().any((f) => f.path.endsWith('holidays_kr.g.dart')), isTrue);
        expect(offenders, isEmpty);
      });
    }
  });
}
