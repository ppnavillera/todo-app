/// 영구로 거절된 쓰기의 화면 문구 표 (spec §7.1 「화면 문구」, 4A-2 권장 수정 4, K6 (가)). 순수 Dart.
///
/// 화면은 서버 오류 코드(`LIMIT_EXCEEDED` 등)를 글자로 보이지 않고 이 표의 문구를 보인다. 결정된 문구(Q6·Q7)만 따로 있고
/// 나머지 모든 코드·모르는 코드는 「저장하지 못했습니다」 한 줄이다 (Q61 임시, 사람이 정하면 [genericRejectionText] 한 곳만 고친다).
/// 접근성 이름 「동기화 오류」·「동기화 안내」는 화면 쪽이 그대로 둔다.
library;

import 'error_codes.dart';

/// 거절된 쓰기가 무엇을 만들거나 바꾸려던 것인가. `LIMIT_EXCEEDED` 의 문구가 이것으로 갈린다.
enum RejectedTarget {
  /// 목록 넣기·보관 해제 (한도 = 무료 목록 개수, Q6).
  list,

  /// 할 일 넣기·되돌리기 (한도 = 목록당 미완료 할 일 개수, Q7).
  task,

  /// 체크리스트 항목 넣기·모드 변경 (한도 = 할 일당 항목 수, Q7).
  checklistItem,

  /// 그 밖(태그 등)이거나 모름.
  other,
}

/// 대상 테이블 이름 → [RejectedTarget]. `lists` 는 목록, `tasks` 는 할 일, 나머지·모름은 그 밖.
RejectedTarget rejectedTargetOfTable(String? table) => switch (table) {
  'lists' => RejectedTarget.list,
  'tasks' => RejectedTarget.task,
  'checklist_items' => RejectedTarget.checklistItem,
  _ => RejectedTarget.other,
};

/// [Q61 임시] 결정된 문구가 없는 모든 코드·모르는 코드.
const String genericRejectionText = '저장하지 못했습니다';

/// [Q6 결정 2026-11-08] 목록 수 한도(`LIMIT_EXCEEDED`, 대상 목록). 원본의 뒷문장은 이 앱에 없다.
const String listLimitRejectionText = '무료 목록의 개수 제한에 도달했습니다.';

/// [Q7 결정 2026-11-08] 할 일 수 한도(`LIMIT_EXCEEDED`, 대상 할 일). `{Pro 한도}` 자리는 읽은 `plan_limits` 값이다.
String taskLimitRejectionText(int proLimit) =>
    '죄송합니다. 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 최대 $proLimit개의 할 일을 추가하세요.';

/// [Q7 결정 2026-11-08] 체크리스트 항목 수 한도(`LIMIT_EXCEEDED`, 대상 체크리스트 항목). `{Pro 한도}` 자리는 읽은 `plan_limits` 값이다.
String checklistLimitRejectionText(int proLimit) =>
    '죄송합니다. 하위 할일의 개수 제한에 도달했습니다. 지금 업그레이드하여 할일마다 최대 $proLimit개의 하위 할일을 추가하세요.';

/// [임시, Q84·Q120 (1)] 하위 할 일의 깊이 한도(`DEPTH_EXCEEDED`, 서버 T4): 조상이 이미 4개라 하위 할 일을 더할 수 없다.
/// 상세에서 「하위 할일 추가」를 누를 때의 안내와 오프라인으로 만든 하위가 복구 때 거절될 때의 안내가 같은 글이다 (4B-2 A26·R16).
const String depthRejectionText = '하위 할일은 더 이상 추가할 수 없습니다.';

/// [Q7 결정 ② 2026-11-08] 할 일당 첨부 수 한도(ITEM-155). 문구는 원본 그대로다.
const String attachmentPerTaskLimitText =
    '죄송합니다. 해당 할 일의 첨부파일의 개수가 이미 초과되었습니다.';

/// [Q7 결정 ② 2026-11-08] 하루 첨부 업로드 한도(ITEM-155): [remaining] 은 오늘 더 올릴 수 있는 수, [limit] 은 하루 한도. 값은 한도에서 받는다(코드에 적지 않는다).
String attachmentDailyLimitText({required int remaining, required int limit}) =>
    '죄송합니다, 오늘은 $remaining개의 첨부 파일을 더 업로드할 수 있습니다 (일일 첨부 파일 제한: $limit개)';

/// 코드 → 화면 문구. [code] 앞뒤 공백은 무시한다.
///
/// - [target]: `LIMIT_EXCEEDED` 가 목록인지 할 일인지.
/// - [isNote]: `LIST_CLOSED`·`IN_TRASH` 가 노트에 대한 것인지 (문구가 「메모」·「노트」로 갈린다).
/// - [proTaskLimit]: 읽은 `plan_limits` Pro 의 목록당 할 일 한도. 모르면(null) 숫자를 지어내지 않고 일반 문구를 보인다.
/// - [proChecklistLimit]: 읽은 `plan_limits` Pro 의 할 일당 체크리스트 항목 한도 (같은 규칙).
String serverRejectionText(
  String? code, {
  RejectedTarget target = RejectedTarget.other,
  bool isNote = false,
  int? proTaskLimit,
  int? proChecklistLimit,
}) {
  switch (ErrorCode.fromCode(code?.trim())) {
    case ErrorCode.limitExceeded:
      return switch (target) {
        RejectedTarget.list => listLimitRejectionText,
        RejectedTarget.task =>
          proTaskLimit == null
              ? genericRejectionText
              : taskLimitRejectionText(proTaskLimit),
        RejectedTarget.checklistItem =>
          proChecklistLimit == null
              ? genericRejectionText
              : checklistLimitRejectionText(proChecklistLimit),
        RejectedTarget.other => genericRejectionText,
      };
    case ErrorCode.depthExceeded:
      return depthRejectionText;
    case ErrorCode.listClosed:
      return isNote ? '보관된 목록의 메모는 편집할 수 없습니다.' : '보관된 목록의 작업은 편집할 수 없습니다.';
    case ErrorCode.inTrash:
      return isNote ? '휴지통의 노트는 편집할 수 없습니다.' : '휴지통의 작업은 편집할 수 없습니다.';
    default:
      return genericRejectionText;
  }
}
