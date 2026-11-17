@TestOn('vm')
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/dev/probe_db.dart';

void main() {
  late ProbeDb db;

  setUp(() => db = ProbeDb(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('B-flutter §6 0단계 · B §4.3 drift 확인용 DB: 한글을 쓰고 새 것부터 읽는다', () async {
    final at = DateTime.utc(2026, 11, 3, 9);
    await db.addNote('첫 줄', at);
    await db.addNote('둘째 줄 한글', at);

    final notes = await db.latestNotes();
    expect(notes.map((n) => n.body), ['둘째 줄 한글', '첫 줄']);
    expect(notes.first.createdAt.toUtc(), at);
    expect(await db.countNotes(), 2);
  });

  test('B-flutter §6 0단계 · B §4.3 drift 확인용 DB: 대량 쓰기와 지우기', () async {
    await db.addMany(1000, '대량', DateTime.utc(2026, 11, 3));
    expect(await db.countNotes(), 1000);
    expect((await db.latestNotes(limit: 1)).single.body, '대량 1000');

    await db.clearNotes();
    expect(await db.countNotes(), 0);
  });
}
