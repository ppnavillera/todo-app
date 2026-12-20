/// 목록 규칙 — 편집·체크 가능 조건(§5.1, §5.11.4), 하위 깊이(§5.5), 한도 비교(§5.3·§5.4), 특수 목록 조건(§5.11.2),
/// 체크리스트 진행률(§4.5·§5.5), 메뉴(§5.11.12), 정렬·그룹(§5.11.9), 목록 판정(§5.11.1), 완료 항목 불러오기(§5.11.10).
/// B-flutter.md §2. 스프린트 1T 의 `isNotDeleted`·`withoutDeleted` 와 이 파일의 가져오기 경로는 그대로 유지한다.
library;

export 'attachment_lines.dart';
export 'attachment_mime.dart';
export 'attachment_rules.dart';
export 'checklist_order.dart';
export 'checklist_progress.dart';
export 'checklist_split.dart';
export 'checklist_uncheck.dart';
export 'complete_children.dart';
export 'complete_refresh.dart';
export 'completed_paging.dart';
export 'completed_section.dart';
export 'content_normalize.dart';
export 'custom_order.dart';
export 'depth.dart';
export 'detail_dirty.dart';
export 'editable.dart';
export 'empty_purge.dart';
export 'group_sections.dart';
export 'limits.dart';
export 'list_kind.dart';
export 'list_view.dart';
export 'markdown_markers.dart';
export 'menu.dart';
export 'menu_model.dart';
export 'move_target.dart';
export 'new_task_inherit.dart';
export 'order_after.dart';
export 'parent_candidates.dart';
export 'pin_targets.dart';
export 'smart_lists.dart';
export 'sort_choices.dart';
export 'sort_group.dart';
export 'subtask_rules.dart';
export 'tag_name.dart';
export 'task_date_label.dart';
export 'view_edit.dart';

/// spec §5.11.2 공통 조건 「삭제 표시가 없고」 — 삭제 표시(`deletedAt`, 00 §2.3 `deleted_at`)가 없으면 목록에 남는다.
bool isNotDeleted(DateTime? deletedAt) => deletedAt == null;

/// spec §5.11.2 공통 조건 「삭제 표시가 없고」 — 삭제 표시가 켜진 항목을 뺀 나머지를 **원래 순서대로** 돌려준다.
///
/// 00 §8.2-4: 휴지통 이동 같은 상태 변화는 삭제 표시가 바뀐 행으로 들어오므로, 화면은 이 판정으로 거른다.
List<T> withoutDeleted<T>(Iterable<T> items, DateTime? Function(T item) deletedAt) => [
      for (final item in items)
        if (isNotDeleted(deletedAt(item))) item,
    ];
