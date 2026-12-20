/// 첨부 규칙 — spec.md §5.8 첨부 수·하루 업로드, §7.7 업로드 한도, §4.7, 00 §5.3·§11.7, Q122 (3)·(5), 4B-3 승인 조건 V13. 순수 Dart(시계는 인자로 받는다).
///
/// 한도 값(할 일당 20·하루 1/199)은 `plan_limits` 에 해당하는 인자로 받고 규칙에 적지 않는다. 정책 갈래는 `policies.dart`,
/// 파일 크기 한도 10/20 MiB 는 [확인: 보조 도구(dexdump)] 라 이 모듈의 이름 있는 상수다 (CLAUDE.md §2).
library;

import '../policies/policies.dart';
import 'attachment_mime.dart';

/// 00 §11.7 `max_file_bytes` 무료 10 MiB — [확인: 보조 도구(dexdump)]. `plan_limits.max_attachment_bytes` 가 null 이 아니면 그 값이 이긴다 (지금 null, Q20).
const int attachmentMaxBytesFree = 10 * bytesPerKiB * bytesPerKiB;

/// 00 §11.7 `max_file_bytes` Pro 20 MiB — [확인: 보조 도구(dexdump)]. 같은 규칙.
const int attachmentMaxBytesPro = 20 * bytesPerKiB * bytesPerKiB;

/// 첨부를 올릴 수 없는 이유. 판정 순서는 할 일 한도 → 하루 한도다 (캡처 `27`·ITEM-155 ⑤).
enum AttachmentBlock {
  /// 올릴 수 있다.
  none,

  /// 그 할 일의 첨부가 이미 가득이다 (문구: 「해당 할 일의 첨부파일의 개수가 이미 초과되었습니다」).
  perTask,

  /// 지난 24시간 업로드가 하루 한도에 닿았다 (문구: 「오늘은 0개의 첨부 파일을 더 업로드할 수 있습니다…」).
  daily,
}

/// §5.8 이 할 일에 더 붙일 수 있는 수 = 할 일당 한도 − 유효 첨부 수(삭제 표시 아닌 것, 올리는 중 포함). 무료는 [freeRemainingCap] 으로 자른다.
int attachmentRemainingForTask({
  required bool isPro,
  required int validCount,
  required int perTaskLimit,
  int freeRemainingCap = attachmentFreeRemainingCap,
}) {
  final remaining = perTaskLimit - validCount;
  final capped = (!isPro && remaining > freeRemainingCap)
      ? freeRemainingCap
      : remaining;
  return capped < 0 ? 0 : capped;
}

/// §5.8 오늘 더 올릴 수 있는 수 = 하루 한도 − 지난 24시간 업로드 수(삭제 표시 행도 센다). 0 밑으로 내려가지 않는다.
int attachmentRemainingToday({
  required int dailyLimit,
  required int uploadsInWindow,
}) {
  final remaining = dailyLimit - uploadsInWindow;
  return remaining < 0 ? 0 : remaining;
}

/// 첨부를 올려도 되는가 (§5.8, 로컬 판정): 할 일 한도를 먼저 보고 하루 한도를 다음에 본다.
/// [validCount] 는 그 할 일의 유효 첨부 수 V, [uploadsInWindow] 는 지난 24시간에 만든 첨부 수 D(삭제 표시 행 포함).
AttachmentBlock checkAttachmentAllowed({
  required bool isPro,
  required int validCount,
  required int uploadsInWindow,
  required int perTaskLimit,
  required int dailyLimit,
  int freeRemainingCap = attachmentFreeRemainingCap,
}) {
  if (attachmentRemainingForTask(
        isPro: isPro,
        validCount: validCount,
        perTaskLimit: perTaskLimit,
        freeRemainingCap: freeRemainingCap,
      ) <=
      0) {
    return AttachmentBlock.perTask;
  }
  if (attachmentRemainingToday(
        dailyLimit: dailyLimit,
        uploadsInWindow: uploadsInWindow,
      ) <=
      0) {
    return AttachmentBlock.daily;
  }
  return AttachmentBlock.none;
}

/// 서버가 행 넣기를 `LIMIT_EXCEEDED` 로 거절했을 때 어느 문구인가 (4B-3 승인 조건 V13, 서버는 두 한도에 같은 코드를 쓴다):
/// ① 로컬 유효 수 V ≥ 할 일당 한도 → 할 일 문구 ② 아니면 `details.limit` 이 할 일당 한도와 같고 하루 한도와 다르면 → 할 일 문구
/// ③ 그 밖 → 하루 문구(앞의 「더 올릴 수 있는 수」는 0). `details` 는 갈래를 가르는 데만 쓰고 문구의 숫자는 로컬 한도 값에서 채운다 [추정].
AttachmentBlock attachmentBlockFromServerLimit({
  required int validCount,
  required int perTaskLimit,
  required int dailyLimit,
  int? detailsLimit,
}) {
  if (validCount >= perTaskLimit) {
    return AttachmentBlock.perTask;
  }
  if (detailsLimit != null &&
      detailsLimit == perTaskLimit &&
      detailsLimit != dailyLimit) {
    return AttachmentBlock.perTask;
  }
  return AttachmentBlock.daily;
}

/// §5.8 이 첨부가 「지난 24시간」 업로드로 세어지는가: `createdAt > now − 구간`. 정확히 구간만큼 지난 것은 세지 않는다.
bool attachmentCountsInWindow(
  DateTime createdAt,
  DateTime now, {
  int windowHours = attachmentDailyWindowHours,
}) => createdAt.isAfter(now.subtract(Duration(hours: windowHours)));

/// §5.8 지난 24시간 업로드 수 D. [createdAts] 에는 **삭제 표시 행의 시각도** 넣는다(서버 T6 가 센다).
int attachmentUploadsInWindow(
  Iterable<DateTime> createdAts,
  DateTime now, {
  int windowHours = attachmentDailyWindowHours,
}) => createdAts
    .where((at) => attachmentCountsInWindow(at, now, windowHours: windowHours))
    .length;

/// 00 §11.7 이 요금제의 파일 크기 한도(바이트). 서버 `plan_limits.max_attachment_bytes`([serverMaxBytes])가 null 이 아니면 그 값이 이긴다.
int attachmentMaxBytes({required bool isPro, int? serverMaxBytes}) =>
    serverMaxBytes ?? (isPro ? attachmentMaxBytesPro : attachmentMaxBytesFree);

/// 파일 크기가 한도 안인가(한도와 같으면 통과, 0 바이트도 통과 `[임시]`). [attachmentClientSizeCheck] 가 false 면 늘 true.
bool attachmentSizeAllowed({
  required int sizeBytes,
  required bool isPro,
  int? serverMaxBytes,
  bool check = attachmentClientSizeCheck,
}) =>
    !check ||
    sizeBytes <=
        attachmentMaxBytes(isPro: isPro, serverMaxBytes: serverMaxBytes);

/// 저장소 객체 경로: `{user_id}/{task_id}/{id}` (00 §2.2·§3: 첫 폴더가 내 ID). 파일 이름은 경로에 넣지 않는다(한글·공백이 키에 들어가지 않게).
/// E1(공유)에서 첫 폴더가 `{list_id}` 로 바뀐다(00 §11.3, ITEM-290) — 경로는 이 함수 한 곳에서만 만든다.
String attachmentStoragePath(String userId, String taskId, String id) =>
    '$userId/$taskId/$id';
