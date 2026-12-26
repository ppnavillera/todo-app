import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/app/app_services.dart';
import 'package:todo_app/data/local/app_database.dart';
import 'package:todo_app/data/local/drift_local_store.dart';

import '../../support/app_harness.dart';
import '../../support/quick_add_steps.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// 저장을 기다리는 사이 창이 닫히고 세션이 바뀐 뒤 저장이 실패한 글 (spec §5.7, Q230, 사람 결정 2026-12-26):
/// 같은 계정이면 남고, 다른 계정이거나 스스로 로그아웃했으면 버린다.
class GatedStore extends DriftLocalStore {
  GatedStore() : super(AppDatabase(NativeDatabase.memory()));

  /// 있으면 트랜잭션이 여기서 기다렸다가 던진다.
  Completer<void>? gate;

  @override
  Future<T> transaction<T>(Future<T> Function() action) async {
    final held = gate;
    if (held != null) {
      await held.future;
      throw StateError('저장소 오류');
    }
    return super.transaction(action);
  }
}

enum Then { open, sameAccount, otherAccount, ownLogout }

void main() {
  for (final then in Then.values) {
    final kept = then == Then.open || then == Then.sameAccount;
    testWidgets(
      '§5.7 Q230 창을 닫음 → ${then.name} → 저장 실패가 도착: 글이 ${kept ? '남는다' : '없다'}',
      (tester) async {
        final store = GatedStore();
        final bed = AppTestBed(
          signedInUserId: 'user-a',
          harness: SyncHarness.create(store: store),
        );
        void addInbox() => bed.harness.remote.addList(
          serverList(
            id: SyncHarness.inboxId,
            changedAt: '2026-11-10T08:00:00.000000+00:00',
          ),
        );
        await tester.runAsync(() async => addInbox());
        await tester.pumpWidget(TodoApp(services: bed.services));
        await settle(tester);

        await openQuickAdd(tester);
        store.gate = Completer<void>();
        await typeAndSend(tester, '장보기');
        await closeQuickAddWithEsc(tester);
        await tester.pump(const Duration(seconds: 1));

        final gate = store.gate!;
        if (then != Then.open) {
          if (then == Then.ownLogout) {
            ProviderScope.containerOf(
              tester.element(find.byType(FloatingActionButton)),
            ).read(syncSessionProvider).eraseTypedText();
          }
          bed.auth.signOutRemotely();
          await settle(tester);
          final old = bed.harness;
          bed.harness = SyncHarness.create(
            store: GatedStore(),
            remote: old.remote,
            clock: old.clock,
            scheduler: old.scheduler,
          );
          if (then == Then.otherAccount) {
            bed.auth.signedInUserId = 'user-b';
          }
          await tester.runAsync(
            () => bed.auth.signIn(email: 'a@example.com', password: 'x'),
          );
          await settle(tester, rounds: 20);
          await tester.pump(const Duration(seconds: 1));
          await settle(tester, rounds: 12);
        }
        gate.complete();
        store.gate = null;
        await settle(tester, rounds: 12);
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);
        tester.takeException();

        await openQuickAdd(tester);
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        expect(
          tester.widget<TextField>(quickAddField).controller!.text,
          kept ? '장보기' : '',
        );
        await closeQuickAddWithEsc(tester);
        await tester.pump(const Duration(seconds: 1));
        await closeApp(tester, bed);
      },
    );
  }
}
