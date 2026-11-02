import 'package:drift/drift.dart';

/// 0단계 drift 저장 확인용 DB (B-flutter.md §6 0단계 "drift 웹 저장 동작 확인").
///
/// 코드 생성 없이 SQL 로만 쓴다. 실제 테이블은 3단계에서 drift 테이블 정의로 만든다.
class ProbeDb extends GeneratedDatabase {
  ProbeDb(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => customStatement(
          'CREATE TABLE notes ('
          'id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'body TEXT NOT NULL, '
          'created_at INTEGER NOT NULL)',
        ),
      );

  Future<int> addNote(String body, DateTime at) => customInsert(
        'INSERT INTO notes (body, created_at) VALUES (?, ?)',
        variables: [
          Variable.withString(body),
          Variable.withInt(at.millisecondsSinceEpoch),
        ],
      );

  /// [count] 줄을 한 트랜잭션으로 넣는다.
  Future<void> addMany(int count, String prefix, DateTime at) => transaction(() async {
        for (var i = 1; i <= count; i++) {
          await addNote('$prefix $i', at);
        }
      });

  Future<int> countNotes() async {
    final row = await customSelect('SELECT COUNT(*) AS c FROM notes').getSingle();
    return row.read<int>('c');
  }

  /// 최근 [limit] 줄, 새 것이 먼저.
  Future<List<ProbeNote>> latestNotes({int limit = 20}) async {
    final rows = await customSelect(
      'SELECT id, body, created_at FROM notes ORDER BY id DESC LIMIT ?',
      variables: [Variable.withInt(limit)],
    ).get();
    return [
      for (final r in rows)
        ProbeNote(
          id: r.read<int>('id'),
          body: r.read<String>('body'),
          createdAt: DateTime.fromMillisecondsSinceEpoch(r.read<int>('created_at')),
        ),
    ];
  }

  Future<void> clearNotes() => customStatement('DELETE FROM notes');
}

class ProbeNote {
  const ProbeNote({required this.id, required this.body, required this.createdAt});

  final int id;
  final String body;
  final DateTime createdAt;
}
