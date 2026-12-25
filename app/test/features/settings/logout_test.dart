import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/features/auth/auth_service.dart';
import 'package:todo_app/features/settings/logout.dart';

import '../../support/app_harness.dart';
import '../../support/rows.dart';
import '../../support/sync_harness.dart';

/// ITEM-116 (4A-1 계약 A16·A16b): 「설정」 → 「로그아웃」 → 확인 없이 `signOut(local)` → 첫 화면. 로컬 DB·대기열은 남긴다 (Q17·Q32).
Future<({AppTestBed bed, FakeBackgroundSync sync})> openSignedIn(WidgetTester tester) async {
  final sync = FakeBackgroundSync();
  final bed = AppTestBed(signedInUserId: 'user-a', backgroundSync: sync);
  await tester.runAsync(() async {
    bed.harness.remote.addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'));
    bed.harness.remote.addTask(serverTask(id: 'a', changedAt: '2026-11-10T09:00:01.000000+00:00', title: '남겨 둘 할 일'));
  });
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return (bed: bed, sync: sync);
}

Future<void> openSettings(WidgetTester tester) async {
  await tester.tap(semantics('설정'));
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('§6 ITEM-116 · §4.1 「설정」 은 「Pro 사용」과 「로그아웃」 둘만 있다', (tester) async {
    final (:bed, :sync) = await openSignedIn(tester);
    await openSettings(tester);

    expect(find.text('설정'), findsWidgets);
    expect(semantics('로그아웃'), findsOneWidget);
    expect(semantics('Pro 사용'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(bed.auth.signOutCalls, 0);
    expect(sync.cancels, 0);
    await closeApp(tester, bed);
  });

  testWidgets('§6 ITEM-116 · Q17 「로그아웃」 → 확인 창 없이 signOut 한 번, 첫 화면으로, 로컬 행은 남는다 (Q32)', (tester) async {
    final (:bed, :sync) = await openSignedIn(tester);
    await openSettings(tester);
    await tester.tap(semantics('로그아웃'));
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);

    expect(find.byType(AlertDialog), findsNothing, reason: '확인 없이');
    expect(bed.auth.signOutCalls, 1);
    expect(semantics('이메일로 로그인'), findsOneWidget);
    expect(semantics('받은편지함 화면'), findsNothing);
    expect(find.text('설정'), findsNothing, reason: '설정 화면도 걷혔다');
    // 로컬 DB 는 지우지 않는다 (Q32): 로그아웃 코드에는 로컬 행·대기열을 지우는 호출이 없다. 세션이 닫히며 DB 연결만 닫힌다(파일은 남는다).
    expect(bed.harness.remote.insertCalls, 0, reason: '로그아웃이 서버 쓰기를 만들지 않는다');
    await tester.runAsync(bed.harness.engine.idle);
  });

  testWidgets('00 §8.1 Q76 임시 · A16b 로그아웃은 주기 작업 취소를 정확히 한 번 부른다 (두 번 눌러도)', (tester) async {
    final (:bed, :sync) = await openSignedIn(tester);
    await openSettings(tester);
    await tester.tap(semantics('로그아웃'));
    await tester.tap(semantics('로그아웃'), warnIfMissed: false);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);

    expect(sync.cancels, 1);
    expect(bed.auth.signOutCalls, 1);
    await closeApp(tester, bed);
  });

  testWidgets('00 §8.1 Q76 임시 로그아웃이 실패하면 오류 줄이 보이고 주기 작업 취소는 하지 않으며 설정 화면에 남는다', (tester) async {
    final (:bed, :sync) = await openSignedIn(tester);
    bed.auth.signOutFailure = const AuthFailure(invalidCredentials: false, message: '로그아웃 실패');
    await openSettings(tester);
    await tester.tap(semantics('로그아웃'));
    await settle(tester);

    expect(find.text('로그아웃 실패'), findsOneWidget);
    expect(sync.cancels, 0);
    expect(semantics('로그아웃'), findsOneWidget);
    await closeApp(tester, bed);
  });

  test('00 §8.1 Q76 임시 logOut 은 signOut 다음에 주기 작업 취소를 한 번 부른다', () async {
    final order = <String>[];
    final auth = _OrderedAuth(order);
    await logOut(auth: auth, backgroundSync: _OrderedSync(order));
    expect(order, ['signOut', 'cancelPeriodic']);
  });

  test('00 §8.1 Q76 임시 logOut 은 주기 동기화가 없는 플랫폼(웹)에서도 signOut 만 하고 끝난다', () async {
    final order = <String>[];
    await logOut(auth: _OrderedAuth(order));
    expect(order, ['signOut']);
  });
}

class _OrderedAuth extends FakeAuthService {
  _OrderedAuth(this.order);

  final List<String> order;

  @override
  Future<void> signOut() async {
    order.add('signOut');
    await super.signOut();
  }
}

class _OrderedSync extends FakeBackgroundSync {
  _OrderedSync(this.order);

  final List<String> order;

  @override
  Future<void> cancelPeriodic() async {
    order.add('cancelPeriodic');
    await super.cancelPeriodic();
  }
}
