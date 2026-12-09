import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';

import '../support/app_harness.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

Future<AppTestBed> _open(WidgetTester tester, {String? signedInUserId}) async {
  final bed = AppTestBed(signedInUserId: signedInUserId);
  await tester.runAsync(() async {
    bed.harness.remote.addList(serverList(id: SyncHarness.inboxId, changedAt: '2026-11-10T08:00:00.000000+00:00'));
  });
  await tester.pumpWidget(TodoApp(services: bed.services));
  await settle(tester);
  return bed;
}

void main() {
  testWidgets('00 §6 · 계약 A29: 로그아웃 상태에서 인증 스트림에 오류가 흘러도 로그인 화면이 그대로이고 잡히지 않는 예외가 없다', (tester) async {
    final bed = await _open(tester);
    expect(semantics('이메일로 로그인'), findsOneWidget);

    bed.auth.emitError(Exception('Code verifier could not be found in local storage.'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(semantics('이메일로 로그인'), findsOneWidget);
    expect(semantics('받은편지함 화면'), findsNothing);

    // 오류 뒤에도 듣기는 계속된다: 이어서 로그인하면 받은편지함이 열린다.
    await bed.auth.signIn(email: 'a@example.com', password: 'pass-1234');
    await settle(tester);
    expect(semantics('받은편지함 화면'), findsOneWidget);
    await closeApp(tester, bed);
  });

  testWidgets('00 §6 · 계약 A29: 로그인 상태에서 일시적 갱신 오류가 흘러도 로그아웃된 것처럼 바뀌지 않고, 세션이 실제로 끊기면 로그인 화면으로 간다', (tester) async {
    final bed = await _open(tester, signedInUserId: 'user-a');
    expect(semantics('받은편지함 화면'), findsOneWidget);

    bed.auth.emitError(Exception('refresh failed'));
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(semantics('받은편지함 화면'), findsOneWidget);
    expect(semantics('이메일로 로그인'), findsNothing);

    bed.auth.signOutRemotely();
    await settle(tester);
    expect(semantics('이메일로 로그인'), findsOneWidget);
    expect(semantics('받은편지함 화면'), findsNothing);
    await closeApp(tester, bed);
  });
}
