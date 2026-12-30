import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../app/sync_session.dart';
import '../../core/errors/error_messages.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/quick_add/initial_values.dart';
import '../../core/rules/schedule/schedule_draft.dart';
import '../../core/rules/swipe/swipe_judge.dart';
import '../../data/local/local_store.dart';
import '../../data/sync/sync_engine.dart';
import '../../data/sync/sync_notice.dart';
import '../common/overflow_menu.dart';
import '../common/permanent_delete_dialog.dart';
import '../common/screen_notices.dart';
import '../common/selection_widgets.dart';
import '../common/undo_button.dart';
import '../menu/menu_data.dart';
import '../quick_add/quick_add.dart';
import '../quick_add/quick_add_create.dart';
import '../quick_date/schedule_actions.dart';
import '../task_detail/move_dialog.dart';
import 'completed_card.dart';
import 'list_body.dart';
import 'list_option_entries.dart';
import 'rejection_text.dart';
import 'sort_sheet.dart';
import 'sync_notice_line.dart';
import 'task_selection_screen.dart';

/// 목록 화면 (1T 받은편지함 최소 화면에서 일반화, 문구는 Q30·Q84 임시). 메뉴에서 고른 줄의 제목과 그 줄의 미완료 할 일을
/// **평평하게** 보여 주는 바탕이다 (4A-1 계약 Q-b (가): 체크 상자·우선순위 색·정렬·묶음·접기·완료 칸은 4A-2). 파일 이름은 1T 때 그대로 둔다.
///
/// 화면 데이터 = 로컬 DB (B-flutter §4.3). 제목 입력은 빠른 추가(아래 시트·가운데 대화상자)에서 받고 서버 응답을 기다리지 않고 바로 목록에 보인다.
/// 줄을 밀거나 마우스를 올리면 「완료」·「상단 고정」·「이동」·「삭제」·「날짜」 단추가 나온다 (spec F8 2·§5.11.6·§5.11.7, 6A A1~A5).
/// 삭제는 삭제 대기에 넣고 ↶ 를 띄운다 (§5.11.7, 00 §8.5).
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({
    super.key,
    required this.model,
    required this.wide,
    this.onOpenMenu,
    this.undoOutside = false,
    this.onOpenTask,
    this.onSelectingChanged,
  });

  /// 선택 모드에 들어가거나 나왔다 (위쪽 틀이 서랍 끌기를 끈다).
  final void Function(bool selecting)? onSelectingChanged;

  /// 행의 제목 영역(`{제목} 열기`)을 눌렀다 (할 일 ID). 상세를 어떻게 보일지(시트·팝업·패널)는 위쪽 반응형 틀이 정한다.
  final void Function(String taskId)? onOpenTask;

  /// 메뉴와 같이 쓰는 데이터와 고른 줄.
  final MenuModel model;

  /// 폭 600 이상(2단)인가. 좁으면 ☰ 로 서랍 메뉴를 열고, 빠른 추가는 아래 시트로 뜬다.
  final bool wide;

  /// ☰(메뉴 열기)를 눌렀다. 넓은 화면은 메뉴가 고정이라 단추가 없다.
  final VoidCallback? onOpenMenu;

  /// ↶ 단추를 위쪽 틀이 서랍 위에 그린다 (좁은 화면). 아니면 이 화면 안에서 그린다 (넓은 화면).
  final bool undoOutside;

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

/// 「+」(빠른 추가)가 있는 화면인가: 기본함·일반 목록에 더해 오늘·내일·다음 7일·전체·태그·폴더 보기 (4B-2 ITEM-160). 숨김 설정이라 기본함 내용을 보이는 특수 목록은 기본함으로 본다.
bool inboxCanQuickAdd(MenuModel model) =>
    quickAddViewFor(effectiveTarget(model.selected, model.inputs)) != null;

/// 제목 줄 오른쪽 여백 (⋮ 가운데가 오른쪽 가장자리에서 약 25dp, 원본 `03-inbox` 캡처 ≈385dp @411).
const double listOptionsRightInset = 2;

class _InboxScreenState extends ConsumerState<InboxScreen> {
  /// 만들기·삭제 호출이 던진 오류가 있는지 (Q61 임시 오류 줄). 다음 호출이 성공하면 지운다.
  final _actionFailed = ValueNotifier<bool>(false);

  /// 반복 할 일의 체크 상자를 눌렀다는 안내 줄 (5A 계약 3장). [noticeToastDuration] 뒤에 닫는다.
  final _repeatBlocked = ValueNotifier<bool>(false);
  Timer? _repeatBlockedTimer;

  void _showRepeatBlocked() {
    _repeatBlocked.value = true;
    _repeatBlockedTimer?.cancel();
    _repeatBlockedTimer = Timer(noticeToastDuration, () {
      _repeatBlocked.value = false;
    });
  }

  /// 엔진이 알린 가장 최근 안내 (「다른 기기에서 바뀜」·「저장 못 함」, Q61 임시 줄). 다음 안내가 오면 바뀐다.
  final _notice = ValueNotifier<SyncNotice?>(null);
  StreamSubscription<SyncNotice>? _noticeSubscription;

  late final SyncSession _session = ref.read(syncSessionProvider);

  void _onDeleteFailed() => _actionFailed.value = true;

  @override
  void initState() {
    super.initState();
    _session.actions.failures.addListener(_onDeleteFailed);
    // 화면 진입 (00 §8.1 당겨오는 때).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final engine = ref.read(syncSessionProvider).engine;
        _noticeSubscription = engine.notices.listen(
          (notice) => _notice.value = notice,
        );
        engine.screenEntered();
      }
    });
  }

  /// 밀기의 「상단 고정」·이동 한도 안내.
  final _toasts = ScreenNotices();

  /// 체크 상자·밀기: 행을 바로 완료 모양으로 붙잡고([hold], 없으면 150ms) R1 을 로컬 먼저 보낸다. 같이 닫히는 하위 할 일도 같이 붙잡는다.
  Future<void> _complete(String id, {Duration? hold}) async {
    final model = widget.model;
    final actions = _session.actions;
    final ids = [
      id,
      ...descendantsToClose(id, [
        for (final t in model.inputs.tasks)
          ChildNode(
            id: t.id,
            parentId: t.parentId,
            status: t.status,
            isDeleted: t.deletedAt != null,
            hasRepeat: t.hasRepeat,
          ),
      ]),
    ];
    model.holdCompleting(ids, hold);
    try {
      final closed = await actions.complete(id);
      if (closed.isEmpty) {
        model.releaseHeld(ids);
        return;
      }
    } on Object {
      model.releaseHeld(ids);
      _actionFailed.value = true;
    }
  }

  /// 완료 칸의 체크 해제: 그 할 일만 미완료로 (Q85). 한도에 닿으면 아무것도 바뀌지 않는다 (안내 문구 없음, §5.11.5).
  Future<void> _reopen(String id) async {
    widget.model.releaseHeld([id]);
    try {
      await ref.read(syncSessionProvider).engine.reopenTask(id);
    } on Object {
      _actionFailed.value = true;
    }
  }

  /// 대기 중이거나 대기에 들려는 삭제의 할 일에는 밀기 동작을 하지 않는다.
  bool _deleting(String id) {
    final parents = widget.model.parentIds;
    return _session.actions.isPendingDelete(id, (at) => parents[at]);
  }

  FutureOr<void> _onSwipe(ViewRow row, SwipeButton button) {
    final task = row.task!;
    if (_deleting(task.id)) {
      return null;
    }
    switch (button) {
      case SwipeButton.complete:
        if (task.hasRepeat) {
          _showRepeatBlocked(); // 반복 할 일의 완료는 밀기로도 하지 않는다 (6A V5)
          return null;
        }
        return _complete(task.id, hold: swipeRedrawDelay);
      case SwipeButton.pin:
        return _guarded(() => _togglePin(task.id));
      case SwipeButton.move:
        return _guarded(() => _move(task.id));
      case SwipeButton.delete:
        return _guarded(() => _delete(task.id));
      case SwipeButton.date:
        return _guarded(() => _openRowDate(task.id));
    }
  }

  /// 호출이 던진 오류는 오류 줄로 보인다 (Q61).
  Future<void> _guarded(Future<void> Function() work) async {
    try {
      await work();
    } on Object {
      if (mounted) {
        _actionFailed.value = true;
      }
    }
  }

  /// 누른 때의 저장된 값으로 고정·해제를 정한다 (ITEM-153).
  Future<void> _togglePin(String id) async {
    final engine = _session.engine;
    final task = await _session.store.getRow('tasks', id);
    if (task == null) {
      return;
    }
    final pin = task['pinned_at'] == null;
    final done = pin ? await engine.pinTask(id) : await engine.unpinTask(id);
    if (mounted && done.isNotEmpty) {
      _toasts.showToast(pin ? str.pinnedToast : str.unpinnedToast);
    }
  }

  /// 상세의 이동 창과 같은 창. 창을 연 채 폭이 바뀌어도 고른 값이 저장되게 Navigator 의 context 로 연다.
  Future<void> _move(String id) async {
    final session = _session;
    final navigator = Navigator.of(context);
    final task = await session.store.getRow('tasks', id);
    if (task == null || !navigator.mounted) {
      return;
    }
    final picked = await showMoveDialog(
      navigator.context,
      engine: session.engine,
      store: session.store,
      currentListId: task['list_id'] as String?,
      draftOf: session.draft,
    );
    if (picked == null) {
      return;
    }
    final result = await session.engine.moveTaskToList(id, picked);
    if (result == MoveResult.targetGone && mounted) {
      _toasts.showToast(str.saveFailedNotice);
    }
    if (result != MoveResult.limitReached) {
      return;
    }
    final limit = await proTaskLimitOf(session.store);
    if (mounted) {
      _toasts.showToast(
        limit == null ? str.saveFailedNotice : taskLimitRejectionText(limit),
      );
    }
  }

  Future<void> _delete(String id) => _deleteTasks([id]);

  Future<void> _deleteTasks(List<String> ids) async {
    // 상세를 저장하고 닫는 사이 화면이 다시 만들어질 수 있어 창은 Navigator 의 context 로 연다.
    final navigator = Navigator.of(context);
    await _session.actions.delete(
      ids,
      // 서버에 저장된 적 없는 할 일은 휴지통이 없어 먼저 묻는다 (00 §8.3). 확정할 때 저장돼 있으면 휴지통으로 간다 (6A D7).
      confirmPermanent: (target) async =>
          navigator.mounted &&
          await confirmPermanentDelete(navigator.context, target),
    );
  }

  /// 행의 「날짜」 (5A 계약 A3~A9). 창을 연 채 폭이 바뀌면 이 화면은 사라지므로 Navigator 의 context 로 연다 (A11).
  Future<void> _openRowDate(String id) => openQuickDate(
    Navigator.of(context).context,
    ref.read(syncSessionProvider),
    id,
    onRejected: (notice) {
      if (mounted) {
        _notice.value = notice;
      }
    },
    onFailed: () {
      if (mounted) {
        _actionFailed.value = true;
      }
    },
  );

  // ── 선택 모드 (§5.11.6·§5.11.7, ITEM-193·194) ─────────────────────

  /// 선택 모드면 들어올 때의 보기와 첫 줄. ⋮ 「선택」으로 들어오면 첫 줄이 없다.
  ({String target, String? first})? _selecting;

  /// 선택 화면의 「완료」 칸에 보이는 줄 수.
  int _selectLimit = completedLoadMoreCount;

  MenuTarget get _shownTarget =>
      effectiveTarget(widget.model.selected, widget.model.inputs);

  void _enterSelection(String? id) {
    final target = _shownTarget;
    final completed = _completedOf(target);
    final at = completed.indexWhere((t) => t.id == id);
    setState(() {
      _selecting = (target: target.key, first: id);
      _selectLimit = at < completedLoadMoreCount
          ? completedLoadMoreCount
          : (at ~/ completedLoadMoreCount + 1) * completedLoadMoreCount;
    });
    widget.onSelectingChanged?.call(true);
  }

  void _exitSelection() {
    if (mounted && _selecting != null) {
      setState(() => _selecting = null);
      widget.onSelectingChanged?.call(false);
    }
  }

  List<MenuTaskRow> _completedOf(MenuTarget target) {
    final input = widget.model.inputs;
    return input.showCompleted && hasCompletedSection(target)
        ? completedTasksOf(target, input)
        : const [];
  }

  ListViewModel _viewOf(MenuTarget target) => buildListView(
    input: widget.model.inputs,
    target: target,
    dateTexts: rowDateTexts,
    inboxName: str.inboxTitle,
  );

  /// [ids] 가운데 지금 보기에 아직 있는 것. 창을 여는 사이 지워지거나 옮겨진 것은 동작에서 뺀다.
  List<String> _stillShown(List<String> ids) {
    final target = _shownTarget;
    final shown = {
      for (final section in _viewOf(target).sections)
        for (final row in section.rows)
          if (row.task != null) row.task!.id,
      for (final task in _completedOf(target)) task.id,
    };
    return [
      for (final id in ids)
        if (shown.contains(id)) id,
    ];
  }

  Future<bool> _dateSelected(List<MenuTaskRow> selected) async {
    try {
      return await openBulkQuickDate(
        Navigator.of(context).context,
        _session,
        [for (final t in selected) t.id],
        stillShown: _stillShown,
        onFailed: () {
          if (mounted) {
            _actionFailed.value = true;
          }
        },
      );
    } on Object {
      if (mounted) {
        _actionFailed.value = true;
      }
      return false;
    }
  }

  Future<bool> _moveSelected(List<MenuTaskRow> selected) async {
    final session = _session;
    final navigator = Navigator.of(context);
    final lists = {for (final t in selected) t.listId};
    final picked = await showMoveDialog(
      navigator.context,
      engine: session.engine,
      store: session.store,
      currentListId: lists.length == 1 ? lists.single : null,
      draftOf: session.draft,
    );
    if (picked == null) {
      return false;
    }
    await _guarded(() async {
      final ids = [for (final t in selected) t.id];
      final shown = _stillShown(ids);
      final result = await session.actions.move(
        shown,
        picked,
        gone: ids.length - shown.length,
      );
      if (result == MoveResult.targetGone && mounted) {
        // 말없이 끝내지 않는다.
        _toasts.showToast(str.saveFailedNotice);
      }
      if (result != MoveResult.limitReached) {
        return;
      }
      final limit = await proTaskLimitOf(session.store);
      if (mounted) {
        _toasts.showToast(
          limit == null ? str.saveFailedNotice : taskLimitRejectionText(limit),
        );
      }
    });
    return true;
  }

  Future<void> _toggleSelected(List<String> ids) async {
    widget.model.releaseHeld(ids);
    await _guarded(() async {
      final repeating = await _session.actions.toggleStatus(ids);
      if (repeating > 0 && mounted) {
        _showRepeatBlocked();
      }
    });
  }

  Widget _selectionView(MenuTarget target) {
    final input = widget.model.inputs;
    final completed = _completedOf(target);
    return Stack(
      children: [
        TaskSelectionScreen(
          // 보기가 바뀌면 고른 것을 버린다.
          key: ValueKey('selection:${target.key}'),
          sections: _viewOf(target).sections,
          completed: [
            for (final task in completed.take(_selectLimit))
              ViewRow(
                key: 'done:${task.id}',
                task: task,
                dateLabel: _doneDateLabel(task, widget.model.inputs.today),
              ),
          ],
          completedCount: completed.length,
          onLoadMore: completed.length > _selectLimit
              ? () => setState(() => _selectLimit += completedLoadMoreCount)
              : null,
          today: input.today,
          hiddenIds: _session.actions.hiddenIds,
          initialId: _selecting!.first,
          onExit: _exitSelection,
          onDate: _dateSelected,
          onMove: _moveSelected,
          onDelete: (rows) => unawaited(
            _guarded(() => _deleteTasks([for (final t in rows) t.id])),
          ),
          onToggleStatus: (rows) =>
              unawaited(_toggleSelected([for (final t in rows) t.id])),
        ),
        // 아래 줄의 「모두 선택」을 가리지 않게 그 높이만큼 올린다.
        if (!widget.undoOutside)
          SessionUndoLayer(
            session: _session,
            model: widget.model,
            bottomLift: selectionBarHeight,
          ),
      ],
    );
  }

  @override
  void dispose() {
    _session.actions.failures.removeListener(_onDeleteFailed);
    _actionFailed.dispose();
    _repeatBlockedTimer?.cancel();
    _repeatBlocked.dispose();
    unawaited(_noticeSubscription?.cancel());
    _notice.dispose();
    _toasts.dispose();
    super.dispose();
  }

  /// 「+」가 있는 화면 (`inboxCanQuickAdd`).
  bool get _canQuickAdd => inboxCanQuickAdd(widget.model);

  /// 호출한 보기의 초기값 (호출한 목록·날짜·태그, §5.7 [추정], A17). 지금 보여 주는 대상(숨김 설정이면 기본함) 기준이다.
  QuickAddInitial _initialFor(LocalList inbox) {
    final model = widget.model;
    final target = effectiveTarget(model.selected, model.inputs);
    return quickAddInitialFor(
      view: quickAddViewFor(target) ?? QuickAddView.list,
      inboxListId: inbox.id,
      today: ref.read(syncSessionProvider).timeZones.today,
      currentListId: target.isList ? target.id : null,
      tagName: target.isTag ? target.id : null,
    );
  }

  /// 빠른 추가에서 한 건 저장한다. 만든 ID, 빈 입력·공백만이면 만들지 않고 null (Q34), 기본함 행이 아직 없으면 글을 두고 null.
  Future<String?> _add(
    String text,
    LocalList? inbox,
    ScheduleDraft? schedule,
    String? taskId,
  ) async {
    if (inbox == null) {
      return null; // 받은편지함이 아직 로컬에 없으면 입력한 글을 지우지 않고 기다린다
    }
    if (quickInputBlockBlankTitle && text.trim().isEmpty) {
      return null; // 빈 입력·공백만이면 만들지 않는다 (Q34)
    }
    // 앞뒤를 자르지 않고 그대로 저장한다. 저장소 오류는 잡히지 않는 예외로 번지지 않게 오류 줄로 보인다 (Q61).
    try {
      // 새 할 일은 목록 **맨 위** (Q83 4, D-20): 엔진이 같은 트랜잭션에서 보이는 줄의 가장 작은 순서 값보다 작게 정한다.
      final id = await createFromQuickAdd(
        ref.read(syncSessionProvider),
        text,
        initial: _initialFor(inbox),
        schedule: schedule,
        taskId: taskId,
      );
      if (id != null && mounted) {
        _actionFailed.value = false;
      }
      return id;
    } on Object {
      if (mounted) {
        _actionFailed.value = true; // 입력한 글은 지우지 않는다
      }
      return null;
    }
  }

  void _openQuickAdd(LocalList? inbox) {
    if (!_canQuickAdd || inbox == null) {
      return;
    }
    final session = ref.read(syncSessionProvider);
    final date = quickAddDate(
      session,
      startDay: () => _initialFor(inbox).startDay,
    );
    unawaited(
      showQuickAdd(
        context,
        wide: widget.wide,
        store: session.store,
        drafts: session.quickAddDrafts,
        date: date,
        onSubmit: (text, schedule, taskId) =>
            _add(text, inbox, schedule, taskId),
      ),
    );
  }

  /// 새 할 일 단축키 (ITEM-119, Q87): 글 칸에 포커스가 없고 「+」가 있는 화면에서만 듣는다. 글 칸에서 친 `n` 은 글자로 들어간다.
  KeyEventResult _onKey(KeyEvent event, LocalList? inbox) {
    if (event is! KeyDownEvent || !_canQuickAdd || inbox == null) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey.keyLabel.toLowerCase() != newTaskShortcutKey) {
      return KeyEventResult.ignored;
    }
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused != null &&
        focused.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    _openQuickAdd(inbox);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(syncSessionProvider);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: '받은편지함 화면',
      container: true,
      explicitChildNodes: true,
      child: StreamBuilder<LocalList?>(
        stream: session.store.watchInbox(),
        builder: (context, inboxSnapshot) {
          final inbox = inboxSnapshot.data;
          return ListenableBuilder(
            listenable: widget.model,
            builder: (context, _) {
              final model = widget.model;
              final input = model.inputs;
              final selecting = _selecting;
              if (selecting != null) {
                final target = effectiveTarget(model.selected, input);
                if (selecting.target == target.key) {
                  return _selectionView(target);
                }
                _selecting = null; // 메뉴에서 다른 보기를 골랐다
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    widget.onSelectingChanged?.call(false);
                  }
                });
              }
              // 화면 제목은 고른 줄의 이름이다. 기본함은 서버 행 이름과 상관없이 「기본함」 (D-12). 행이 아직 없어도(Q79) 틀은 그대로다.
              final title = model.nameOf(model.selected, input);
              return Focus(
                autofocus: true,
                includeSemantics:
                    false, // 키 입력만 듣는다. 접근성 노드를 더하면 아래 화면의 노드가 하나로 합쳐진다.
                onKeyEvent: (_, event) => _onKey(event, inbox),
                child: Scaffold(
                  floatingActionButton: _canQuickAdd
                      ? Semantics(
                          label: str.a11yQuickAddOpen,
                          button: true,
                          enabled: inbox != null,
                          onTap: inbox == null
                              ? null
                              : () => _openQuickAdd(inbox),
                          excludeSemantics: true,
                          child: FloatingActionButton(
                            onPressed: inbox == null
                                ? null
                                : () => _openQuickAdd(inbox),
                            child: const Icon(Icons.add, size: 32),
                          ),
                        )
                      : null,
                  body: Stack(
                    children: [
                      SafeArea(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: listBodyMaxWidth,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  // 오른쪽 끝 ⋮ 의 가운데가 원본 캡처 `03-inbox` 처럼 오른쪽 가장자리에서 약 25dp (아이콘 단추 폭의 절반 + 이 여백).
                                  padding: EdgeInsets.fromLTRB(
                                    widget.onOpenMenu == null ? 16 : 4,
                                    4,
                                    listOptionsRightInset,
                                    8,
                                  ),
                                  child: Row(
                                    children: [
                                      if (widget.onOpenMenu != null)
                                        Semantics(
                                          label: str.a11yMenuOpen,
                                          button: true,
                                          onTap: widget.onOpenMenu,
                                          excludeSemantics: true,
                                          child: IconButton(
                                            icon: const Icon(Icons.menu),
                                            onPressed: widget.onOpenMenu,
                                          ),
                                        ),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Flexible(
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 4,
                                                ),
                                                child: Text(
                                                  title,
                                                  style: textTheme.headlineSmall
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ),
                                            ),
                                            _OfflineUnavailableBadge(
                                              store: session.store,
                                            ),
                                            _SendRoleMarker(session: session),
                                          ],
                                        ),
                                      ),
                                      _ListOptionsButton(
                                        model: model,
                                        target: effectiveTarget(
                                          model.selected,
                                          input,
                                        ),
                                        wide: widget.wide,
                                        onActionError: () =>
                                            _actionFailed.value = true,
                                        onSelect: () => _enterSelection(null),
                                      ),
                                    ],
                                  ),
                                ),
                                ValueListenableBuilder<SyncNotice?>(
                                  valueListenable: _notice,
                                  builder: (context, notice, _) =>
                                      notice == null
                                      ? const SizedBox.shrink()
                                      : SyncNoticeLine(
                                          notice: notice,
                                          store: session.store,
                                        ),
                                ),
                                ValueListenableBuilder<bool>(
                                  valueListenable: _repeatBlocked,
                                  builder: (context, blocked, _) => blocked
                                      ? const _RepeatBlockedLine()
                                      : const SizedBox.shrink(),
                                ),
                                if (inboxSnapshot.hasError || model.hasError)
                                  const _StorageErrorLine(),
                                ValueListenableBuilder<bool>(
                                  valueListenable: _actionFailed,
                                  builder: (context, failed, _) => failed
                                      ? const _StorageErrorLine()
                                      : const SizedBox.shrink(),
                                ),
                                _SyncErrorLine(store: session.store),
                                Expanded(
                                  child: _TaskList(
                                    inbox: inbox,
                                    model: model,
                                    target: effectiveTarget(
                                      model.selected,
                                      input,
                                    ),
                                    input: input,
                                    onActionError: () =>
                                        _actionFailed.value = true,
                                    onComplete: (id) =>
                                        unawaited(_complete(id)),
                                    onBlockedComplete: _showRepeatBlocked,
                                    onReopen: (id) => unawaited(_reopen(id)),
                                    onOpen: widget.onOpenTask,
                                    onSwipe: _onSwipe,
                                    onEnterSelection: _enterSelection,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      NoticeLayer(notices: _toasts),
                      // ↶ 단추: 아래 왼쪽. 좁은 화면은 위쪽 틀이 서랍 위에 그린다 (Q100).
                      if (!widget.undoOutside)
                        SessionUndoLayer(session: session, model: model),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// 목록 화면 오른쪽 위 ⋮ (접근성 이름 「목록 옵션」): 「완료된 할일 숨기기」(켜져 있으면 「완료된 할일 보이기」), 구분선,
/// 「그룹 및 정렬」, 「선택」 (spec §5.11.9, `09-sort-menu`, 6A A92). 원본의 나머지 항목은 뒤 단계라 만들지 않는다.
class _ListOptionsButton extends ConsumerWidget {
  const _ListOptionsButton({
    required this.model,
    required this.target,
    required this.wide,
    required this.onActionError,
    required this.onSelect,
  });

  final MenuModel model;

  /// 실제로 보여 주는 보기 (숨김 설정인 특수 목록은 기본함으로 바뀐 것).
  final MenuTarget target;
  final bool wide;
  final VoidCallback onActionError;
  final VoidCallback onSelect;

  Future<void> _toggleCompleted(SyncEngine engine) async {
    try {
      await engine.setShowCompleted(show: !model.inputs.showCompleted);
    } on Object {
      onActionError();
    }
  }

  /// 칩을 눌렀을 때: 일반 목록은 `lists` 의 `group_by`·`sort_by`·`sort_dir`, 그 밖의 보기는 `user_settings` 에 저장한다 (K1).
  Future<void> _saveSettings(SyncEngine engine, ListViewSettings next) async {
    final write = viewSettingsWriteOf(target, model.inputs, next);
    if (write == null) {
      return;
    }
    try {
      final listId = write.listId;
      if (listId != null) {
        await engine.setListViewSettings(
          listId,
          groupBy: write.groupBy,
          sortBy: write.sortBy,
          sortDir: write.sortDir,
        );
      } else {
        await engine.setViewSettings(
          write.viewKey!,
          groupBy: write.groupBy,
          sortBy: write.sortBy,
          sortDir: write.sortDir,
        );
      }
    } on Object {
      onActionError();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return OverflowMenuButton(
      label: str.a11yListOptions,
      entries: listOptionEntries(
        showCompleted: model.inputs.showCompleted,
        onToggleCompleted: () => unawaited(
          _toggleCompleted(ref.read(syncSessionProvider).engine),
        ),
        onGroupAndSort: () {
          final engine = ref.read(syncSessionProvider).engine;
          unawaited(
            showSortPanel(
              context,
              model: model,
              target: target,
              wide: wide,
              onChange: (next) => _saveSettings(engine, next),
            ),
          );
        },
        onSelect: onSelect,
      ),
    );
  }
}

/// 이 기기에 기본함 행이 아직 없을 때의 틀 (Q79): 「불러오는 중…」. 당겨오기가 한 번 실패하면 실패 안내와 「다시 시도」 (자동 재시도는 엔진이 계속한다).
/// 시간 제한으로 실패를 판정하지 않는다 — 엔진이 알린 실패만 보인다.
class _FirstPullFrame extends StatelessWidget {
  const _FirstPullFrame({required this.engine});

  final SyncEngine engine;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: engine.pullFailedChanges,
      initialData: engine.pullFailed,
      builder: (context, snapshot) {
        final failed = snapshot.data ?? false;
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!failed)
                const Text(str.inboxLoading, key: Key('inbox-loading')),
              if (failed) ...[
                Text(
                  str.inboxLoadFailed,
                  key: const Key('first-pull-failed'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 12),
                Semantics(
                  label: str.a11yRetry,
                  button: true,
                  onTap: () => unawaited(engine.pull()),
                  excludeSemantics: true,
                  child: OutlinedButton(
                    onPressed: () => unawaited(engine.pull()),
                    child: const Text(str.inboxRetryButton),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// 메모리 DB 로 내려가 로컬 저장을 못 쓰는 상태 표시 (B-flutter §4.3 「오프라인 사용 불가」 문구 그대로, 위치는 제목 줄 옆 — Q61 임시).
class _OfflineUnavailableBadge extends StatelessWidget {
  const _OfflineUnavailableBadge({required this.store});

  final LocalStore store;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: store.watchPersistent(),
      initialData: store.isPersistent,
      builder: (context, snapshot) {
        if (snapshot.data ?? true) {
          return const SizedBox.shrink();
        }
        return Flexible(
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Semantics(
              label: '오프라인 사용 불가',
              excludeSemantics: true, // 접근성 이름이 문구 그대로 하나만 되게 한다
              child: Text(
                '오프라인 사용 불가',
                key: const Key('offline-unavailable'),
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 보내기 담당 탭인지 알리는 보이지 않는 접근성 노드 (Q33, Q63): 웹 영속 모드에서만 있다 (메모리 모드·안드로이드에는 노드 자체가 없다).
class _SendRoleMarker extends StatelessWidget {
  const _SendRoleMarker({required this.session});

  final SyncSession session;

  @override
  Widget build(BuildContext context) {
    final engine = session.engine;
    if (!engine.sendLockIsCoordinated) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<bool>(
      stream: session.store.watchPersistent(),
      initialData: session.store.isPersistent,
      builder: (context, persistent) {
        if (!(persistent.data ?? true)) {
          return const SizedBox.shrink();
        }
        return StreamBuilder<bool>(
          stream: engine.sendPermissionChanges,
          initialData: engine.hasSendPermission,
          builder: (context, permission) => Semantics(
            label: (permission.data ?? false) ? '동기화 보내기 담당 탭' : '동기화 보내기 대기 탭',
            container: true,
            child: const SizedBox(width: 1, height: 1),
          ),
        );
      },
    );
  }
}

/// 반복 할 일의 체크 상자를 눌렀다는 안내 한 줄 (5A 계약 3.2).
class _RepeatBlockedLine extends StatelessWidget {
  const _RepeatBlockedLine();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Text(
        str.repeatCompleteBlockedNotice,
        style: TextStyle(color: Theme.of(context).colorScheme.tertiary),
      ),
    );
  }
}

/// 저장소 읽기·쓰기 오류 한 줄 (스프린트 3 단계 1, 1T 권장 수정 1). 문구는 Q61 임시.
class _StorageErrorLine extends StatelessWidget {
  const _StorageErrorLine();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Semantics(
        label: '저장 오류',
        child: Text(
          str.saveFailedNotice,
          key: const Key('storage-error'),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
  }
}

/// 서버가 거절해 화면에 남은 새 할 일·체크 항목 한 줄 (접근성 이름 `동기화 오류`). 서버 오류 코드를 글자로 보이지 않고 문구 표의 글자를 보인다 (4A-2 권장 수정 4, K6).
class _SyncErrorLine extends StatelessWidget {
  const _SyncErrorLine({required this.store});

  final LocalStore store;

  /// 줄이 가리키는 항목이 쓰려던 테이블·행 (문구가 대상을 가린다).
  Future<String> _text(String code) async {
    final failed = await visibleSyncError(store);
    return rejectionTextFor(
      store,
      code: code,
      table: failed?.rejectedTable,
      rowId: failed?.rowIds.firstOrNull,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: store.watchSyncError(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _StorageErrorLine();
        }
        final code = snapshot.data;
        if (code == null) {
          return const SizedBox.shrink();
        }
        return FutureBuilder<String>(
          key: ValueKey(code),
          future: _text(code),
          builder: (context, text) {
            final shown = text.data;
            if (shown == null) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Semantics(
                label: '동기화 오류',
                child: Text(
                  shown,
                  key: const Key('sync-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _TaskList extends ConsumerWidget {
  const _TaskList({
    required this.inbox,
    required this.model,
    required this.target,
    required this.input,
    required this.onActionError,
    required this.onComplete,
    required this.onBlockedComplete,
    required this.onReopen,
    this.onOpen,
    this.onSwipe,
    required this.onEnterSelection,
  });

  /// 줄을 길게 눌렀다 떼거나 오른쪽 클릭했다 (할 일 ID).
  final void Function(String id) onEnterSelection;

  final LocalList? inbox;
  final MenuModel model;

  /// 실제로 보여 줄 줄 (숨김 설정인 특수 목록은 기본함으로 바뀐 것, §5.11.12).
  final MenuTarget target;
  final MenuInputs input;
  final VoidCallback onActionError;

  /// 체크 상자를 눌렀다 / 완료 칸에서 체크를 풀었다 (할 일 ID).
  final void Function(String id) onComplete;
  final void Function(String id) onReopen;

  /// 열린 반복 할 일의 체크 상자를 눌렀다.
  final VoidCallback onBlockedComplete;

  /// 행의 제목 영역을 눌렀다 (할 일 ID).
  final void Function(String id)? onOpen;

  /// 밀기 단추·마우스 올림 단추·끝까지 밀기.
  final FutureOr<void> Function(ViewRow row, SwipeButton button)? onSwipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = inbox;
    final session = ref.watch(syncSessionProvider);
    if (list == null) {
      return _FirstPullFrame(engine: session.engine);
    }
    // 화면 데이터는 메뉴와 같은 로컬 데이터다 (개수와 화면의 할 일이 같은 데이터에서 나온다). 보기 종류에 따라 정렬·묶음·하위 할 일 펼침이 다르다.
    final view = buildListView(
      input: input,
      target: target,
      dateTexts: rowDateTexts,
      inboxName: str.inboxTitle,
    );
    final engine = session.engine;
    // 완료 칸: 「완료된 할일 숨기기」가 꺼져 있고(`showCompleted`) 이 보기에 완료 칸이 있을 때만, 완료한 것이 하나라도 있으면 보인다 (ITEM-217).
    final completed = input.showCompleted && hasCompletedSection(target)
        ? completedTasksOf(target, input)
        : const <MenuTaskRow>[];
    // 길게 눌러 끌기는 사용자 설정 정렬·그룹 없음인 기본함·일반 목록에서만 켠다 (ITEM-137). 그 밖의 보기는 끌어도 순서가 바뀌지 않는다.
    final reorderListId = dragAllowedIn(target, view.settings)
        ? dragListIdOf(target, input)
        : null;
    final body = Stack(
      children: [
        Semantics(
          label: '할 일 목록',
          container: true,
          explicitChildNodes: true,
          child: TaskListBody(
            // 보기가 바뀌면 접은 구간 상태를 새로 시작한다.
            key: ValueKey(target.key),
            view: view,
            today: input.today,
            showListStrip: !(target == MenuTarget.inbox || target.isList),
            onToggleFold: (row) => unawaited(_toggleFold(engine, row)),
            onComplete: (row) {
              final task = row.task;
              if (task != null) {
                onComplete(task.id);
              }
            },
            onBlockedComplete: onBlockedComplete,
            onSwipe: onSwipe,
            onEnterSelection: (row) {
              final task = row.task;
              if (task != null) {
                onEnterSelection(task.id);
              }
            },
            onOpen: onOpen == null
                ? null
                : (row) {
                    final task = row.task;
                    if (task != null) {
                      onOpen!(task.id);
                    }
                  },
            footer: completed.isEmpty
                ? null
                : CompletedCard(
                    tasks: completed,
                    dateLabelOf: (task) => _doneDateLabel(task, input.today),
                    onReopen: onReopen,
                    onEnterSelection: onEnterSelection,
                  ),
            onReorder: reorderListId == null
                ? null
                : (movedId, ids) => unawaited(
                    _saveOrder(
                      engine,
                      input,
                      reorderListId,
                      movedId,
                      ids,
                      view,
                    ),
                  ),
          ),
        ),
        // 그 목록의 로컬 데이터를 읽은 **뒤에만** 있다 (계약 3장). `받은편지함 화면` 은 불러오는 중에도 있어 완료 판정에 쓰지 않는다.
        if (model.loaded)
          Positioned(
            left: 0,
            top: 0,
            child: Semantics(
              label: str.a11yListLoaded,
              container: true,
              child: const SizedBox(width: 1, height: 1),
            ),
          ),
      ],
    );
    if (!(target == MenuTarget.inbox || target.isList)) {
      return body;
    }
    // 한 목록을 여는 화면은 1T 이래 그 목록의 읽기 스트림 오류도 저장 오류 줄로 알린다 (스프린트 3 단계 1, 1T 권장 수정 1).
    // 줄 내용은 위 [view] 가 만들고, 이 스트림은 읽기 오류를 알아채는 데만 쓴다.
    final listId = target == MenuTarget.inbox ? list.id : target.id!;
    return StreamBuilder<List<LocalTask>>(
      stream: session.store.watchTasks(listId),
      builder: (context, snapshot) => snapshot.hasError
          ? const Align(
              alignment: Alignment.topLeft,
              child: _StorageErrorLine(),
            )
          : body,
    );
  }

  /// 끌어 놓은 뒤: 그 목록(`list:{listId}`)의 같은 단계 줄들의 새 위치 값을 `sort_orders` 에 한 번에 저장한다 (00 §8.4, ITEM-137).
  /// 호출이 던진 오류는 오류 줄로 보인다 (Q61).
  Future<void> _saveOrder(
    SyncEngine engine,
    MenuInputs input,
    String listId,
    String movedId,
    List<String> ids,
    ListViewModel view,
  ) async {
    try {
      final values = sortOrdersAfterDrop(
        input: input,
        siblingIdsInNewOrder: ids,
        movedId: movedId,
        // 보이는 줄 전부(하위 할 일 포함)의 값을 한 요청으로 저장한다.
        visibleIds: [
          for (final section in view.sections)
            for (final row in section.rows)
              if (row.task != null) row.task!.id,
        ],
      );
      await engine.saveSortOrders(listViewKey(listId), values);
    } on Object {
      onActionError();
    }
  }

  /// 접기 표시 (ITEM-138): `tasks.is_collapsed` 만 바꾼다. 호출이 던진 오류는 오류 줄로 보인다 (Q61).
  Future<void> _toggleFold(SyncEngine engine, ViewRow row) async {
    final task = row.task;
    if (task == null) {
      return;
    }
    try {
      await engine.setTaskCollapsed(task.id, collapsed: !task.isCollapsed);
    } on Object {
      onActionError();
    }
  }
}

/// 임시 수정 대화상자를 열고 저장까지 한다 (3B, Q61·Q73 임시 — 4단계 상세 화면이 바꾼다): 새 제목을 받아 엔진 `updateTask` 로 로컬 먼저
/// 고친다 (00 §8.1 쓰기, 오프라인에서도 화면에 바로). 같은 제목이거나 공백뿐이면 아무것도 하지 않는다(Q73).
/// 앞뒤는 자르지 않고 그대로 저장한다(Q30). 호출이 던진 오류는 목록 화면의 오류 줄로 보인다 (Q61).
/// [context] 는 [InboxScreen] 아래의 것이어야 한다. 행의 수정 단추를 뺀 뒤(Q101) 화면에서는 부르지 않는다.
Future<void> showTitleEditDialog(BuildContext context, MenuTaskRow task) async {
  // 대화상자를 기다리는 동안 행이 다시 그려지거나 사라질 수 있어 엔진과 화면을 먼저 잡아 둔다.
  final engine = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(syncSessionProvider).engine;
  final screen = context.findAncestorStateOfType<_InboxScreenState>()!;
  final title = await showDialog<String>(
    context: context,
    builder: (_) => const _EditTitleDialog(),
  );
  if (title == null || title.trim().isEmpty || title == task.title) {
    return;
  }
  try {
    await engine.updateTask(task.id, {'title': title});
  } on Object {
    screen._actionFailed.value = true;
  }
}

/// 제목 수정 대화상자 (3B 임시, Q61·Q73): 칸 `제목 수정`·버튼 `저장`. `저장` 은 칸의 글을 그대로 돌려준다.
/// 칸은 비어 있고 자판 포커스를 받은 채 열린다 — 사람·`adb input text` 모두 칸을 누른 뒤 그대로 새 제목을 친다.
/// 칸 노드에 접근성 이름이 `content-desc` 로 붙도록 칸을 감싼 노드를 경계로 둔다(안드로이드는 입력칸의 이름을 힌트로만 내보낸다).
class _EditTitleDialog extends StatefulWidget {
  const _EditTitleDialog();

  @override
  State<_EditTitleDialog> createState() => _EditTitleDialogState();
}

class _EditTitleDialogState extends State<_EditTitleDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() => Navigator.of(context).pop(_controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      content: Semantics(
        label: '제목 수정',
        container: true,
        explicitChildNodes: true,
        child: TextField(
          controller: _controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(
            label: const ExcludeSemantics(child: Text('제목')),
            border: const OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        // container: AlertDialog 는 iOS·macOS(웹 Chrome on Mac 포함)에서 이름 붙은 explicitChildNodes 래퍼를 두지 않아,
        // 경계가 아닌 이 노드는 대화상자 노드에 합쳐져 웹 접근성 트리에서 사라진다 (3B 검수 1회차 SAVE-A11Y).
        Semantics(
          label: '저장',
          container: true,
          button: true,
          onTap: _save,
          excludeSemantics: true,
          child: FilledButton(onPressed: _save, child: const Text('저장')),
        ),
      ],
    );
  }
}

/// 세션의 ↶ 단추 (§5.11.6·§5.11.7). 화면 `Stack` 위에 둔다.
class SessionUndoLayer extends StatelessWidget {
  const SessionUndoLayer({
    super.key,
    required this.session,
    required this.model,
    this.bottomLift = 0,
  });

  final SyncSession session;
  final MenuModel model;
  final double bottomLift;

  @override
  Widget build(BuildContext context) {
    final actions = session.actions;
    return ListenableBuilder(
      listenable: actions,
      builder: (context, _) => UndoButtonLayer(
        bottomLift: bottomLift,
        onUndo: actions.canUndo
            ? () => unawaited(
                actions.undo(onRestore: (id) => model.releaseHeld([id])),
              )
            : null,
      ),
    );
  }
}

/// 완료한 줄의 날짜·시각 글자 (목록 줄과 같은 규칙, A93).
String? _doneDateLabel(MenuTaskRow task, DateTime today) => taskDateLabel(
  start: task.start,
  due: task.due,
  isAllDay: task.isAllDay,
  today: today,
  texts: rowDateTexts,
);
