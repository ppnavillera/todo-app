part of 'sync_engine.dart';

/// Pro 사용 바꾸기 (R15 `set_plan`, 5A 계약 4.6). 대기열에 넣지 않는다: 연결돼 있을 때만 바뀐다.
extension SyncEnginePlan on SyncEngine {
  /// 서버의 plan 을 바꾸고 성공하면 로컬 `entitlements` 를 바로 바꾼다. 오프라인·실패면 로컬을 그대로 두고 false.
  Future<bool> setPlan({required bool pro}) async {
    final plan = pro ? 'pro' : 'free';
    final call = Rpc.setPlan(newPlan: plan);
    var refreshed = false;
    while (true) {
      try {
        await _remote.rpc(call.name, call.args);
        break;
      } on RemoteException catch (e) {
        if (e.status == 401 && !refreshed && await _sessions.refreshSession()) {
          refreshed = true;
          continue;
        }
        return false;
      }
    }
    if (_disposed) {
      return true;
    }
    var updated = false;
    await _store.transaction(() async {
      for (final row in await _store.allRows('entitlements')) {
        await _store.putRow('entitlements', {...row, 'plan': plan});
        updated = true;
      }
    });
    // 서버의 version·시각을 받는다. 아직 당겨온 행이 없으면 이것이 첫 행이라 기다린다.
    final pulled = pull();
    if (!updated) {
      await pulled;
    } else {
      unawaited(pulled);
    }
    return true;
  }
}
