@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/local/native_options.dart';
import 'package:todo_app/data/sync/sync_lifecycle.dart';

import '../support/rows.dart';
import '../support/sync_harness.dart';

/// B-flutter §4.3 로컬 DB, 00 §8.1 (3C 계약 B9, Q71 (2)): 같은 DB 파일을 연 **다른 연결**(백그라운드 엔진)이 쓴 행은 이 연결의
/// `watch` 에 알림이 오지 않는다. 앱이 `resumed` 가 되면 관찰 스트림을 다시 읽게 한다. `inactive`·`paused` 에서는 다시 읽지 않는다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late String path;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() {
    dir = Directory.systemTemp.createTempSync('resume_test_');
    path = '${dir.path}/todo_test.sqlite';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  /// 별도 isolate 의 SQLite 연결이 일을 마칠 짧은 실제 시간 (「오지 않는다」를 보는 단정 앞에서만 쓴다).
  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 400));

  /// 「온다」를 보는 단정은 조건이 될 때까지 기다린다(부하가 높아도 흔들리지 않게, 최대 10초).
  Future<void> until(bool Function() condition) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!condition() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  DriftLocalStore open() => DriftLocalStore(
        AppDatabase(
          driftDatabase(
            name: 'resume-test',
            native: nativeDatabaseOptions(databasePath: () async => path, tempDirectoryPath: () async => dir.path),
          ),
        ),
      );

  test('§4.3 Q71 (2) B9 다른 연결이 쓴 행은 watch 에 자동으로 오지 않고, resumed 뒤에는 나온다 (inactive·paused 에서는 안 읽음)', () async {
    final app = open();
    final background = open(); // 백그라운드 엔진이 연 같은 파일
    final harness = SyncHarness.create(store: app);
    final observer = SyncLifecycleObserver(harness.engine, onResumed: () => unawaited(app.notifyExternalChanges()));

    final seen = <List<LocalTask>>[];
    final sub = app.watchTasks('list-inbox').listen(seen.add);
    await until(() => seen.isNotEmpty);
    expect(seen.last, isEmpty);

    await background.putRow('tasks', serverTask(id: 't-bg', changedAt: '2026-12-04T10:00:00.000000+00:00', title: '백그라운드가 넣음'));
    await settle();
    expect(seen.last, isEmpty, reason: '기록용: 다른 연결의 쓰기는 이 연결의 watch 에 오지 않는다');

    observer.didChangeAppLifecycleState(AppLifecycleState.inactive);
    observer.didChangeAppLifecycleState(AppLifecycleState.paused);
    await settle();
    expect(seen.last, isEmpty, reason: 'inactive·paused 에서는 다시 읽지 않는다');

    observer.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await until(() => seen.last.isNotEmpty);
    expect(seen.last.map((t) => t.id), ['t-bg']);

    await sub.cancel();
    harness.engine.dispose();
    await app.close();
    await background.close();
  });
}
