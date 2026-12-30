/// 맞추기 결과를 알림 쪽에 적용한다 (B-flutter §4.1). 본체(`ReminderScheduler`)와 주기 작업이 같은 순서를 쓴다:
/// 취소 → 예약 → 띄우기 직전에 대기 목록을 다시 보고 띄우기. 놓친 것이 많으면 하나로 묶는다 ([splitImmediate]).
library;

import 'dart:convert';

import '../../core/rules/policies/policies.dart';
import '../../core/rules/reminder_time/schedule_plan.dart';
import '../../core/rules/reminder_time/schedule_reconcile.dart';
import '../../platform/notifications/reminder_notifier.dart';
import '../local/local_store.dart';
import '../remote/remote.dart';
import 'reminder_source.dart';
import 'schedule_columns.dart';

/// 기기 전용 값의 열쇠: 본체가 읽은 기기 시간대 이름. 이름을 읽지 못하는 주기 작업이 쓴다 (00 §8.4).
const String deviceValueTimeZone = 'timeZoneName';

/// 기기 전용 값의 열쇠: 이 계정이 로그아웃했으면 `1`. 도는 중이던 주기 작업이 건 것을 취소하게 한다 (B §4.1).
const String deviceValueLoggedOut = 'loggedOut';

/// 기기 전용 값의 열쇠: 떠 있는 묶음 알림에 센 알림들(JSON). 묶음이 떠 있지 않으면 뜻이 없다.
const String deviceValueMissedBundle = 'missedBundle';

/// 기기 전용 값의 열쇠: 뜻 없는 값. 묶기의 트랜잭션을 쓰기로 시작하려고 적는다.
const String _missedBundleLock = 'missedBundleLock';

/// 띄운 뒤 예약만 지울 때 주는 태그: 우리 알림에는 태그가 없어, 방금 뜬 것은 남는다.
const String _pendingOnlyTag = 'pending-only';

/// `tasks` 행 전부 → 맞추기의 입력. 읽지 못한 할 일은 [unreadable] 에 넣는다(있던 예약을 지우지 않는다).
({List<ReminderSource> sources, Set<String> unreadable}) reminderSourcesOf(
  List<JsonRow> rows,
) {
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
  return (sources: sources, unreadable: unreadable);
}

/// [result] 를 적용한다. [stopped] 가 true 면 다음 것을 하지 않고 돌아온다. [missedBody] 는 「놓친 할일」 본문.
/// 하나라도 실패했으면 true: 다음에도 모두 다시 건다.
Future<bool> applyReminders(
  ReminderReconciliation result, {
  required ReminderNotifier notifier,
  required LocalStore store,
  required String missedBody,
  bool Function()? stopped,
}) async {
  bool halt() => stopped?.call() ?? false;
  var failed = false;
  // 띄울 것은 취소 목록에 있어도 여기서 지우지 않는다.
  final shown = {for (final item in result.show) item.id};
  for (final id in result.cancel) {
    if (halt()) {
      return failed;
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
    if (halt()) {
      return failed;
    }
    try {
      await _schedule(notifier, item, item.payload);
    } on ExactAlarmDenied {
      try {
        await _schedule(notifier, item, item.payload.copyWith(exact: false));
      } on Object {
        failed = true;
      }
    } on Object {
      failed = true; // 방금 지난 시각 등. 나머지는 건다.
    }
  }
  if (result.show.isNotEmpty && !halt()) {
    failed =
        await _showImmediate(
          result,
          notifier: notifier,
          store: store,
          missedBody: missedBody,
          halt: halt,
        ) ||
        failed;
  }
  return failed;
}

/// 바로 띄울 것을 띄운다. 띄우지 못한 것은 대기 목록에 남는다. 하나라도 실패했으면 true.
Future<bool> _showImmediate(
  ReminderReconciliation result, {
  required ReminderNotifier notifier,
  required LocalStore store,
  required String missedBody,
  required bool Function() halt,
}) async {
  var failed = false;
  List<int>? active;
  var show = result.show;
  try {
    active = await notifier.active();
  } on Object {
    // 자리를 알 수 없다: 놓친 것은 이번에 띄우지 않고 목록에 남긴다.
    failed = true;
    show = [
      for (final item in show)
        if (item.kind != ImmediateReminderKind.missed) item,
    ];
  }
  var bundle = const <ImmediateReminder>[];
  var counted = <String>{};
  final bundleUp = active?.contains(reminderMissedBundleId) ?? false;
  if (active != null) {
    if (bundleUp) {
      try {
        counted = await _countedInBundle(store);
      } on Object {
        failed = true;
      }
      // 떠 있는 묶음에 이미 센 것이 목록에 남았다(지우지 못했다): 다시 띄우지 않고 지운다.
      final rest = <ImmediateReminder>[];
      for (final item in show) {
        if (!counted.contains(_bundleKey(item))) {
          rest.add(item);
          continue;
        }
        try {
          await notifier.cancel(item.id, tag: _pendingOnlyTag);
        } on Object {
          failed = true;
        }
      }
      show = rest;
    }
    final split = splitImmediate(show, active: active);
    show = split.show;
    bundle = split.bundle;
  }

  // 그사이 시스템 알람이 울렸으면 목록에 없다.
  Future<bool> still(int id) async =>
      (await notifier.pending()).any((entry) => entry.id == id);

  // 묶음을 먼저 띄운다: 따로 띄운 것이 위에 온다.
  if (bundle.isNotEmpty && !halt()) {
    final List<ImmediateReminder> bundled;
    try {
      bundled = await _showBundle(
        result,
        bundle,
        notifier: notifier,
        store: store,
        halt: halt,
      );
    } on Object {
      // 따로 것도 띄우지 않는다: 자리를 묶음까지 넣어 나눴으므로 다음에 처음부터 다시 나눈다.
      return true;
    }
    // 센 것이 적혔다. 예약은 잠금을 놓은 뒤에 지운다: 여기서 멈추거나 실패해도 다음 맞추기가 다시 띄우지 않고 지운다.
    for (final item in bundled) {
      if (halt()) {
        return failed;
      }
      try {
        await notifier.cancel(item.id, tag: _pendingOnlyTag);
      } on Object {
        failed = true;
      }
    }
  }
  for (final item in show) {
    if (halt()) {
      return failed;
    }
    try {
      if (!await still(item.id)) {
        continue;
      }
      await notifier.show(
        id: item.id,
        title: item.title,
        body: item.kind == ImmediateReminderKind.missed ? missedBody : null,
        payload: item.payload.encode(),
        actions: item.payload.actions,
        onlyAlertOnce: true,
      );
      // 띄운 뒤에 지운다: 띄우지 못하면 목록에 남는다.
      await notifier.cancel(item.id, tag: _pendingOnlyTag);
    } on Object {
      failed = true;
    }
  }
  return failed;
}

/// 묶음을 띄우고 센 것을 적는다. 적은 뒤에 예약을 지울 것을 돌려준다. 띄우지 못했거나 적지 못했으면 던진다.
///
/// 본체와 주기 작업이 같은 DB 파일을 쓴다. 쓰기로 시작하는 트랜잭션 안에서 읽기·띄우기·적기를 해 둘의 묶기가 겹치지 않게
/// 한다. 바깥에서 읽은 떠 있는 목록은 낡았을 수 있어 여기서 다시 읽는다. 쓰기 잠금을 쥔 채라 알림 쪽 호출은
/// [reminderBundleCallTimeout] 만 기다리고, 예약 지우기는 여기서 하지 않는다.
Future<List<ImmediateReminder>> _showBundle(
  ReminderReconciliation result,
  List<ImmediateReminder> bundle, {
  required ReminderNotifier notifier,
  required LocalStore store,
  required bool Function() halt,
}) => store.transaction(() async {
  await store.setDeviceValue(_missedBundleLock, '');
  Future<T> bounded<T>(Future<T> call) =>
      call.timeout(reminderBundleCallTimeout);
  final listed = {for (final e in await bounded(notifier.pending())) e.id};
  final items = [
    for (final item in bundle)
      if (listed.contains(item.id)) item,
  ];
  if (items.isEmpty || halt()) {
    return const <ImmediateReminder>[];
  }
  final up = (await bounded(
    notifier.active(),
  ))!.contains(reminderMissedBundleId);
  // n 은 떠 있는 묶음에 센 것과 이번 것의 합집합이다. 지워진 묶음의 기록은 버린다.
  final keys = {
    if (up) ...await _countedInBundle(store),
    for (final item in items) _bundleKey(item),
  };
  await bounded(
    notifier.show(
      id: reminderMissedBundleId,
      title: reminderMissedMoreText.replaceFirst('{n}', '${keys.length}'),
      payload: MissedBundlePayload(
        userId: result.userId,
        at: result.now!,
      ).encode(),
      onlyAlertOnce: true,
    ),
  );
  // 띄운 뒤에 센 것으로 적는다.
  await store.setDeviceValue(deviceValueMissedBundle, jsonEncode([...keys]));
  return items;
});

String _bundleKey(ImmediateReminder item) =>
    '${item.payload.userId}|${item.id}|${item.payload.at.millisecondsSinceEpoch}';

/// 읽지 못하면 던진다. 적힌 값이 깨졌으면 빈 것으로 본다.
Future<Set<String>> _countedInBundle(LocalStore store) async {
  final text = await store.deviceValue(deviceValueMissedBundle);
  if (text == null) {
    return <String>{};
  }
  try {
    return {for (final key in jsonDecode(text) as List) '$key'};
  } on Object {
    return <String>{};
  }
}

Future<void> _schedule(
  ReminderNotifier notifier,
  ScheduledReminder item,
  ReminderPayload payload,
) => notifier.schedule(
  id: item.id,
  title: item.title,
  at: payload.at,
  payload: payload.encode(),
  exact: payload.exact,
  actions: payload.actions,
);
