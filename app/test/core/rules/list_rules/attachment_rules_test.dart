import 'package:flutter_test/flutter_test.dart';
import 'package:todo_app/core/errors/error_messages.dart';
import 'package:todo_app/core/rules/list_rules/list_rules.dart';

// 한도 값은 spec §4.1 에서 가져온다: 할 일당 첨부 20(무료·Pro 같음), 하루 업로드 무료 1 / Pro 199 (spec.md L205, [확인]).
const _perTask = 20;
const _freeDaily = 1;
const _proDaily = 199;

AttachmentBlock _check({required bool isPro, required int v, required int d}) =>
    checkAttachmentAllowed(
      isPro: isPro,
      validCount: v,
      uploadsInWindow: d,
      perTaskLimit: _perTask,
      dailyLimit: isPro ? _proDaily : _freeDaily,
    );

void main() {
  group('§5.8 A19 첨부 규칙 표: (요금제, 유효 수 V, 지난 24시간 수 D) → 판정', () {
    test('§5.8 ① 무료 V0 D0 → 가능', () {
      expect(_check(isPro: false, v: 0, d: 0), AttachmentBlock.none);
    });
    test('§5.8 ② 무료 V0 D1 → 하루 한도(하루 문구 「0개 … 제한: 1개」)', () {
      expect(_check(isPro: false, v: 0, d: 1), AttachmentBlock.daily);
      expect(
        attachmentDailyLimitText(
          remaining: attachmentRemainingToday(
            dailyLimit: _freeDaily,
            uploadsInWindow: 1,
          ),
          limit: _freeDaily,
        ),
        '죄송합니다, 오늘은 0개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: 1개)',
      );
    });
    test('§5.8 ③ 무료 V1 D0 → 가능 (무료 「한 번에 1개」: min(20−1, 1) = 1, H-t (나))', () {
      expect(_check(isPro: false, v: 1, d: 0), AttachmentBlock.none);
      expect(
        attachmentRemainingForTask(
          isPro: false,
          validCount: 1,
          perTaskLimit: _perTask,
        ),
        1,
      );
    });
    test('§5.8 ④ 무료 V19 D0 → 가능', () {
      expect(_check(isPro: false, v: 19, d: 0), AttachmentBlock.none);
    });
    test('§5.8 ⑤ 무료 V20 D1 → 할 일 문구가 먼저', () {
      expect(_check(isPro: false, v: 20, d: 1), AttachmentBlock.perTask);
    });
    test('§5.8 ⑥ Pro V20 D0 → 할 일 문구', () {
      expect(_check(isPro: true, v: 20, d: 0), AttachmentBlock.perTask);
    });
    test('§5.8 ⑦ Pro V19 D198 → 가능', () {
      expect(_check(isPro: true, v: 19, d: 198), AttachmentBlock.none);
    });
    test('§5.8 ⑧ Pro V19 D199 → 하루 문구 「0개 … 제한: 199개」', () {
      expect(_check(isPro: true, v: 19, d: 199), AttachmentBlock.daily);
      expect(
        attachmentDailyLimitText(
          remaining: attachmentRemainingToday(
            dailyLimit: _proDaily,
            uploadsInWindow: 199,
          ),
          limit: _proDaily,
        ),
        '죄송합니다, 오늘은 0개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: 199개)',
      );
    });
    test('§5.8 남은 수: 무료는 1 로 자르고 Pro 는 20 − V, 가득이면 0 (음수 없음)', () {
      int remain(bool pro, int v) => attachmentRemainingForTask(
        isPro: pro,
        validCount: v,
        perTaskLimit: _perTask,
      );
      expect(remain(false, 0), 1);
      expect(remain(true, 0), 20);
      expect(remain(true, 19), 1);
      expect(remain(true, 20), 0);
      expect(remain(true, 25), 0);
    });
    test('§5.8 오늘 남은 수는 0 밑으로 내려가지 않는다', () {
      expect(attachmentRemainingToday(dailyLimit: 1, uploadsInWindow: 5), 0);
      expect(
        attachmentRemainingToday(dailyLimit: 199, uploadsInWindow: 3),
        196,
      );
    });
    test('§5.8 무료 자르기 값을 주입하면(할 일당 1개로 읽으면) ③ 이 반대가 된다 — 규칙이 정책을 따른다', () {
      expect(
        checkAttachmentAllowed(
          isPro: false,
          validCount: 1,
          uploadsInWindow: 0,
          perTaskLimit: _perTask,
          dailyLimit: _freeDaily,
          freeRemainingCap: 0,
        ),
        AttachmentBlock.perTask,
      );
    });
  });

  group(
    '§5.8 A19 ⑨⑩ 지난 24시간 업로드 수: 삭제 표시 행도 센다, 경계는 서버 created_at > now − 24h',
    () {
      final now = DateTime.utc(2026, 12, 20, 12);
      test('§5.8 ⑨ 삭제 표시 행 1개(1시간 전)가 있으면 유효 0 이어도 D = 1 → 무료는 하루 한도', () {
        final d = attachmentUploadsInWindow([
          now.subtract(const Duration(hours: 1)),
        ], now);
        expect(d, 1);
        expect(_check(isPro: false, v: 0, d: d), AttachmentBlock.daily);
      });
      test('§5.8 ⑩ 만든 지 정확히 24시간 → 세지 않는다', () {
        expect(
          attachmentCountsInWindow(
            now.subtract(const Duration(hours: 24)),
            now,
          ),
          isFalse,
        );
      });
      test('§5.8 ⑩ 23시간 59분 59초 → 센다', () {
        expect(
          attachmentCountsInWindow(
            now.subtract(const Duration(hours: 23, minutes: 59, seconds: 59)),
            now,
          ),
          isTrue,
        );
      });
      test('§5.8 ⑩ 24시간 + 1초 → 세지 않는다', () {
        expect(
          attachmentCountsInWindow(
            now.subtract(const Duration(hours: 24, seconds: 1)),
            now,
          ),
          isFalse,
        );
      });
      test('§5.8 여러 행 중 구간 안의 것만 센다 (시계는 인자 — DateTime.now 안 씀)', () {
        final d = attachmentUploadsInWindow([
          now.subtract(const Duration(hours: 25)),
          now.subtract(const Duration(hours: 24)),
          now.subtract(const Duration(hours: 23)),
          now,
        ], now);
        expect(d, 2);
      });
    },
  );

  group('§7.7 A19 ⑪⑰ 서버가 LIMIT_EXCEEDED 만 돌려줄 때 (승인 조건 V13)', () {
    AttachmentBlock fromServer({
      required int v,
      required int daily,
      int? limit,
    }) => attachmentBlockFromServerLimit(
      validCount: v,
      perTaskLimit: _perTask,
      dailyLimit: daily,
      detailsLimit: limit,
    );

    test('§7.7 ⑪ ⓐ 로컬 V ≥ 20 → 할 일 문구 (details 와 무관)', () {
      expect(
        fromServer(v: 20, daily: _freeDaily, limit: 1),
        AttachmentBlock.perTask,
      );
      expect(fromServer(v: 20, daily: _freeDaily), AttachmentBlock.perTask);
    });
    test(
      '§7.7 ⑪ ⓑ 로컬 19 · details.limit = 20 → 할 일 문구 (로컬이 모르는 한도, A20 ⑭·A30)',
      () {
        expect(
          fromServer(v: 19, daily: _freeDaily, limit: 20),
          AttachmentBlock.perTask,
        );
        expect(
          fromServer(v: 19, daily: _proDaily, limit: 20),
          AttachmentBlock.perTask,
        );
      },
    );
    test('§7.7 ⑪ ⓒ 로컬 D0 · details.limit = 1(하루 한도) → 하루 문구, 앞 %d = 0', () {
      final block = fromServer(v: 0, daily: _freeDaily, limit: 1);
      expect(block, AttachmentBlock.daily);
      expect(
        attachmentDailyLimitText(remaining: 0, limit: _freeDaily),
        '죄송합니다, 오늘은 0개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: 1개)',
      );
    });
    test('§7.7 ⑪ ⓒ Pro: details.limit = 199 → 하루 문구, details 가 없어도 하루 문구', () {
      expect(
        fromServer(v: 3, daily: _proDaily, limit: 199),
        AttachmentBlock.daily,
      );
      expect(fromServer(v: 3, daily: _proDaily), AttachmentBlock.daily);
    });
    test('§7.7 ⑪ details.limit 이 할 일당 한도와 하루 한도 둘 다와 다르면 → 하루 문구', () {
      expect(
        fromServer(v: 3, daily: _freeDaily, limit: 7),
        AttachmentBlock.daily,
      );
    });
    test('§7.7 ⑪ 할 일당 한도와 하루 한도가 같은 값이면 details.limit 으로 가를 수 없어 하루 문구', () {
      expect(
        attachmentBlockFromServerLimit(
          validCount: 3,
          perTaskLimit: 20,
          dailyLimit: 20,
          detailsLimit: 20,
        ),
        AttachmentBlock.daily,
      );
    });

    // spec §7.7 예(2140~2145행, 무료 사용자가 하루 업로드 1개를 넘김) — 본문 그대로.
    const body = {
      'error': {
        'code': 'LIMIT_EXCEEDED',
        'message': '업로드 한도를 넘었습니다.',
        'details': {'limit': 1, 'attempted': 2},
      },
    };

    test(
      '§7.7 예 ⑰ 422 LIMIT_EXCEEDED(limit 1·attempted 2) + 로컬 (무료, V0, D0) → 하루 문구 「0개 … 제한: 1개」',
      () {
        final error = body['error']!;
        final details = error['details']! as Map<String, Object>;
        expect(error['code'], 'LIMIT_EXCEEDED');
        final block = fromServer(
          v: 0,
          daily: _freeDaily,
          limit: details['limit']! as int,
        );
        expect(block, AttachmentBlock.daily);
        expect(
          attachmentDailyLimitText(remaining: 0, limit: _freeDaily),
          '죄송합니다, 오늘은 0개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: 1개)',
          reason: 'details 는 갈래만 가르고 숫자는 로컬 한도 값에서 온다',
        );
      },
    );
    test('§7.7 예 ⑰ 같은 응답에 로컬 V ≥ 20 이면 할 일 문구', () {
      final details = body['error']!['details']! as Map<String, Object>;
      expect(
        fromServer(v: 20, daily: _freeDaily, limit: details['limit']! as int),
        AttachmentBlock.perTask,
      );
    });
  });

  group(
    '00 §11.7 A19 ⑫ 파일 크기 한도 (H-c (가), [확인: 보조 도구(dexdump)] 10/20 MiB)',
    () {
      const mib = 1024 * 1024;
      test('00 §11.7 한도 상수는 이 모듈의 이름 있는 상수: 무료 10 MiB · Pro 20 MiB', () {
        expect(attachmentMaxBytesFree, 10 * mib);
        expect(attachmentMaxBytesPro, 20 * mib);
      });
      test('00 §11.7 무료 10 MiB 가능 · 10 MiB + 1 B 초과', () {
        expect(
          attachmentSizeAllowed(sizeBytes: 10 * mib, isPro: false),
          isTrue,
        );
        expect(
          attachmentSizeAllowed(sizeBytes: 10 * mib + 1, isPro: false),
          isFalse,
        );
      });
      test(
        '00 §11.7 Pro 20 MiB 가능 · 20 MiB + 1 B 초과 · 무료 한도 초과분은 Pro 에서 가능',
        () {
          expect(
            attachmentSizeAllowed(sizeBytes: 20 * mib, isPro: true),
            isTrue,
          );
          expect(
            attachmentSizeAllowed(sizeBytes: 20 * mib + 1, isPro: true),
            isFalse,
          );
          expect(
            attachmentSizeAllowed(sizeBytes: 15 * mib, isPro: true),
            isTrue,
          );
          expect(
            attachmentSizeAllowed(sizeBytes: 15 * mib, isPro: false),
            isFalse,
          );
        },
      );
      test('00 §11.7 0 바이트 파일은 가능 [임시]', () {
        expect(attachmentSizeAllowed(sizeBytes: 0, isPro: false), isTrue);
      });
      test(
        '00 §11.7 서버 plan_limits.max_attachment_bytes 가 null 이 아니면 그 값이 이긴다',
        () {
          expect(
            attachmentSizeAllowed(
              sizeBytes: 5 * mib,
              isPro: true,
              serverMaxBytes: mib,
            ),
            isFalse,
          );
          expect(
            attachmentSizeAllowed(
              sizeBytes: 30 * mib,
              isPro: false,
              serverMaxBytes: 50 * mib,
            ),
            isTrue,
          );
          expect(attachmentMaxBytes(isPro: false, serverMaxBytes: 123), 123);
          expect(attachmentMaxBytes(isPro: false), attachmentMaxBytesFree);
          expect(attachmentMaxBytes(isPro: true), attachmentMaxBytesPro);
        },
      );
      test(
        '00 §11.7 클라이언트 검사를 끄면(attachmentClientSizeCheck 정책) 크기와 무관하게 통과한다',
        () {
          expect(
            attachmentSizeAllowed(
              sizeBytes: 100 * mib,
              isPro: false,
              check: false,
            ),
            isTrue,
          );
        },
      );
    },
  );

  group('00 §2.2 A19 ⑯ 저장소 경로', () {
    test(
      '00 §2.2 attachmentStoragePath(uid, task, id) = {uid}/{task}/{id} (파일 이름은 경로에 없다)',
      () {
        expect(attachmentStoragePath('u1', 't2', 'a3'), 'u1/t2/a3');
      },
    );
  });
}
