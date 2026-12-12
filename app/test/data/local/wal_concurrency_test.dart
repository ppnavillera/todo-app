@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/policies/policies.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/native_options.dart';

import '../../support/rows.dart';

/// B-flutter §4.3 로컬 DB, 00 §8.1 (3C 계약 B8, Q65 (1)·Q71 (1)): 프로덕션과 **같은 옵션 함수**로 임시 폴더의 파일 DB 를 열어
/// WAL·busy timeout 과 두 연결의 동시 접근을 본다. SQLite 의 busy 대기는 실제 시간이라 1초 안쪽으로만 기다린다.
void main() {
  late Directory dir;
  late String path;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('wal_test_');
    path = '${dir.path}/todo_test.sqlite';
  });

  tearDown(() => dir.deleteSync(recursive: true));

  /// 같은 옵션 함수로 파일 DB 를 연다 (경로·임시 폴더만 시험용으로 넘기고 setup 은 프로덕션과 같은 코드).
  AppDatabase openDb({int? busyTimeoutMs}) => AppDatabase(
    driftDatabase(
      name: 'wal-test',
      native: nativeDatabaseOptions(
        busyTimeoutMs: busyTimeoutMs ?? sqliteBusyTimeoutMs,
        databasePath: () async => path,
        tempDirectoryPath: () async => dir.path,
      ),
    ),
  );

  DriftLocalStore open({int? busyTimeoutMs}) =>
      DriftLocalStore(openDb(busyTimeoutMs: busyTimeoutMs));

  Future<Object?> pragma(AppDatabase db, String name) async {
    final rows = await db.customSelect('PRAGMA $name').get();
    return rows.single.data.values.single;
  }

  test(
    '§4.3 Q71 B8 같은 옵션으로 열면 journal_mode=wal, busy_timeout 은 sqliteBusyTimeoutMs (정책 상수 값)',
    () async {
      final db = openDb();
      expect(await pragma(db, 'journal_mode'), 'wal');
      expect(await pragma(db, 'busy_timeout'), sqliteBusyTimeoutMs);
      await db.close();
    },
  );

  test('§4.3 Q71 B8 한 연결이 쓴 행을 같은 파일을 연 다른 연결이 읽는다', () async {
    final a = open();
    final b = open();
    await a.putRow(
      'lists',
      serverList(id: 'list-1', changedAt: '2026-12-04T09:00:00.000000+00:00'),
    );
    expect((await b.getRow('lists', 'list-1'))!['id'], 'list-1');
    await a.close();
    await b.close();
  });

  test(
    '§4.3 Q71 B8 경계: 쓰기 트랜잭션을 쥔 시간이 busy timeout 보다 짧으면 다른 연결의 쓰기가 기다렸다 성공한다',
    () async {
      final a = open(busyTimeoutMs: 2000);
      final b = open(busyTimeoutMs: 2000);
      await a.ensureOpen();
      await b.ensureOpen();
      final gate = Completer<void>();
      final holding = a.transaction(() async {
        await a.putRow(
          'lists',
          serverList(
            id: 'list-a',
            changedAt: '2026-12-04T09:00:00.000000+00:00',
          ),
        );
        await gate.future; // 쓰기 잠금을 쥔 채 기다린다
      });
      await Future<void>.delayed(
        const Duration(milliseconds: 100),
      ); // a 가 잠금을 쥘 시간
      final writing = b.putRow(
        'lists',
        serverList(id: 'list-b', changedAt: '2026-12-04T09:00:01.000000+00:00'),
      );
      await Future<void>.delayed(
        const Duration(milliseconds: 200),
      ); // b 가 기다리는 중
      gate.complete(); // 쥔 시간 약 300ms < 2000ms
      await holding;
      await writing; // 예외 없이 끝난다 (SQLITE_BUSY·database is locked 없음)
      expect(await b.getRow('lists', 'list-a'), isNotNull);
      expect(await a.getRow('lists', 'list-b'), isNotNull);
      await a.close();
      await b.close();
    },
  );

  test(
    '§4.3 Q71 B8 경계: 쥔 시간이 busy timeout 보다 길면 기다리던 쓰기가 잠금 오류로 실패한다 (대조)',
    () async {
      final a = open(busyTimeoutMs: 300);
      final b = open(busyTimeoutMs: 300);
      await a.ensureOpen();
      await b.ensureOpen();
      final gate = Completer<void>();
      final holding = a.transaction(() async {
        await a.putRow(
          'lists',
          serverList(
            id: 'list-a',
            changedAt: '2026-12-04T09:00:00.000000+00:00',
          ),
        );
        await gate.future;
      });
      await Future<void>.delayed(const Duration(milliseconds: 100));
      Object? error;
      try {
        await b.putRow(
          'lists',
          serverList(
            id: 'list-b',
            changedAt: '2026-12-04T09:00:01.000000+00:00',
          ),
        );
      } on Object catch (e) {
        error = e;
      }
      gate.complete();
      await holding;
      expect(error, isNotNull);
      expect(
        error.toString().toLowerCase(),
        anyOf(contains('locked'), contains('busy')),
      );
      await a.close();
      await b.close();
    },
  );

  test(
    '§4.3 Q71 B8 이미 있는 저널 모드 delete 파일이 새 옵션으로 열리면 wal 이 된다 (기존 설치 → 갱신)',
    () async {
      final plain = AppDatabase(NativeDatabase(File(path)));
      expect(await pragma(plain, 'journal_mode'), 'delete');
      await plain.close();
      final db = openDb();
      expect(await pragma(db, 'journal_mode'), 'wal');
      await db.close();
    },
  );

  test(
    '§4.3 Q71 B8 웹 쪽 옵션은 바뀌지 않았다: nativeDatabaseOptions 는 네이티브 전용 옵션만 만든다 (공유 isolate 끔)',
    () {
      final options = nativeDatabaseOptions();
      expect(options.shareAcrossIsolates, isFalse);
      expect(options.setup, isNotNull);
      expect(options.databasePath, isNull);
    },
  );

  test(
    '§4.3 Q71 B8 처음 열 때의 경합: 다른 연결이 쓰기 잠금을 쥔 delete 파일을 새 옵션으로 열면 WAL 전환이 busy timeout 안에서 기다렸다 성공한다 (R0 `end error` 5 의 원인)',
    () async {
      // 잠금을 쥐는 쪽도 프로덕션 연결처럼 busy timeout 이 걸려 있어야 한다. 없으면 새 연결이 WAL 전환을 시도하느라 잠깐 쥔 공유 잠금과
      // 이쪽 COMMIT 이 겹칠 때 기다리지 않고 바로 SQLITE_BUSY(5)가 난다(Q94, 부하에서 간헐 실패). 경합 시나리오와 단언은 그대로다.
      final plain = DriftLocalStore(
        AppDatabase(
          NativeDatabase(
            File(path),
            setup: (db) =>
                db.execute('PRAGMA busy_timeout=$sqliteBusyTimeoutMs'),
          ),
        ),
      );
      await plain.ensureOpen();
      final gate = Completer<void>();
      final holding = plain.transaction(() async {
        await plain.putRow(
          'lists',
          serverList(
            id: 'list-a',
            changedAt: '2026-12-04T09:00:00.000000+00:00',
          ),
        );
        await gate.future;
      });
      await Future<void>.delayed(const Duration(milliseconds: 100));
      Timer(const Duration(milliseconds: 300), gate.complete);
      final db = openDb(busyTimeoutMs: 2000);
      Object? error;
      Object? mode;
      try {
        mode = await pragma(db, 'journal_mode');
      } on Object catch (e) {
        error = e;
      }
      await holding;
      expect(error, isNull);
      expect(mode, 'wal');
      await db.close();
      await plain.close();
    },
  );
}
