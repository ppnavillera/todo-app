import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/rules/reminder_time/reminder_time.dart';
import 'package:todo_app/core/rules/time/wall_clock.dart';
import '../../../support/zones.dart';

String s(ReminderOption o) => o.kind == ReminderOptionKind.head
    ? '[${o.label}]'
    : '${o.kind.name}:${o.trigger!.format().replaceFirst('TRIGGER', 'T')}${o.checked ? '*' : ''}';

List<String> build({
  bool allDay = false,
  String? start = '2026-10-21T09:00',
  String? due = '2026-10-21T11:00',
  List<String> existing = const [],
  List<String> recent = const [],
  bool endOnTime = true,
  bool forbid = false,
}) => [
  for (final o in buildReminderOptions(
    isAllDay: allDay,
    start: start == null ? null : parseWall(start),
    due: due == null ? null : parseWall(due),
    existing: existing,
    recent: recent,
    endAnchorOnTimeSetting: endOnTime,
    forbidEndAnchorSetting: forbid,
  ))
    s(o),
];

void main() {
  forEachZone('§5.10.2 알림 선택 목록', (zone, zoneName) {
    group('§5.10.2 고정 프리셋 [확인]', () {
      test(
        '§5.10.2 시간 지정 프리셋 5개: 정각에 PT0S · 5분 일찍 -PT5M · 30분 일찍 -PT30M · 1시간 일찍 -PT1H · 하루 일찍 -P1D',
        () {
          expect(timedPresetTriggers, [
            'TRIGGER:PT0S',
            'TRIGGER:-PT5M',
            'TRIGGER:-PT30M',
            'TRIGGER:-PT1H',
            'TRIGGER:-P1D',
          ]);
        },
      );

      test(
        '§5.10.2 종일 프리셋 5개: 당일·1일 전·2일 전·3일 전·7일 전 09:00 = PT9H · -PT15H · -P1DT15H · -P2DT15H · -P6DT15H',
        () {
          expect(allDayPresetTriggers, [
            'TRIGGER:PT9H',
            'TRIGGER:-PT15H',
            'TRIGGER:-P1DT15H',
            'TRIGGER:-P2DT15H',
            'TRIGGER:-P6DT15H',
          ]);
        },
      );

      test('§5.10.2 「n일 전 오전 9시」: n=0 → +9시간, n=1 → −15시간, n=2 → −1일 15시간', () {
        expect(allDayDaysBefore(0).format(), 'TRIGGER:PT9H');
        expect(allDayDaysBefore(1).format(), 'TRIGGER:-PT15H');
        expect(allDayDaysBefore(2).format(), 'TRIGGER:-P1DT15H');
      });

      test(
        '§5.10.2 종일 프리셋은 종일 할 일의 시작 00:00 기준으로 당일 09:00 · 전날 09:00 · 이틀 전 09:00 (산술)',
        () {
          final start = parseWall('2026-10-21T00:00');
          String at(int n) => formatWall(
            reminderAt(allDayDaysBefore(n), start: start, isAllDay: true)!,
          );
          expect(
            [at(0), at(1), at(2)],
            ['2026-10-21T09:00', '2026-10-20T09:00', '2026-10-19T09:00'],
          );
        },
      );
    });

    group('§5.10.2 구성 순서 [확인]', () {
      test('§5.10.2 머리 → 프리셋 5(사용자 알림은 시간 순 자리) → 끝 기준 → 머리 → 최근 사용 2개', () {
        expect(
          build(
            existing: ['TRIGGER:-PT15M'],
            recent: ['TRIGGER:-PT10M', 'TRIGGER:-PT20M', 'TRIGGER:-PT25M'],
          ),
          [
            '[preset]',
            'preset:T:PT0S',
            'preset:T:-PT5M',
            'existing:T:-PT15M*',
            'preset:T:-PT30M',
            'preset:T:-PT1H',
            'preset:T:-P1D',
            'endAnchorOnTime:T;RELATED=END:PT0S',
            '[recent]',
            'recent:T:-PT10M',
            'recent:T:-PT20M',
          ],
        );
      });

      test('§5.10.2 사용자 알림 자리: 정시 뒤의 것은 맨 위, 가장 이른 것은 맨 아래, 여럿은 시간 순', () {
        expect(
          build(
            due: null,
            existing: [
              'TRIGGER:-P14D',
              'TRIGGER:-PT1H30M',
              'TRIGGER:PT30M',
              'TRIGGER:-PT2M',
              'TRIGGER:-PT3M',
            ],
          ),
          [
            '[preset]',
            'existing:T:PT30M*',
            'preset:T:PT0S',
            'existing:T:-PT2M*',
            'existing:T:-PT3M*',
            'preset:T:-PT5M',
            'preset:T:-PT30M',
            'preset:T:-PT1H',
            'existing:T:-PT1H30M*',
            'preset:T:-P1D',
            'existing:T:-P14D*',
          ],
        );
      });

      test('§5.10.2 종일의 사용자 알림도 시간 순 자리: 당일 10:30 · 1일 전 09:30 · 2주 전', () {
        expect(
          build(
            allDay: true,
            start: '2026-10-21T00:00',
            due: null,
            existing: [
              'TRIGGER:-P13DT15H',
              'TRIGGER:-PT14H30M',
              'TRIGGER:PT10H30M',
            ],
          ),
          [
            '[preset]',
            'existing:T:PT10H30M*',
            'preset:T:PT9H',
            'existing:T:-PT14H30M*',
            'preset:T:-PT15H',
            'preset:T:-P1DT15H',
            'preset:T:-P2DT15H',
            'preset:T:-P6DT15H',
            'existing:T:-P13DT15H*',
          ],
        );
      });

      test('§5.10.2 같은 사용자 알림이 두 번 있으면 한 줄', () {
        expect(
          build(
            due: null,
            existing: ['TRIGGER:-PT15M', 'TRIGGER:-PT900S'],
          ).where((e) => e.startsWith('existing')).length,
          1,
        );
      });

      test(
        '§5.10.2 기존 알림이 프리셋과 같으면(근사 밀리초) 그 자리에 체크하고 사용자 알림 줄을 내지 않는다 (-PT5M, -PT24H = -P1D)',
        () {
          final list = build(existing: ['TRIGGER:-PT5M', 'TRIGGER:-PT24H']);
          expect(list.contains('preset:T:-PT5M*'), isTrue);
          expect(list.contains('preset:T:-P1D*'), isTrue);
          expect(list.any((e) => e.startsWith('existing')), isFalse);
        },
      );

      test('§5.10.2 최근 사용에서 이미 목록에 있는 것(프리셋·사용자 알림)과 겹친 것은 뺀다', () {
        final list = build(
          existing: ['TRIGGER:-PT10M'],
          recent: [
            'TRIGGER:-PT5M',
            'TRIGGER:-PT10M',
            'TRIGGER:-PT15M',
            'TRIGGER:-PT900S',
          ],
        );
        expect(list.where((e) => e.startsWith('recent')).toList(), [
          'recent:T:-PT15M',
        ]);
      });

      test(
        '§5.10.2 2번 설정(켜지면 끝 기준 정시 항목): 꺼짐이면 3번 조건으로 끝 기준 항목 1개가 대신 들어간다',
        () {
          expect(build().where((e) => e.startsWith('endAnchor')).toList(), [
            'endAnchorOnTime:T;RELATED=END:PT0S',
          ]);
          expect(
            build(
              endOnTime: false,
            ).where((e) => e.startsWith('endAnchor')).toList(),
            ['endAnchor:T;RELATED=END:PT0S'],
          );
        },
      );

      test('§5.10.2 3번: 별도 금지 설정이 켜지면 끝 기준 항목을 넣지 않는다', () {
        expect(
          build(
            endOnTime: false,
            forbid: true,
          ).any((e) => e.startsWith('endAnchor')),
          isFalse,
        );
      });

      test('§5.10.4 마감이 없거나 마감 = 시작이거나 종일이면 끝 기준 항목이 없다 (설정과 무관)', () {
        for (final onTime in [true, false]) {
          bool hasEnd(List<String> list) =>
              list.any((e) => e.startsWith('endAnchor'));
          expect(hasEnd(build(endOnTime: onTime, due: null)), isFalse);
          expect(
            hasEnd(build(endOnTime: onTime, due: '2026-10-21T09:00')),
            isFalse,
          );
          expect(
            hasEnd(
              build(
                endOnTime: onTime,
                allDay: true,
                start: '2026-10-21T00:00',
                due: '2026-10-23T00:00',
              ),
            ),
            isFalse,
          );
        }
      });

      test(
        '§5.10.4 끝 기준 조건이 아니면 끝 기준 최근 알림도 뺀다. 저장돼 있는 끝 기준 알림은 사용자 줄로 남긴다',
        () {
          final list = build(
            due: null,
            existing: ['TRIGGER;RELATED=END:-PT30M'],
            recent: ['TRIGGER;RELATED=END:-PT10M', 'TRIGGER:-PT15M'],
          );
          expect(list.last, 'recent:T:-PT15M');
          expect(list.where((e) => e.contains('RELATED')).toList(), [
            'existing:T;RELATED=END:-PT30M*',
          ]);
        },
      );

      test('§5.10.2 끝 기준 사용자 알림은 끝 기준 항목 뒤', () {
        final list = build(existing: ['TRIGGER;RELATED=END:-PT30M']);
        expect(
          list.indexOf('existing:T;RELATED=END:-PT30M*'),
          list.indexOf('endAnchorOnTime:T;RELATED=END:PT0S') + 1,
        );
      });
    });

    group('§5.10.2 선택 결과 (Q43)', () {
      test(
        '§5.10.2 Q43 고르지 않은 항목(과 머리)은 빠지고 순서는 구성 순서 그대로다 (정렬 기준을 만들지 않음)',
        () {
          final options = buildReminderOptions(
            isAllDay: false,
            start: parseWall('2026-10-21T09:00'),
            due: null,
            existing: ['TRIGGER:-P1D', 'TRIGGER:PT0S', 'TRIGGER:-PT15M'],
          );
          final picked = selectedReminders(options);
          // 구성 순서: 정각에 → 사용자 알림(-PT15M, 시간 순 자리) → 하루 일찍. 입력 순서(-P1D 먼저)가 아니다.
          expect(
            [for (final t in picked) t.format()],
            ['TRIGGER:PT0S', 'TRIGGER:-PT15M', 'TRIGGER:-P1D'],
          );
          final withPick = [
            for (final o in options)
              o.kind == ReminderOptionKind.preset &&
                      o.trigger!.format() == 'TRIGGER:-PT5M'
                  ? o.withChecked(true)
                  : o,
          ];
          expect(selectedReminders(withPick).length, 4);
        },
      );
    });
  });
}
