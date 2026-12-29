/// 빠른 지정 대화상자를 다시 열 때 — spec.md §5.6 (ITEM-167).
///
/// 대상(할 일, 체크리스트 항목, 대상 할 일 묶음, 일괄 작업 여부)은 되살린다 [확인]. 고른 날짜·기본/고급 모드 같은 선택 상태는
/// [미확인] 이라 [quickDateRestoreSelection] 이 정한다. 항목·묶음·일괄을 여는 화면은 아직 없어 자료형만 둔다.
library;

import '../policies/policies.dart';
import 'quick_date.dart';
import 'quick_date_popup.dart';

/// 대화상자의 대상.
final class QuickDateTarget {
  /// 할 일 하나.
  QuickDateTarget.task(String taskId) : this._([taskId], null, false);

  /// [taskId] 안의 체크리스트 항목 하나.
  QuickDateTarget.checklistItem({
    required String taskId,
    required String itemId,
  }) : this._([taskId], itemId, false);

  /// 할 일 묶음. [isBatch] 는 일괄 작업 여부다.
  QuickDateTarget.tasks(List<String> taskIds, {bool isBatch = false})
    : this._(List.unmodifiable(taskIds), null, isBatch);

  const QuickDateTarget._(this.taskIds, this.itemId, this.isBatch);

  /// 대상 할 일들. 항목이 대상이면 그 항목이 든 할 일 하나다.
  final List<String> taskIds;

  /// 대상이 체크리스트 항목이면 그 ID.
  final String? itemId;

  /// 일괄 작업 여부.
  final bool isBatch;
}

/// 대화상자에서 고르던 상태: 고른 날짜와 모드.
typedef QuickDateSelection = ({DateSpec date, QuickDateMode mode});

/// 열려 있는 대화상자의 상태.
final class QuickDateDialogState {
  const QuickDateDialogState({required this.target, this.selection});

  final QuickDateTarget target;

  /// null 이면 처음 상태로 연다(날짜는 저장된 값, 모드는 저장된 설정).
  final QuickDateSelection? selection;

  /// 다시 열 때의 상태. [restoreSelection] 은 시험이 두 갈래를 보려고 바꿔 끼우는 자리다.
  QuickDateDialogState reopened({
    bool restoreSelection = quickDateRestoreSelection,
  }) => QuickDateDialogState(
    target: target,
    selection: restoreSelection ? selection : null,
  );
}
