/// 편집·체크 가능 조건 — spec.md §5.1, §5.11.4 [확인].
///
/// 안내 문구는 화면 몫이라 여기서는 문구를 고르는 값(노트/할 일 구분)만 돌려준다 (문구 원본은 spec §5.1).
library;

enum EditBlock { none, trash, closedList }

/// 편집할 수 있는가: 아래에 하나라도 해당하면 편집할 수 없다. 검사 순서는 휴지통 → 닫힌 목록이다.
EditBlock editBlock({required bool inTrash, required bool listClosed}) {
  if (inTrash) {
    return EditBlock.trash;
  }
  if (listClosed) {
    return EditBlock.closedList;
  }
  return EditBlock.none;
}

enum CheckBlock { none, closedList, unsupportedStatusChange, trashScreen }

/// 체크할 수 있는가: 아래를 차례로 검사하고 하나라도 걸리면 체크할 수 없다 (닫힌 목록 → 지원하지 않는 상태 바꾸기 → 휴지통 화면).
///
/// - 지원하지 않는 상태 바꾸기: 포기는 일반 할 일 행에서만 된다. 체크리스트 항목 행은 포기할 수 없다.
CheckBlock checkBlock({
  required bool listClosed,
  required bool isChecklistItemRow,
  required bool toAbandon,
  required bool onTrashScreen,
}) {
  if (listClosed) {
    return CheckBlock.closedList;
  }
  if (isChecklistItemRow && toAbandon) {
    return CheckBlock.unsupportedStatusChange;
  }
  if (onTrashScreen) {
    return CheckBlock.trashScreen;
  }
  return CheckBlock.none;
}

/// 안내 문구를 고르는 값: 휴지통·닫힌 목록(보관 목록) × 노트/할 일. 문구 자체는 화면이 spec §5.1 에서 가져온다.
enum BlockNotice { trashTask, trashNote, archivedTask, archivedNote }

BlockNotice? editNotice(EditBlock block, {required bool isNote}) =>
    switch (block) {
      EditBlock.none => null,
      EditBlock.trash => isNote ? BlockNotice.trashNote : BlockNotice.trashTask,
      EditBlock.closedList =>
        isNote ? BlockNotice.archivedNote : BlockNotice.archivedTask,
    };

BlockNotice? checkNotice(CheckBlock block, {required bool isNote}) =>
    switch (block) {
      CheckBlock.closedList =>
        isNote ? BlockNotice.archivedNote : BlockNotice.archivedTask,
      CheckBlock.trashScreen =>
        isNote ? BlockNotice.trashNote : BlockNotice.trashTask,
      _ => null,
    };
