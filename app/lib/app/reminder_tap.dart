/// 알림과 「완료」 단추를 눌렀을 때 (B-flutter §4.1 「누르면 상세」, spec §5.11.6, 5C 계약 결13·결14).
///
/// 누름을 받는 곳([ReminderTapCenter])은 앱에 하나이고 로그인 전에도 산다. 처리([handleReminderTap])는 로그인한 묶음에서 한다.
/// 앱을 켠 누름은 화면이 다시 만들어지면 플러그인이 같은 것을 또 주므로, 처리한 것을 기기에도 적어 다시 처리하지 않는다.
/// 앱이 켜져 있을 때의 누름은 늘 사람이 새로 누른 것이라 그대로 처리한다(안내만 하고 남겨 둔 「완료」를 다시 누를 수 있다).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/clock/scheduler.dart';
import '../core/rules/policies/policies.dart';
import '../core/rules/reminder_time/schedule_reconcile.dart';
import '../data/local/local_store.dart';
import '../data/sync/session_link.dart';
import '../data/sync/sync_engine.dart';
import '../platform/notifications/reminder_notifier.dart';
import 'task_actions.dart';

/// 기기 전용 값의 열쇠: 처리한 누름의 목록(JSON).
const String deviceValueHandledTaps = 'handledTaps';

/// 누름 하나를 가리는 값: 알림 ID, 단추인지, 그 알림의 시점(묶음 알림은 띄운 시점).
String reminderTapKey(ReminderTap tap) {
  final at =
      ReminderPayload.tryParse(tap.payload)?.at ??
      MissedBundlePayload.tryParse(tap.payload)?.at;
  return '${tap.id}|${tap.done}|${at?.millisecondsSinceEpoch}';
}

/// 받아 둔 누름. [replayable] 이면 앱을 켠 누름이라 전에 처리한 것일 수 있다.
typedef QueuedTap = ({ReminderTap tap, bool replayable});

class ReminderTapCenter extends ChangeNotifier {
  ReminderTapCenter(this.notifier);

  final ReminderNotifier notifier;

  final List<QueuedTap> _queue = [];
  final Set<String> _handled = {};
  StreamSubscription<ReminderTap>? _sub;

  void start() {
    if (_sub != null) {
      return;
    }
    _sub = notifier.taps.listen(
      (tap) => _add(tap, replayable: false),
      onError: (Object _) {},
    );
    unawaited(
      notifier.launchTap().then((tap) {
        if (tap != null) {
          _add(tap, replayable: true);
        }
      }, onError: (Object _) {}),
    );
  }

  void _add(ReminderTap tap, {required bool replayable}) {
    final key = reminderTapKey(tap);
    if ((replayable && _handled.contains(key)) ||
        _queue.any((other) => reminderTapKey(other.tap) == key)) {
      return;
    }
    _queue.add((tap: tap, replayable: replayable));
    notifyListeners();
  }

  bool get hasTaps => _queue.isNotEmpty;

  /// 다음 누름. 없으면 null.
  QueuedTap? take() {
    if (_queue.isEmpty) {
      return null;
    }
    final next = _queue.removeAt(0);
    _handled.add(reminderTapKey(next.tap));
    return next;
  }

  /// 처리하지 못했다(저장 실패, 처리 중 세션이 끝남): 처리한 것으로 남기지 않는다.
  void forget(ReminderTap tap) => _handled.remove(reminderTapKey(tap));

  /// 이번 실행에서 꺼낸 것들. 로그인 전에 안내로 끝낸 것을 다음 묶음의 기기 기록에 옮긴다.
  Set<String> get handledKeys => Set.unmodifiable(_handled);

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }
}

/// 기기에 적어 둔 처리 목록에 [keys] 를 더한다.
Future<void> rememberReminderTaps(
  LocalStore store,
  Iterable<String> keys,
) async {
  if (keys.isEmpty) {
    return;
  }
  final saved = await _handledIn(store);
  final merged = [...saved.where((k) => !keys.contains(k)), ...keys];
  final start = merged.length > reminderTapMemory
      ? merged.length - reminderTapMemory
      : 0;
  await store.setDeviceValue(
    deviceValueHandledTaps,
    jsonEncode(merged.sublist(start)),
  );
}

Future<List<String>> _handledIn(LocalStore store) async {
  final text = await store.deviceValue(deviceValueHandledTaps);
  if (text == null) {
    return const [];
  }
  try {
    return [for (final key in jsonDecode(text) as List) '$key'];
  } on Object {
    return const [];
  }
}

/// 로그인한 묶음에서 누름 하나를 처리한다. [alive] 가 false 가 되면(세션이 끝남) 아무것도 더 하지 않는다.
///
/// 「완료」는 **저장한 뒤에** 알림을 지운다. 본문을 누르면 [openDetail]. 다른 계정의 것·지워진 것은 [gone].
/// 놓친 알림을 묶은 것을 누르면 [openToday] (다른 계정의 것이면 아무것도 하지 않는다).
Future<void> handleReminderTap(
  QueuedTap queued, {
  required ReminderTapCenter center,
  required LocalStore store,
  required SyncEngine engine,
  required TaskActions actions,
  required Future<void> restored,
  required Scheduler scheduler,
  required String userId,
  required bool Function() alive,
  required void Function(String taskId) openDetail,
  required void Function() openToday,
  required void Function() gone,
}) async {
  final tap = queued.tap;
  final key = reminderTapKey(tap);
  try {
    if (queued.replayable && (await _handledIn(store)).contains(key)) {
      return;
    }
    // 묶음 알림은 할 일 하나를 가리키지 않는다: 삭제 확정·당겨오기를 기다리지 않는다.
    if (MissedBundlePayload.tryParse(tap.payload) case final bundle?) {
      if (!alive()) {
        center.forget(tap);
        return;
      }
      if (bundle.userId == userId) {
        openToday();
      }
      await rememberReminderTaps(store, [key]);
      return;
    }
    await restored; // 앞 실행이 확정하다 만 삭제가 로컬에 반영된 뒤에 본다
    // 다른 기기에서 지운 것을 알려면 당겨온 뒤에 본다. 끊겨 있으면 곧 끝난다.
    try {
      await boundedWait(
        engine.firstPulled,
        scheduler: scheduler,
        timeout: reminderTapPullWait,
      );
    } on WaitTimeout {
      // 로컬 값대로 처리한다. 알림은 저장한 뒤에야 지우므로 그 전에 앱이 닫혀도 남는다.
    }
    if (!alive()) {
      center.forget(tap);
      return;
    }
    final payload = ReminderPayload.tryParse(tap.payload);
    final row = payload == null || payload.userId != userId
        ? null
        : await store.getRow('tasks', payload.taskId);
    if (!alive()) {
      center.forget(tap);
      return;
    }
    if (row == null || row['deleted_at'] != null) {
      gone();
    } else if (await actions.isPendingDeleteNow(payload!.taskId)) {
      // 지우려는 할 일: 아무것도 하지 않는다. 「완료」 알림은 남긴다(↶ 뒤에 다시 누를 수 있다). 처리한 것으로는 적는다:
      // 안드로이드 플러그인은 새 누름의 intent 도 앱을 켠 누름으로 다시 주므로, 안 적으면 ↶ 뒤에 저절로 완료된다. 새로 누른
      // 것은 이 목록을 보지 않는다.
      await rememberReminderTaps(store, [key]);
      return;
    } else if (tap.done) {
      await actions.complete(payload.taskId); // ↶ 대상이 되고, 삭제 대기 하위는 닫지 않는다
    } else {
      openDetail(payload.taskId);
    }
    await rememberReminderTaps(store, [key]);
    // 「완료」를 누른 알림은 저절로 지워지지 않는다.
    if (tap.done) {
      await center.notifier.cancel(tap.id);
    }
  } on Object {
    center.forget(tap); // 알림은 남아 있다: 다시 누를 수 있다.
  }
}
