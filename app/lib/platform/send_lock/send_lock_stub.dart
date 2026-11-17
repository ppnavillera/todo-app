import '../../data/sync/send_lock.dart';

/// 웹이 아닌 플랫폼(안드로이드)과 테스트: 늘 권한 있음 (Q33: 안드로이드는 해당 없음).
SendLock createSendLock(String userId) => const AlwaysSendLock();
