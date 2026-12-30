/// 알림을 저장한 뒤의 권한·안내 — 5C 계약 3장, plan-5c-check S27.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/app/reminder_permissions.dart';

import '../support/fake_notifier.dart';
import '../support/memory_local_store.dart';

void main() {
  late FakeNotifier notifier;
  late ReminderPermissions permissions;
  late List<String> notices;
  late int asked;
  late int changed;
  bool? answer;

  setUp(() {
    notifier = FakeNotifier(now: () => DateTime.utc(2027, 6, 10));
    permissions = ReminderPermissions(
      notifier: notifier,
      store: MemoryLocalStore(),
    );
    notices = [];
    asked = 0;
    changed = 0;
    answer = false;
  });

  Future<void> save() => permissions.onReminderSaved(
    askExact: () async {
      asked++;
      return answer;
    },
    notice: notices.add,
    changed: () => changed++,
  );

  test('B §4.1 ITEM-181 알림 권한이 없으면 묻고, 거부되면 안내한다', () async {
    notifier
      ..notificationsAllowed = false
      ..grantPermission = false;
    await save();
    expect(notifier.calls, contains('requestPermission'));
    expect(notices, ['알림이 꺼져 있습니다. 기기 설정에서 켜 주세요.']);
    expect(asked, 0);
  });

  test('B §4.1 S27 채널이 꺼져 있어도 같은 안내를 한다', () async {
    notifier.channelBlocked = true;
    await save();
    expect(notices, ['알림이 꺼져 있습니다. 기기 설정에서 켜 주세요.']);
  });

  test('B §4.1 ITEM-181 정확한 알람이 없으면 한 번 묻고, 「나중에」면 늦음 안내를 한 번만 한다', () async {
    notifier.exactAllowed = false;
    await save();
    await save();
    expect(asked, 1);
    expect(notices, ['정확한 알람이 꺼져 있어 알림이 늦게 울릴 수 있습니다.']);
    expect(notifier.calls, isNot(contains('requestExactAlarm')));
  });

  test('B §4.1 ITEM-181 「설정 열기」로 허용하면 안내 없이 다시 맞춘다', () async {
    notifier.exactAllowed = false;
    answer = true;
    await save();
    expect(notifier.calls, contains('requestExactAlarm'));
    expect(notices, isEmpty);
    expect(changed, 1);
  });

  test('B §4.1 ITEM-181 설정 화면에서 허용하지 않고 돌아오면 늦음 안내를 한다', () async {
    notifier
      ..exactAllowed = false
      ..grantExact = false;
    answer = true;
    await save();
    expect(notices, hasLength(1));
  });

  test('B §4.1 안내 창을 띄우지 못하면 다음 저장에 다시 묻는다', () async {
    notifier.exactAllowed = false;
    answer = null;
    await save();
    await save();
    expect(asked, 2);
    expect(notices, isEmpty);
  });

  test('B §4.1 권한이 모두 있으면 아무것도 묻지 않는다', () async {
    await save();
    expect([asked, changed, notices], [0, 0, isEmpty]);
    expect(notifier.calls, isEmpty);
  });
}
