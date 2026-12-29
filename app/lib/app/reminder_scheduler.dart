/// 기기 알림을 할 일에 맞추는 곳 — B-flutter §4.1 「다시 예약하는 때」, 5C 계약.
///
/// 무엇을 걸고 지울지는 순수 규칙(`schedule_reconcile.dart`)이 정하고, 여기는 언제 부르는지와 순서(취소 → 예약 → 띄우기)를
/// 맡는다. 한 번에 하나만 돌고, 도는 중 온 요청은 끝난 뒤 한 번 더 돈다. 로그인한 사용자 묶음에 하나다.
library;

import 'dart:async';

import '../core/clock/clock.dart';
import '../core/clock/scheduler.dart';
import '../core/rules/policies/policies.dart';
import '../core/rules/reminder_time/schedule_plan.dart';
import '../core/rules/reminder_time/schedule_reconcile.dart';
import '../data/local/local_store.dart';
import '../data/remote/remote.dart';
import '../data/schedule/reminder_source.dart';
import '../data/schedule/schedule_columns.dart';
import '../features/reminder/reminder_strings.dart' as str;
import '../platform/notifications/reminder_notifier.dart';
import 'app_time_zones.dart';

/// 기기 전용 값의 열쇠: 본체가 읽은 기기 시간대 이름. 이름을 읽지 못하는 주기 작업이 쓴다 (00 §8.4).
const String deviceValueTimeZone = 'timeZoneName';

/// 바로 띄우기 전에 예약만 지울 때 주는 태그: 우리 알림에는 태그가 없어, 방금 뜬 것은 남는다.
const String _pendingOnlyTag = 'pending-only';

class ReminderScheduler {
  ReminderScheduler({
    required this.notifier,
    required this.store,
    required this.userId,
    required this.clock,
    required this.scheduler,
    required this.timeZones,
  });

  final ReminderNotifier notifier;
  final LocalStore store;
  final String userId;
  final Clock clock;
  final Scheduler scheduler;
  final AppTimeZones timeZones;

  /// 앞 묶음이 다른 계정이었다: 처음 맞추기 전에 예약과 떠 있는 알림을 모두 지운다. [start] 전에 정한다.
  bool clearFirst = false;

  bool _started = false;
  bool _stopped = false;
  bool _background = false;

  /// 다음 맞추기가 「새 시작」이다: 시스템 알람이 없을 수 있어 앞으로의 것을 모두 다시 건다.
  bool _fresh = true;
  bool _wanted = false;
  Future<void>? _loop;
  Future<List<JsonRow>>? _preloaded;
  Future<void> _zoneReady = Future<void>.value();
  ScheduledTask? _later;
  StreamSubscription<List<JsonRow>>? _rows;
  String? _savedZone;

  /// 세션 시작. 할 일 읽기는 여기서 바로 건다(큰 당겨오기의 트랜잭션 뒤에 서지 않게). 계산은 [zoneReady] 뒤에 한다.
  void start({Future<void>? zoneReady}) {
    if (_started) {
      return;
    }
    _started = true;
    _preloaded = store.allRows('tasks')..ignore();
    _zoneReady = _bounded(zoneReady ?? timeZones.refresh(), reminderZoneWait);
    _rows = store.watchRows('tasks').listen(
      (_) => _requestSoon(),
      onError: (Object _) {},
    );
    timeZones.addListener(_requestSoon);
    unawaited(request());
  }

  /// 지금 맞춘다. 도는 중이면 끝난 뒤 한 번 더 한다. 돌려주는 값은 그것까지 끝나면 끝난다.
  Future<void> request() {
    _later?.cancel();
    _later = null;
    if (_stopped || !_started) {
      return Future<void>.value();
    }
    _wanted = true;
    return _loop ??= _drain();
  }

  /// 앱이 뒤에 있는 동안에는 모으지 않는다: 뒤에 간 앱은 멈출 수 있다.
  void setBackground(bool background) {
    _background = background;
    if (background && _later != null) {
      unawaited(request());
    }
  }

  void _requestSoon() {
    if (_stopped) {
      return;
    }
    if (_background) {
      unawaited(request());
      return;
    }
    _later?.cancel();
    _later = scheduler.after(
      reminderReconcileDelay,
      () => unawaited(request()),
    );
  }

  /// 세션이 끊겼다(로그아웃이 아니다): 예약을 남기고, 저장된 마지막 상태로 한 번 맞춘 뒤 멈춘다.
  Future<void> finish() async {
    if (_stopped) {
      return;
    }
    await _bounded(request(), reminderCloseWait);
    await stop();
  }

  /// 로그아웃: 멈추고 예약과 떠 있는 알림을 모두 지운다. 알림 쪽이 답하지 않아도 [reminderCloseWait] 뒤에는 끝난다.
  Future<void> clear() async {
    final running = _loop;
    await stop();
    await _bounded(() async {
      await running;
      await notifier.cancelAll();
    }(), reminderCloseWait);
  }

  /// 더 맞추지 않는다. 도는 것은 다음 걸기 전에 그만둔다.
  Future<void> stop() async {
    _stopped = true;
    _later?.cancel();
    _later = null;
    timeZones.removeListener(_requestSoon);
    final rows = _rows;
    _rows = null;
    await rows?.cancel();
  }

  /// [work] 가 끝나거나 [limit] 이 지나면 끝난다. 오류는 삼킨다.
  Future<void> _bounded(Future<void> work, Duration limit) {
    final done = Completer<void>();
    void complete() {
      if (!done.isCompleted) {
        done.complete();
      }
    }

    final timer = scheduler.after(limit, complete);
    unawaited(
      work.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
        timer.cancel();
        complete();
      }),
    );
    return done.future;
  }

  Future<void> _drain() async {
    try {
      await _zoneReady;
      while (_wanted && !_stopped) {
        _wanted = false;
        try {
          await _reconcile();
        } on Object {
          // 읽지 못했거나 알림 쪽이 실패했다: 빈 목록으로 맞추지 않는다. 다음 요청에 다시 한다.
        }
      }
    } finally {
      _loop = null;
    }
  }

  Future<void> _reconcile() async {
    final preloaded = _preloaded;
    _preloaded = null;
    final rows = await (preloaded ?? store.allRows('tasks'));
    if (_stopped) {
      return;
    }
    _rememberZone();
    if (clearFirst) {
      await notifier.cancelAll();
      clearFirst = false;
    }
    var pending = await notifier.pending();
    final othersLeft = pending.any((entry) {
      final payload = ReminderPayload.tryParse(entry.payload);
      return payload != null && payload.userId != userId;
    });
    if (othersLeft && !_stopped) {
      await notifier.cancelAll(); // 떠 있는 앞 사람의 알림까지 지운다
      pending = const [];
    }
    final sources = <ReminderSource>[];
    final unreadable = <String>{};
    for (final row in rows) {
      try {
        if (ScheduleColumns.fromRow(row).unreadable) {
          unreadable.add('${row['id']}');
        }
        sources.add(reminderSourceFromRow(row));
      } on Object {
        unreadable.add('${row['id']}');
      }
    }
    final exact = await notifier.canScheduleExact();
    final result = reconcileReminders(
      sources: sources,
      pending: pending,
      now: clock.now().toUtc(),
      deviceZone: timeZones.zones.deviceZone,
      userId: userId,
      exact: exact,
      freshStart: _fresh,
      unreadable: unreadable,
    );
    var failed = false;
    final shown = {for (final item in result.show) item.id};
    for (final id in result.cancel) {
      if (_stopped) {
        return;
      }
      if (!shown.contains(id)) {
        try {
          await notifier.cancel(id);
        } on Object {
          failed = true;
        }
      }
    }
    for (final item in result.schedule) {
      if (_stopped) {
        return;
      }
      try {
        await _schedule(item, item.payload);
      } on ExactAlarmDenied {
        try {
          await _schedule(item, item.payload.copyWith(exact: false));
        } on Object {
          failed = true;
        }
      } on Object {
        failed = true; // 방금 지난 시각 등. 나머지는 건다.
      }
    }
    for (final item in result.show) {
      if (_stopped) {
        return;
      }
      try {
        // 그사이 시스템 알람이 울렸으면 목록에 없다.
        final still = await notifier.pending();
        if (!still.any((entry) => entry.id == item.id)) {
          continue;
        }
        await notifier.cancel(item.id, tag: _pendingOnlyTag);
        await notifier.show(
          id: item.id,
          title: item.title,
          body: item.kind == ImmediateReminderKind.missed
              ? str.missedReminderBody
              : null,
          payload: item.payload.encode(),
          actions: item.payload.actions,
          onlyAlertOnce: true,
        );
      } on Object {
        failed = true;
      }
    }
    // 걸지 못한 것이 있으면 다음에도 모두 다시 건다: 목록에만 남은 것을 「이미 걸림」으로 넘기지 않게.
    _fresh = failed && _fresh;
  }

  Future<void> _schedule(ScheduledReminder item, ReminderPayload payload) =>
      notifier.schedule(
        id: item.id,
        title: item.title,
        at: payload.at,
        payload: payload.encode(),
        exact: payload.exact,
        actions: payload.actions,
      );

  void _rememberZone() {
    final name = timeZones.storableName;
    if (name == null || name == _savedZone) {
      return;
    }
    _savedZone = name;
    // 기다리지 않는다: 큰 당겨오기 뒤에 서서 알림이 늦지 않게.
    unawaited(
      store.setDeviceValue(deviceValueTimeZone, name).catchError((Object _) {
        _savedZone = null;
      }),
    );
  }
}
