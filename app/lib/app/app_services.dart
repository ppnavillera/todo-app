import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_service.dart';
import 'reminder_tap.dart';
import 'sync_session.dart';

/// 사용자 ID 로 로컬 DB·동기화 엔진 묶음을 만든다.
typedef SyncSessionFactory = SyncSession Function(String userId);

/// 앱이 주입받는 서비스 모음. 테스트는 가짜 인증·가짜 원격·가짜 시계·메모리 DB 를 담아 넘긴다.
class AppServices {
  const AppServices({
    required this.auth,
    required this.openSession,
    this.reminderTaps,
  });

  final AuthService auth;
  final SyncSessionFactory openSession;

  /// 알림 누름을 받는 곳. 알림이 없는 플랫폼·시험은 null.
  final ReminderTapCenter? reminderTaps;
}

/// [AppServices] — `TodoApp` 이 `ProviderScope` 로 덮어쓴다.
final appServicesProvider = Provider<AppServices>(
  (ref) => throw UnimplementedError('appServicesProvider 를 덮어써야 한다'),
);

/// 로그인한 사용자의 [SyncSession] — 받은편지함 화면 쪽에서 `ProviderScope` 로 덮어쓴다.
final syncSessionProvider = Provider<SyncSession>(
  (ref) => throw UnimplementedError('syncSessionProvider 를 덮어써야 한다'),
);
