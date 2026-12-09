import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/app.dart';
import 'package:todo_app/data/local/local_store.dart';
import 'package:todo_app/data/remote/remote.dart';

import '../support/app_harness.dart';
import '../support/rows.dart';
import '../support/sync_harness.dart';

/// 끊긴 채 콜드 스타트 (B-flutter §4.3 「로컬 DB 우선」, 00 §8.1 쓰기, ITEM-108, 3B 계약 B11, Q72 임시).
/// 저장된 세션(사용자 ID)이 있고 로컬 DB 에 할 일·보류 수정이 남은 채 앱을 처음부터 켰는데 서버에 닿지 않고 세션 갱신도
/// 네트워크 때문에 실패하는 경우.
void main() {
  /// 지난 실행이 남긴 로컬 DB: 받아 온 할 일 X 를 끊긴 동안 「값2」 로 고쳐 대기열에 보류 항목이 있다.
  Future<SyncHarness> lastRun(WidgetTester tester) async {
    final before = SyncHarness.create();
    await tester.runAsync(() async {
      await before.seedInbox();
      before.remote.addTask(
        serverTask(
          id: 'x',
          changedAt: '2026-11-10T09:00:01.000000+00:00',
          title: '처음',
        ),
      );
      await before.engine.pull();
      await before.engine.idle();
      before.remote.updateErrors.add(const RemoteException.network());
      await before.engine.updateTask('x', {'title': '값2'});
      await before.engine.idle();
      before.engine.dispose(); // 앱 종료: 엔진만 멈추고 같은 DB 를 다음 실행이 이어 쓴다
    });
    return before;
  }

  Future<AppTestBed> coldStartOffline(
    WidgetTester tester,
    SyncHarness before,
  ) async {
    // 다시 켠 앱: 같은 로컬 DB·같은 (끊긴) 서버, 새 엔진. 서버는 접근 토큰을 거절하고(401) 갱신은 네트워크로 실패한다.
    final harness = SyncHarness.create(
      store: before.store,
      remote: before.remote,
      clock: before.clock,
    );
    harness.refresher.result = false;
    for (var i = 0; i < 20; i++) {
      harness.remote.fetchErrors.add(
        const RemoteException(status: 401, message: 'JWT expired'),
      );
      harness.remote.updateErrors.add(const RemoteException.network());
    }
    final bed = AppTestBed(signedInUserId: 'user-a', harness: harness);
    await tester.pumpWidget(TodoApp(services: bed.services));
    await settle(tester);
    // SDK 의 자동 갱신이 네트워크 때문에 실패하면 인증 상태 스트림에 오류가 흐른다(로그아웃 이벤트는 아니다).
    bed.auth.emitError(
      const RemoteException.network('AuthRetryableFetchException'),
    );
    await settle(tester);
    return bed;
  }

  testWidgets(
    'B-flutter §4.3 Q72: 사용자 ID 가 있고 세션 갱신이 네트워크 오류로 실패해도 받은편지함이 열리고 로컬의 고친 값이 보인다',
    (tester) async {
      final before = await lastRun(tester);
      final bed = await coldStartOffline(tester, before);

      expect(tester.takeException(), isNull);
      expect(semantics('받은편지함 화면'), findsOneWidget);
      expect(semantics('이메일로 로그인'), findsNothing);
      expect(
        semantics('값2'),
        findsOneWidget,
        reason: '대기열에 남은 수정이 로컬 DB 에서 바로 보인다',
      );
      expect(
        bed.harness.refresher.refreshCount,
        greaterThanOrEqualTo(1),
        reason: '401 을 받고 갱신을 시도했다',
      );
      final queue = (await tester.runAsync(
        () => bed.harness.store.queueEntries(),
      ))!;
      expect(
        [for (final e in queue) (e.kind, e.isPending)],
        [(queueUpdateRow, true)],
        reason: '보내지 못한 항목은 그대로 남는다',
      );
      expect(bed.harness.remote.serverTaskById('x')!['title'], '처음');
      await closeApp(tester, bed);
    },
  );

  testWidgets(
    'B-flutter §4.3 Q72: 끊긴 채 켠 뒤 SDK 가 로그아웃(null) 을 알리면(서버가 갱신 토큰을 거절) 로그인 화면으로 간다',
    (tester) async {
      final before = await lastRun(tester);
      final bed = await coldStartOffline(tester, before);
      expect(semantics('받은편지함 화면'), findsOneWidget);

      bed.auth.signOutRemotely();
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(semantics('이메일로 로그인'), findsOneWidget);
      expect(semantics('받은편지함 화면'), findsNothing);
      await closeApp(tester, bed);
    },
  );
}
