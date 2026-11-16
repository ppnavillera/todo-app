@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 00 §10 표의 모든 줄이 policies.dart 머리 주석의 「행 ↔ 상수」 표에 있고, 표의 상수 이름이 파일에 실제로 있다 (CLAUDE.md §2).
void main() {
  test('00 §10 정책 표의 줄 수와 policies.dart 대응 표의 줄 수가 같고, 대응 표의 상수가 모두 선언돼 있다', () {
    final doc = File('../docs/00-shared-backend.md').readAsLinesSync();
    final start = doc.indexWhere((l) => l.startsWith('| 무엇 | spec | 1차 구현 |'));
    expect(start, greaterThan(0));
    var rows = 0;
    for (var i = start + 2; i < doc.length && doc[i].startsWith('|'); i++) {
      rows++;
    }

    final source = File('lib/core/rules/policies/policies.dart').readAsStringSync();
    final headerRows = RegExp(r'^/// (\d+)\. (.*)$', multiLine: true).allMatches(source).toList();
    expect(headerRows.length, rows, reason: '00 §10 표 줄 수 $rows');
    expect([for (final m in headerRows) int.parse(m.group(1)!)], [for (var i = 1; i <= rows; i++) i]);

    final declared = RegExp(r'^(?:const|enum)\s+(?:[A-Za-z_<>?, ]+\s+)?([A-Za-z_][A-Za-z0-9_]*)\b', multiLine: true)
        .allMatches(source)
        .map((m) => m.group(1)!)
        .toSet();
    final constNames = RegExp(r'^const +[A-Za-z_<>?, ]+ +([A-Za-z_][A-Za-z0-9_]*) *=', multiLine: true)
        .allMatches(source)
        .map((m) => m.group(1)!)
        .toSet();
    final missing = <String>[];
    for (final m in headerRows) {
      for (final ref in RegExp(r'\[([A-Za-z][A-Za-z0-9]*)\]').allMatches(m.group(2)!)) {
        final name = ref.group(1)!;
        if (!constNames.contains(name) && !declared.contains(name)) {
          missing.add('${m.group(1)}: $name');
        }
      }
    }
    expect(missing, isEmpty);
  });

  test('CLAUDE.md §2 정책 상수 위에는 spec § 와 표시 또는 00 §10 근거 주석이 있다', () {
    final lines = File('lib/core/rules/policies/policies.dart').readAsLinesSync();
    final bad = <String>[];
    for (var i = 0; i < lines.length; i++) {
      if (!RegExp(r'^const ').hasMatch(lines[i])) continue;
      var j = i - 1;
      final comment = StringBuffer();
      while (j >= 0 && lines[j].startsWith('///')) {
        comment.write(lines[j]);
        j--;
      }
      final text = comment.toString();
      if (!text.contains('§') && !text.contains('Q4') && !text.contains('00 §')) {
        bad.add(lines[i]);
      }
    }
    expect(bad, isEmpty);
  });
}
