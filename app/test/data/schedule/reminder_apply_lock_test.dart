/// 놓친 알림을 묶는 트랜잭션이 DB 쓰기 잠금을 오래 쥐지 않는가 — 00 §8.1, spec §5.10.3.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';
import 'package:todo_app/data/local/native_options.dart';
import 'package:todo_app/data/schedule/reminder_apply.dart';

import '../../support/fake_notifier.dart';
import '../../support/memory_local_store.dart';

final DateTime _now = DateTime.utc(2027, 6, 10, 4);

/// 놓친 것 [count] 건의 맞추기 결과와, 그것이 대기 목록에 있는 가짜 알림.
(ReminderReconciliation, FakeNotifier) _missed(int count) {
  final notifier = FakeNotifier(now: () => _now);
  final show = [
    for (var i = 0; i < count; i++)
      ImmediateReminder(
        i + 1,
        '$i',
        ReminderPayload(
          userId: 'u',
          taskId: 't$i',
          occurrenceStart: DateTime.utc(2027, 6, 10),
          at: DateTime.utc(2027, 6, 10, 0, i),
          exact: true,
          actions: false,
        ),
        ImmediateReminderKind.missed,
      ),
  ];
  for (final item in show) {
    notifier.listed[item.id] = FakeNotification(
      id: item.id,
      title: item.title,
      payload: item.payload.encode(),
    );
  }
  return (ReminderReconciliation(show: show, userId: 'u', now: _now), notifier);
}

/// 묶음에 센 것을 적지 못하는 저장소.
class _CannotWrite extends MemoryLocalStore {
  @override
  Future<void> setDeviceValue(String key, String value) async {
    if (key == deviceValueMissedBundle) {
      throw StateError('write');
    }
    await super.setDeviceValue(key, value);
  }
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('00 §8.1 묶은 것의 예약을 지우는 동안 다른 연결의 저장이 바로 된다', () async {
    final dir = Directory.systemTemp.createTempSync('bundle_lock_');
    addTearDown(() => dir.deleteSync(recursive: true));
    DriftLocalStore open() => DriftLocalStore(
      AppDatabase(
        driftDatabase(
          name: 'bundle-lock',
          native: nativeDatabaseOptions(
            busyTimeoutMs: 500,
            databasePath: () async => '${dir.path}/db.sqlite',
            tempDirectoryPath: () async => dir.path,
          ),
        ),
      ),
    );
    final worker = open();
    final app = open();
    await worker.ensureOpen();
    await app.ensureOpen();

    final (result, notifier) = _missed(60);
    final cancelling = Completer<void>();
    final go = Completer<void>();
    notifier.after = (call) async {
      if (call == 'cancel' && !cancelling.isCompleted) {
        cancelling.complete();
        await go.future;
      }
    };
    final applying = applyReminders(
      result,
      notifier: notifier,
      store: worker,
      missedBody: '놓친 할일',
    );
    await cancelling.future;
    await app.setDeviceValue('other', '1');
    go.complete();
    expect(await applying, isFalse);
    expect(notifier.listed, isEmpty);
    await worker.close();
    await app.close();
  });

  test('§5.10.3 센 것을 적지 못하면 묶을 것의 예약을 지우지 않는다', () async {
    final (result, notifier) = _missed(60);
    final failed = await applyReminders(
      result,
      notifier: notifier,
      store: _CannotWrite(),
      missedBody: '놓친 할일',
    );
    expect(failed, isTrue);
    expect(notifier.listed, hasLength(60));
  });

  test('B §4.1 커밋 뒤 예약을 지우다가 멈추면(로그아웃) 남은 것은 지우지 않는다', () async {
    final (result, notifier) = _missed(60);
    var stopped = false;
    notifier.after = (call) async {
      if (call == 'cancel') {
        stopped = true;
      }
    };
    await applyReminders(
      result,
      notifier: notifier,
      store: MemoryLocalStore(),
      missedBody: '놓친 할일',
      stopped: () => stopped,
    );
    expect(notifier.listed, hasLength(59));
  });
}
