// 받침이 플러그인과 같은 뜻인지 — 틀리면 뒤의 앱 시험이 틀린 구현을 통과시킨다 (plan-5c-check 3.1).
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../support/fake_notifier.dart';

void main() {
  final now = DateTime.utc(2027, 6, 10);
  final later = now.add(const Duration(hours: 1));
  late FakeNotifier fake;

  setUp(() => fake = FakeNotifier(now: () => now));

  test('B §4.1 알람만 없어지면 목록에 남고 울리지 않는다', () async {
    await fake.schedule(id: 1, title: 'a', at: later);
    fake.dropAlarms();
    fake.fire(1);
    expect((await fake.pending()).single.id, 1);
    expect(fake.shown, isEmpty);
  });

  test('B §4.1 울리면 목록에서 지워지고 떠 있다', () async {
    await fake.schedule(id: 1, title: 'a', at: later);
    fake.fire(1);
    expect(await fake.pending(), isEmpty);
    expect(fake.shown.keys, [(1, null)]);
    expect(fake.alerts, [1]);
  });

  test('B §4.1 지난 시각과 권한 없는 정확 알람은 오류', () async {
    await expectLater(
      fake.schedule(id: 1, title: 'a', at: now),
      throwsArgumentError,
    );
    fake.exactAllowed = false;
    await expectLater(
      fake.schedule(id: 1, title: 'a', at: later),
      throwsA(isA<ExactAlarmDenied>()),
    );
    await fake.schedule(id: 1, title: 'a', at: later, exact: false);
    expect(fake.alarms, {1});
  });

  test('B §4.1 태그를 준 취소는 태그 없는 떠 있는 알림을 남긴다', () async {
    await fake.schedule(id: 1, title: 'a', at: later);
    fake.fire(1);
    await fake.cancel(1, tag: 'none');
    await fake.show(id: 1, title: 'a', onlyAlertOnce: true);
    expect(fake.shown.length, 1);
    expect(fake.alerts, [1]);
    await fake.cancel(1);
    expect(fake.shown, isEmpty);
  });

  test('B §4.1 목록을 읽은 뒤 멈춘 사이에 울려도 읽은 것을 돌려준다', () async {
    await fake.schedule(id: 1, title: 'a', at: later);
    final gate = fake.gate = Completer<void>();
    final read = fake.pending();
    fake.fire(1);
    gate.complete();
    expect((await read).single.id, 1);
    expect(fake.listed, isEmpty);
  });

  test('§5.11.6 「완료」를 누르면 기본값에서는 알림이 사라진다', () async {
    await fake.show(id: 1, title: 'a', payload: 'p', actions: true);
    expect(fake.tapAction(1).payload, 'p');
    expect(fake.shown, isEmpty);
    fake.actionCancelsNotification = false;
    await fake.show(id: 2, title: 'b', actions: true);
    fake.tapAction(2);
    expect(fake.shown.keys, [(2, null)]);
  });
}
