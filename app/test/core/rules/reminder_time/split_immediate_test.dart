/// 바로 띄울 것을 따로·묶음으로 나누기 — spec §5.10.3, 2026-12-30 사람 결정.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/reminder_time/schedule_reconcile.dart';

ImmediateReminder _item(
  int id, {
  ImmediateReminderKind kind = ImmediateReminderKind.missed,
}) => ImmediateReminder(
  id,
  '$id',
  ReminderPayload(
    userId: 'u',
    taskId: 't$id',
    occurrenceStart: DateTime.utc(2027, 6, 10),
    at: DateTime.utc(2027, 6, 10, 0, id),
    exact: true,
    actions: true,
  ),
  kind,
);

List<int> _ids(List<ImmediateReminder> items) => [for (final i in items) i.id];

void main() {
  test('§5.10.3 [추정] 놓친 것 41건: 늦은 40건 따로, 가장 이른 1건 묶음', () {
    final split = splitImmediate([
      for (var i = 0; i < 41; i++) _item(i),
    ], active: const []);
    expect(_ids(split.show), [for (var i = 1; i < 41; i++) i]);
    expect(_ids(split.bundle), [0]);
  });

  test('§5.10.3 보통 알림은 묶지 않고 40건에 세지 않으며 자리를 먼저 받는다', () {
    final items = [
      for (var i = 0; i < 45; i++) _item(i),
      for (var i = 45; i < 55; i++)
        _item(i, kind: ImmediateReminderKind.normal),
    ];
    final split = splitImmediate(items, active: const []);
    expect(_ids(split.bundle), [0, 1, 2, 3, 4]);
    // 50 - 머리 1 - 묶음 1 = 48: 보통 10 + 늦은 놓친 38.
    expect(_ids(split.show), [for (var i = 7; i < 55; i++) i]);
  });

  test('§5.10.3 떠 있는 묶음과 같은 ID 를 다시 띄우는 것은 자리를 더 쓰지 않는다', () {
    final split = splitImmediate(
      [for (var i = 0; i < 42; i++) _item(i)],
      active: [
        reminderMissedBundleId,
        41,
        for (var i = 0; i < 46; i++) 100 + i,
      ],
    );
    expect(_ids(split.bundle), [0, 1]);
    expect(_ids(split.show), [40, 41]);
  });

  test('§5.10.3 이미 40건이 떠 있고 묶음이 없으면 놓친 것을 모두 묶는다 (39건이면 따로)', () {
    final items = [for (var i = 0; i < 5; i++) _item(i)];
    final full = splitImmediate(
      items,
      active: [for (var i = 0; i < 40; i++) 100 + i],
    );
    expect(full.show, isEmpty);
    expect(_ids(full.bundle), [0, 1, 2, 3, 4]);
    final below = splitImmediate(
      items,
      active: [for (var i = 0; i < 39; i++) 100 + i],
    );
    expect(below.bundle, isEmpty);
    expect(_ids(below.show), [0, 1, 2, 3, 4]);
    // 묶음이 떠 있으면 자리만큼 따로 띄운다.
    final up = splitImmediate(
      items,
      active: [reminderMissedBundleId, for (var i = 0; i < 40; i++) 100 + i],
    );
    expect(up.bundle, isEmpty);
    expect(_ids(up.show), [0, 1, 2, 3, 4]);
  });

  test('§5.10.3 묶음 자리가 없으면 묶지 않는다', () {
    final split = splitImmediate(
      [for (var i = 0; i < 42; i++) _item(i)],
      active: [for (var i = 0; i < 49; i++) 100 + i],
    );
    expect(split.bundle, isEmpty);
    expect(split.show, isEmpty);
  });

  test('§5.11.6 묶음의 payload 는 알림 payload 로 읽히지 않고 서로도 섞이지 않는다', () {
    final text = MissedBundlePayload(
      userId: 'u',
      at: DateTime.utc(2027),
    ).encode();
    expect(ReminderPayload.tryParse(text), isNull);
    expect(MissedBundlePayload.tryParse(text)!.at, DateTime.utc(2027));
    expect(MissedBundlePayload.tryParse(_item(1).payload.encode()), isNull);
    expect(MissedBundlePayload.tryParse('깨짐'), isNull);
    expect(MissedBundlePayload.tryParse(null), isNull);
  });
}
