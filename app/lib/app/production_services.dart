import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/clock/clock.dart';
import '../core/clock/scheduler.dart';
import '../data/local/drift_local_store.dart';
import '../data/local/open_database.dart';
import '../data/remote/supabase_auth_service.dart';
import '../data/remote/supabase_remote.dart';
import '../data/sync/id_generator.dart';
import '../data/sync/sync_engine.dart';
import '../platform/connectivity/connectivity.dart';
import 'app_services.dart';
import 'sync_session.dart';

/// 실제 서비스 연결: `Supabase.initialize` 가 끝난 뒤에 부른다.
AppServices createProductionServices() {
  final client = Supabase.instance.client;
  final auth = SupabaseAuthService(client);
  return AppServices(
    auth: auth,
    openSession: (userId) {
      final store = DriftLocalStore(openAppDatabase(userId));
      final engine = SyncEngine(
        userId: userId,
        remote: SupabaseRemote(client),
        store: store,
        clock: const SystemClock(),
        scheduler: const SystemScheduler(),
        sessions: auth,
        newId: secureUuidGenerator(),
      );
      return SyncSession(userId: userId, store: store, engine: engine, networkRecovery: networkRecoveryEvents());
    },
  );
}
