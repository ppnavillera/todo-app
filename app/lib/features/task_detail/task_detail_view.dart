import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
import '../../app/draft_rows.dart';
import '../../app/layout.dart'
    show
        attachCardGap,
        attachCardLeftFromGlyphCenter,
        attachCardRowHeight,
        attachCardVerticalPadding,
        attachCardWidth,
        attachGlyphBottomFraction,
        attachGlyphLeftFraction,
        attachGlyphRightFraction,
        attachGlyphTopFraction,
        detailBarButtonHeight,
        detailBarButtonWidth,
        detailBarLeftPadding,
        isWideLayout;
import '../../app/screen_strings.dart' as str;
import '../../app/sync_session.dart';
import '../../app/unsaved_texts.dart';
import '../../core/clock/scheduler.dart';
import '../../core/errors/error_messages.dart';
import '../../core/rules/autosave/autosave.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/quick_add/draft.dart';
import '../../core/rules/quick_add/initial_values.dart';
import '../../core/rules/quick_add/returned_text.dart';
import '../../core/rules/recurrence/repeat_rule.dart';
import '../../core/rules/time/wall_clock.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart';
import '../../data/schedule/reminder_source.dart';
import '../../data/schedule/schedule_columns.dart';
import '../../data/sync/sync_engine.dart';
import '../../data/sync/sync_notice.dart';
import '../../data/sync/typed_journal.dart';
import '../../platform/files/file_picker_port.dart';
import '../../platform/input_focus/input_focus.dart';
import '../common/labeled_text_field.dart';
import '../common/permanent_delete_dialog.dart';
import '../quick_add/quick_add.dart';
import '../quick_add/quick_add_create.dart';
import '../quick_date/date_strings.dart' show timeText;
import '../quick_date/line_icons.dart';
import '../quick_date/schedule_actions.dart';
import '../repeat/repeat_strings.dart' show detailRepeatText;
import '../task_list/list_body.dart' show rowDateTexts;
import '../task_list/rejection_text.dart';
import '../task_list/sync_notice_line.dart';
import '../task_list/task_row.dart';
import 'anchored_menu.dart';
import 'attach_dialog.dart';
import 'attachment_section.dart';
import 'checklist_section.dart';
import 'detail_frame.dart';
import 'detail_status_entries.dart';
import 'markdown_confirm.dart';
import 'more_inner_sheet.dart';
import 'more_sheet.dart';
import 'move_dialog.dart';
import 'parent_link_screen.dart';
import 'subtask_flow.dart';
import 'tag_widgets.dart';

/// 할 일 상세 (spec §2 S7, 4B-1 계약 2·3단계, F3): 도구 막대(목록 이름)·날짜 줄·제목·본문·체크리스트 항목·하위 할 일 칸.
///
/// - **`taskId` 하나로** 열린다. 다른 할 일로 바뀌면(`taskId` 가 바뀜) 바뀌기 전에 이전 할 일의 예약된 저장을 **그 할 일의 ID 로** 먼저 실행한다 (C9, Q108).
///   닫을 때(이 위젯이 사라질 때)도 같다. 어느 틀(시트·팝업·패널)인지는 [frame] 이 알려 주고 폭은 모른다.
/// - 제목·본문은 **값이 실제로 바뀔 때만** 자동 저장을 예약한다 (`onChanged`, §5.2). 저장은 `updateTask(…, autosave: true)`.
/// - 편집할 수 없는 할 일(휴지통·닫힌 목록)에서 입력하려 하면 값은 바뀌지 않고 토스트가 뜬다 (§5.1, ITEM-140). 상세는 닫히지 않고 남는다.
/// - 이 위젯은 4B-1 단계 3 까지다: 모드 전환·항목 편집·우선순위·태그·이동·고정은 뒤 단계가 더한다.
class TaskDetailView extends StatefulWidget {
  const TaskDetailView({
    super.key,
    required this.session,
    required this.taskId,
    required this.frame,
    required this.onClose,
    this.handle,
    this.openedFromAllView = false,
    this.quickAddBarEnabled = quickAddBarEnabledDefault,
    this.compact = false,
  });

  /// 로그인한 사용자의 로컬 DB·엔진 묶음 (시트·팝업은 `ProviderScope` 위쪽 경로에 열리므로 명시해서 받는다).
  final SyncSession session;
  final String taskId;
  final DetailFrame frame;

  /// 닫기 (← 단추, Esc). 시트 가림막·뒤로가기·끌기는 틀이 닫는다.
  final VoidCallback onClose;

  /// 맨 위에 붙는 끌기 띠 (시트·전체 화면 틀만 넘긴다).
  final Widget? handle;

  /// 이 상세를 「전체」 보기에서 열었는가: 「저장 후 새로 만들기」의 한도 검사가 무료도 Pro 한도로 본다 (§5.3 1, A10 (3)).
  final bool openedFromAllView;

  /// 「빠른 추가 바」 설정 값 (F5 5): 켜짐이면 하위 할 일 추가가 빠른 추가 팝업을, 꺼짐이면 새 상세를 연다. 설정 화면이 생기면 그 값을 넘긴다 (`subtask_flow.dart`).
  final bool quickAddBarEnabled;

  /// 틀의 높이가 낮다(가로 휴대폰에서 자판이 뜬 팝업): 태그 칸이 열려 있으면 머리 도구 막대를, 아니면 입력 막대를 숨겨 고치는 칸이
  /// 보이게 한다. 판정은 틀(`app/`)이 한다 — 상세는 폭·높이를 모른다 (B-flutter §3.1·§4.4).
  final bool compact;

  @override
  State<TaskDetailView> createState() => TaskDetailViewState();
}

/// 편집할 수 없을 때 글 칸이 받은 글자를 되돌리고 안내를 알린다.
class _BlockingFormatter extends TextInputFormatter {
  _BlockingFormatter({required this.blocked, required this.onBlocked});

  final bool Function() blocked;
  final VoidCallback onBlocked;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (!blocked() || oldValue.text == newValue.text) {
      return newValue;
    }
    onBlocked();
    return oldValue;
  }
}

/// 글 칸 하나의 저장 상태 (Q210). 제목과 본문은 따로 본다.
class _TextSlot {
  /// 화면이 맞춰 둔 저장된 값: 처음 연 값, 받은 값, 내가 저장한 값.
  String base = '';

  /// 저장 중인 값과 그 수.
  String? sent;
  int saving = 0;

  /// 이 칸의 마지막 저장이 실패했다.
  bool failed = false;

  /// 포커스를 가진 채 친 적이 있다: 저장이 끝난 사이에도 치는 중이다.
  bool typed = false;

  /// 내 저장이 끝나면 행에 있을 값. 이것과 다른 글만 보낸다.
  String get seen => sent ?? base;
}

/// 지금 묶인 할 일의 글 칸들.
class _Texts {
  final title = _TextSlot();
  final content = _TextSlot();
}

class TaskDetailViewState extends State<TaskDetailView>
    with WidgetsBindingObserver {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _titleFocus = FocusNode();
  final _bodyFocus = FocusNode();
  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// 지금 이 상세가 묶인 할 일 ID. 저장 예약은 만들어질 때의 ID 를 들고 있어 바뀐 상세의 값을 읽지 않는다.
  String _boundId = '';
  JsonRow? _task;
  JsonRow? _list;
  List<JsonRow> _items = const [];

  /// 체크리스트 칸에 치던 글 (지금 묶인 할 일의 것).
  ChecklistDrafts _drafts = ChecklistDrafts();
  List<JsonRow> _children = const [];

  /// 마지막으로 읽은 할 일 행 전부. 삭제 대기 중인 하위를 칸에서 뺄 때 조상을 따진다.
  List<JsonRow> _allTasks = const [];
  bool _seen = false;
  bool _closeRequested = false;

  /// 칸마다의 원본 사본: 저장에 성공하거나 다른 곳의 값을 받을 때 그 칸만 바뀐다 (§5.2, Q210).
  _Texts _texts = _Texts();

  /// **열 때 사본** (빈 할 일 정리의 비교 기준, H-r): 상세를 연(새 행이면 만든) 순간의 제목·본문. 자동 저장이 갱신하는 [_original] 과 따로 두고 닫힐 때까지 바뀌지 않는다.
  OpenedCopy? _opened;

  /// 이 상세에서 **새로 만든 행**의 ID 들 (메모리에만 있는 표시, Q124). 그 할 일이 상세에서 빠질 때 정리 판정을 하고 표시를 지운다. 새로고침하면 사라져 그 행은 기존 할 일이 된다.
  final Set<String> _newHere = {};

  /// 새로 만든 행을 처음 그릴 때 제목 칸에 포커스를 준다 (F4 7).
  bool _focusTitleWhenSeen = false;

  /// 화면 기록 (F5 6): 지금 보이는 할 일 **아래에** 쌓인 할 일들 (맨 끝이 바로 이전). 비어 있으면 바닥이다.
  /// 들어갈 때는 지금 할 일의 예약된 저장만 바로 실행하고 정리 판정은 하지 않는다 (그 할 일은 스택에 남아 돌아올 자리다, 평가 R2).
  /// 정리 판정은 할 일이 상세에서 **빠질 때**(꺼내기·닫기·갈아 끼우기)만 한다.
  final List<String> _trail = [];

  /// 이 행을 서버가 거절했다는 안내가 왔다 (Q125): 행이 사라져 상세가 닫히기 전에 안내를 읽을 시간을 준다.
  bool _rejectedHere = false;
  late AutosaveController _autosave;

  Timer? _toastTimer;

  /// 지금 떠 있는 안내. 하위 할 일 창이 상세를 가리므로 그 창에도 비춘다.
  final _toast = ValueNotifier<String?>(null);

  /// 부모마다 하위 할 일 창에서 마지막으로 내준 순서값. 저장이 끝나기 전의 것은 [_children] 에 아직 없다.
  final _childOrderGiven = <String, double>{};

  /// 이 할 일의 「다른 기기에서 바뀜」 (00 §8.3, 5A A20b). 목록의 안내 줄은 상세·달력 시트 뒤에 가린다. 할 일마다 새로 만든다.
  late ValueNotifier<SyncNotice?> _syncNotice;

  /// 마지막으로 시작한 저장 (모드를 바꾸기 전에 본문 저장이 끝나기를 기다린다, §5.4 「본문 반영」이 먼저).
  Future<void> _lastSave = Future<void>.value();

  /// 항목을 되돌린 직후 420ms 동안 목록 순서·진행률·완료 상자를 이전 모양으로 붙잡는다 (`checklist_uncheck.dart`, §5.11.5).
  ScheduledTask? _holdTimer;
  ({List<String> order, JsonRow task})? _frozen;

  /// 열린 할 일의 자손 ID (이동·고정이 일부만 거절될 때 그 안내가 이 상세 것인지 알아보는 데 쓴다).
  Set<String> _descendants = const {};

  /// 이 할 일의 첨부 행(로컬)과 올리는 중인 첨부 (메모리 표지). 첨부 칸의 줄은 이 둘로 계산한다 (`attachmentLines`, §5.8·R11).
  List<AttachmentRecord> _attachRows = const [];
  List<UploadingAttachment> _uploading = const [];

  /// 입력 막대 📎 의 자리 (첨부 카드가 이 단추 위에 뜬다, 캡처 `23`).
  final GlobalKey _attachKey = GlobalKey();

  /// 입력 막대의 태그 입력 칸이 열려 있는가. 칸의 글자는 칸 위 후보 카드가 같이 본다.
  bool _tagOpen = false;
  final TextEditingController _tagText = TextEditingController();
  final FocusNode _tagFocus = FocusNode();
  Timer? _tagFocusTimer;

  /// 태그 칸에서 보낸 것의 저장 순서: 친 순서대로 붙고, 같은 새 이름을 빠르게 두 번 보내도 태그가 하나다.
  Future<void> _tagWrites = Future<void>.value();

  /// 붙이지 못해 태그 칸에 돌려놓은 글 (보낸 순서를 지키는 데 쓴다).
  final ReturnedText _tagReturned = ReturnedText();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.session.engine.addInputFlusher(_flushForJudgment);
    widget.session.addEndHook(_flushForSessionEnd);
    widget.session.addSaveHook(_saveBeforeLogout);
    widget.session.actions.addDeleteCloser(_closeForDelete);
    widget.session.actions.addListener(_onPendingDeletes);
    _titleFocus.addListener(_onTitleFocus);
    _bodyFocus.addListener(_onBodyFocus);
    _autosave = _makeAutosave(widget.taskId, '', '');
    _bind(widget.taskId);
  }

  /// 빈 새 행의 거절을 판정하기 전에 치던 제목·본문을 저장한다 (3C 4.1). 아직 더하지 않은 「항목 추가」 글이 있으면 true (빈 행이 아니다).
  Future<bool> _flushForJudgment(String taskId) async {
    if (taskId != _boundId) {
      return false;
    }
    _autosave.flushNow();
    await Future.wait([_lastSave, _itemWrites, _tagWrites]);
    return _drafts.add.trim().isNotEmpty;
  }

  /// 세션이 끝난다: 닫을 때처럼 치던 제목·본문·항목을 로컬에 내린다. 태그 칸의 글은 저장하는 칸이 아니라 맡겨 둔다.
  Future<void> _flushForSessionEnd() async {
    if (_tagOpen) {
      _tagDraft.keep(_tagText.text);
    }
    _autosave.flushNow();
    await Future.wait([_lastSave, _flushItems(), _tagWrites]);
    // 기다리는 사이 붙이지 못해 돌아온 글도 맡긴다.
    if (mounted && _tagOpen) {
      _tagDraft.keep(_tagText.text);
    }
  }

  /// 로그아웃을 누른 뒤, 끊기 전: 치던 제목·본문·항목을 저장하고 저장하지 못한 곳을 돌려준다. 취소하면 상세는 그대로다.
  /// 비워 둔 항목 제목은 지우지 않고 둔다. 태그 칸의 글은 저장하는 칸이 아니다.
  Future<Set<TypedPlace>> _saveBeforeLogout() async {
    final id = _boundId;
    _autosave.flushNow();
    await _lastSave;
    // 앞의 저장이 실패했으면 한 번 더 한다.
    await (_lastSave = _save(id, _title.text, _body.text));
    await _flushItems(blanks: false);
    await _tagWrites;
    if (!mounted || _boundId != id) {
      return {};
    }
    final textLeft =
        _task != null &&
        ((_savableTitle(_title.text) && _title.text != _texts.title.base) ||
            normalizeContent(_body.text) !=
                normalizeContent(_texts.content.base));
    return {
      if (textLeft) TypedPlace.text,
      if (_drafts.hasTitles) TypedPlace.item,
      if (_drafts.add.trim().isNotEmpty) TypedPlace.add,
      if (_tagOpen && _tagText.text.trim().isNotEmpty) TypedPlace.tag,
    };
  }

  /// 지우려고 닫는 중이다. 상세에서 다 빠지면(마지막 저장까지) 끝낸다.
  Completer<void>? _leavingForDelete;

  /// 상세에서 다 빠질 때의 마지막 저장.
  Future<void>? _closingSaves;

  /// 「항목 추가」 글을 더하지 못했다. 제목·본문의 실패는 칸마다 남는다 ([_TextSlot.failed]).
  bool _addSaveFailed = false;

  /// 지우거나 포기하기 전에: 치던 제목·본문·항목을 저장하고 더하지 않은 「항목 추가」 글은 항목으로 더한다 (6A D20). 하나라도
  /// 저장하지 못했으면 알리고 false: 그러면 아무것도 하지 않는다. 태그 칸의 글은 저장하는 칸이 아니라 맡겨 둔다. 저장하는 사이
  /// 상세가 닫혔으면 (뒤로가기) 마지막 저장을 기다린 결과다: 누른 것을 말없이 버리지 않는다.
  Future<bool> _saveForLeaving() async {
    final id = _boundId;
    final session = widget.session;
    final texts = _texts;
    _addSaveFailed = false;
    await session.draftsLoaded;
    if (mounted && _boundId != id) {
      return false;
    }
    final left = mounted ? await _saveBeforeLogout() : const <TypedPlace>{};
    if (!mounted) {
      await _closingSaves;
      if (texts.title.failed || texts.content.failed || _addSaveFailed) {
        session.actions.reportFailure();
        return false;
      }
      return true;
    }
    if (_boundId != id) {
      return false;
    }
    if (left.any((place) => place != TypedPlace.tag)) {
      _showToast(str.saveFailedNotice);
      return false;
    }
    if (_tagOpen) {
      _tagDraft.keep(_tagText.text);
    }
    return true;
  }

  /// 이 상세를 닫는다. 위에 연 창이 있으면 그것부터 닫고, 이미 닫히는 중이면 아무것도 하지 않는다 (없는 경로를 닫으면
  /// 아래의 화면이 닫힌다).
  void _closeSelf() {
    final route = ModalRoute.of(context);
    if (widget.frame != DetailFrame.panel && route != null) {
      if (!route.isActive) {
        return;
      }
      if (!route.isCurrent) {
        Navigator.of(context).popUntil((r) => r == route);
      }
    }
    widget.onClose();
  }

  /// [roots] 를 지우려 한다: 그 트리의 할 일이 이 상세에 열려 있으면 저장하고 닫는다. 저장하지 못했으면 false.
  Future<bool> _closeForDelete(Set<String> roots) async {
    final rows = await widget.session.store.allRows('tasks');
    if (!mounted) {
      return true;
    }
    final parentOf = {
      for (final r in rows) r['id']! as String: r['parent_id'] as String?,
    };
    bool doomed(String id) {
      final seen = <String>{};
      for (String? at = id; at != null && seen.add(at); at = parentOf[at]) {
        if (roots.contains(at)) {
          return true;
        }
      }
      return false;
    }

    if (![_boundId, ..._trail].any(doomed)) {
      return true;
    }
    if (!await _saveForLeaving()) {
      return false;
    }
    if (!mounted) {
      return true;
    }
    final already = _leavingForDelete;
    if (already != null) {
      await already.future; // 두 번 눌렀다: 먼저 부른 쪽이 닫고 있다
      return true;
    }
    final gone = _leavingForDelete = Completer<void>();
    _closeSelf();
    await gone.future;
    return true;
  }

  /// ⋮ 「삭제」: 저장 → (서버에 없는 할 일은 영구 삭제 확인) → 상세 닫기 → 삭제 대기와 ↶ (6A D20).
  Future<void> _deleteFromMenu() async {
    if (_task == null || guardEdit()) {
      return;
    }
    final id = _boundId;
    final session = widget.session;
    final navigator = Navigator.of(context);
    try {
      if (!await _saveForLeaving()) {
        return;
      }
      final permanent = await session.engine.permanentDeleteOf(id);
      if (mounted && _boundId != id) {
        return;
      }
      if (permanent != null &&
          (!navigator.mounted ||
              !await confirmPermanentDelete(navigator.context, permanent))) {
        return;
      }
      await session.actions.delete([id]);
    } on Object {
      if (mounted) {
        _showToast(str.saveFailedNotice);
      }
    }
  }

  /// ⋮ 「계획 취소」: 저장 → 포기 → 상세 닫기. 반복 할 일은 6A-2 까지 막는다.
  Future<void> _abandon() async {
    final task = _task;
    if (task == null || guardEdit()) {
      return;
    }
    if ('${task['repeat_rule'] ?? ''}'.isNotEmpty) {
      _showToast(str.repeatCompleteBlockedNotice);
      return;
    }
    final id = _boundId;
    try {
      if (!await _saveForLeaving()) {
        return;
      }
      if (await widget.session.actions.abandon(id) &&
          mounted &&
          _boundId == id) {
        _closeSelf();
      }
    } on Object {
      if (mounted) {
        _showToast(str.saveFailedNotice);
      }
    }
  }

  DraftSlot get _tagDraft => widget.session.draft('tag-input:$_boundId');

  /// 앱이 가려지면(hidden·paused, 웹은 탭 숨김) 치던 제목·본문·항목 제목을 내보내고 「항목 추가」 줄의 글은 항목으로 더한다: 그대로
  /// 종료되면 닫는 길을 지나지 않는다 (S18·P3, 사람 결정 2026-12-24). 알림창·권한 창(inactive)에는 하지 않는다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      flushPending();
      unawaited(_flushItems(blanks: false));
    }
  }

  @override
  void didUpdateWidget(TaskDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId) {
      // 다른 할 일로 바뀐다 (C9): 이전 할 일의 예약된 저장을 먼저 실행한 뒤(그 할 일의 ID 로) 정리하고 새 할 일을 연다.
      // 화면 기록에 쌓여 있던 할 일들도 모두 상세에서 빠진다.
      _leaveAll();
      _bind(widget.taskId);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.session.engine.removeInputFlusher(_flushForJudgment);
    widget.session.removeEndHook(_flushForSessionEnd);
    widget.session.removeSaveHook(_saveBeforeLogout);
    widget.session.actions.removeDeleteCloser(_closeForDelete);
    widget.session.actions.removeListener(_onPendingDeletes);
    _leaveAll();
    _toastTimer?.cancel();
    _toast.dispose();
    _tagFocusTimer?.cancel();
    _title.dispose();
    _body.dispose();
    _titleFocus.removeListener(_onTitleFocus);
    _bodyFocus.removeListener(_onBodyFocus);
    _titleFocus.dispose();
    _bodyFocus.dispose();
    _tagText.dispose();
    _tagFocus.dispose();
    super.dispose();
  }

  /// 삭제 대기가 바뀌었다: 하위 할 일 칸을 다시 그린다.
  void _onPendingDeletes() {
    if (mounted) {
      setState(() {});
    }
  }

  AutosaveController _makeAutosave(String id, String title, String content) =>
      AutosaveController(
        clock: widget.session.clock,
        scheduler: widget.session.scheduler,
        title: title,
        body: content,
        save: (t, b) => _lastSave = _save(id, t, b),
      );

  void _bind(String id, {bool focusTitle = false}) {
    _boundId = id;
    _task = null;
    _list = null;
    _items = const [];
    final keptAdd = widget.session.checklistAddDrafts.remove(id);
    final journal = widget.session.journal?.forTask(id);
    if (keptAdd != null) {
      journal?.resumeAdd();
    }
    final rows = widget.session.draftRows;
    _drafts = ChecklistDrafts(
      add: keptAdd ?? '',
      journal: journal,
      onAddCleared: () => rows.itemField(id, ''),
    );
    unawaited(widget.session.draftsLoaded.then((_) => _adoptRestored(id)));
    _children = const [];
    _seen = false;
    _closeRequested = false;
    _frozen = null;
    _descendants = const {};
    _attachRows = const [];
    _uploading = widget.session.engine.uploadingAttachments;
    _title.clear();
    _body.clear();
    _tagText.clear();
    _texts = _Texts();
    // 이 상세에서 새로 만든 행이면 열 때 사본은 빈 값이다 (행을 만든 순간의 값). 아니면 처음 읽은 행의 값으로 정한다 (`_onTasks`).
    _opened = _newHere.contains(id)
        ? const OpenedCopy(title: '', content: '')
        : null;
    _focusTitleWhenSeen = focusTitle;
    _rejectedHere = false;
    _syncNotice = ValueNotifier(null);
    _autosave = _makeAutosave(id, '', '');
    final store = widget.session.store;
    _subscriptions
      ..add(widget.session.engine.notices.listen(_onNotice))
      ..add(store.watchRows('tasks').listen(_onTasks))
      ..add(
        store
            .watchRows('lists')
            .listen(
              (rows) => setState(() {
                final listId = _task?['list_id'];
                _list = rows.where((r) => r['id'] == listId).firstOrNull;
              }),
            ),
      )
      ..add(
        store.watchRows('checklist_items').listen((rows) {
          final items = [
            for (final r in rows)
              if (r['task_id'] == _boundId && r['deleted_at'] == null) r,
          ]..sort(_bySortOrder);
          _keepVanishedDrafts(items);
          setState(() => _items = items);
        }),
      )
      ..add(
        store
            .watchRows('attachments')
            .listen(
              (rows) => setState(() {
                _attachRows = [
                  for (final r in rows)
                    if (r['task_id'] == _boundId) AttachmentRecord.fromRow(r),
                ];
              }),
            ),
      )
      ..add(
        widget.session.engine.uploadingChanges.listen(
          (items) => setState(() => _uploading = items),
        ),
      );
  }

  /// 이 할 일이 상세에서 비켜난다. 예약된 저장을 먼저 실행하고(Q108, C9) 구독·예약을 정리한다.
  ///
  /// - [leaving] 이 참이면 **상세에서 빠진다** (닫기 네 길·시트 끌기·패널의 다른 행·갈아 끼우기·화면 기록에서 꺼내기가 모두 여기를 지난다):
  ///   이 상세에서 새로 만든 빈 행이면 정리한다 (§5.2, H-r). 판정은 [shouldPurgeEmptyTask] 한 곳이다.
  ///   정리는 저장이 끝난 뒤에, 구독을 끊은 뒤에 시작한다 (사라진 행을 보고 상세가 한 번 더 닫히지 않게). 돌려주는 Future 는 그 정리가 끝났을 때 끝난다.
  /// - 거짓이면 **하위로 들어간다**: 저장만 하고 정리 판정은 하지 않으며 「새로 만든 행」 표시도 남긴다 (돌아올 자리).
  Future<void> _unbind({bool leaving = true}) {
    final id = _boundId;
    final created = leaving ? _newHere.remove(id) : false;
    final opened = _opened;
    final title = _title.text;
    final content = _body.text;
    _holdTimer?.cancel();
    _holdTimer = null;
    widget.session.engine.discardAttachmentUris(id);
    _autosave.flushNow();
    // 치던 체크리스트 글도 내보낸다 (S18·P3). 빈 행 정리는 이것까지 끝난 뒤에 판정한다.
    final saving = Future.wait([_lastSave, _flushItems()]);
    widget.session.trackSave(saving); // 곧바로 로그아웃해도 이 저장을 기다린다
    _autosave.dispose();
    // 더하지 못한 「항목 추가」 글은 다시 열 때까지 둔다.
    if (_drafts.add.trim().isNotEmpty) {
      widget.session.checklistAddDrafts[id] = _drafts.add;
      widget.session.draftRows.itemField(id, _drafts.add);
    }
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    if (!leaving) {
      return Future<void>.value();
    }
    final engine = widget.session.engine;
    final purged =
        created &&
            opened != null &&
            newTaskInsertsRowOnOpen &&
            _block == EditBlock.none
        ? _purgeIfEmpty(
            engine,
            widget.session.store,
            id,
            saving,
            opened,
            title,
            content,
          )
        : saving.then<void>((_) {}, onError: (Object _) {});
    // 화면에 남은 것(00 §8.3)은 상세에서 빠질 때 바뀐 것이 있으면 한 번 다시 보낸다 (C2). 저장과 빈 행 정리 뒤다.
    // 지우려고 닫을 때는 다시 보내지 않는다: 서버에 없는 것을 넣고 바로 지우게 된다.
    if (_leavingForDelete != null) {
      return purged;
    }
    return purged.then((_) => engine.resendKept([id]));
  }

  /// 상세 전체가 사라진다 (닫힘·다른 행으로 바뀜): 지금 할 일부터 시작해 화면 기록에 쌓인 할 일들도 위에서 아래로 차례로 상세에서 뺀다.
  /// 앞의 정리가 끝난 뒤에 다음 판정을 한다 (하위가 정리되면 그 부모에는 딸린 행이 없어지므로).
  void _leaveAll() {
    final engine = widget.session.engine;
    var chain = _unbind();
    final parked = _trail.reversed.toList();
    for (final id in parked) {
      final created = _newHere.remove(id);
      if (created && newTaskInsertsRowOnOpen) {
        chain = _purgeParkedIfEmpty(
          widget.session.engine,
          widget.session.store,
          id,
          chain,
        );
      }
    }
    _trail.clear();
    final leaving = _leavingForDelete;
    if (parked.isNotEmpty && leaving == null) {
      chain = chain.then((_) => engine.resendKept(parked));
    }
    if (leaving != null && !leaving.isCompleted) {
      leaving.complete(chain.then<void>((_) {}, onError: (Object _) {}));
    }
    _closingSaves = chain.then<void>((_) {}, onError: (Object _) {});
    if (widget.session.ending) {
      widget.session.trackClosing(chain);
    } else {
      unawaited(chain);
    }
  }

  /// 화면 기록에 쌓여 있던(저장은 들어갈 때 끝난) 새로 만든 행: [after] 가 끝난 뒤 지금 저장된 글이 비었고 딸린 행이 없으면 정리한다.
  static Future<void> _purgeParkedIfEmpty(
    SyncEngine engine,
    LocalStore store,
    String id,
    Future<void> after,
  ) async {
    try {
      await after;
      final row = await store.getRow('tasks', id);
      if (row == null || row['deleted_at'] != null) {
        return;
      }
      final dependents = await engine.taskHasDependents(id);
      if (shouldPurgeEmptyTask(
        createdInThisDetail: true,
        opened: const OpenedCopy(title: '', content: ''),
        title: '${row['title'] ?? ''}',
        content: '${row['content'] ?? ''}',
        hasDependents: dependents,
        attachmentCount: await engine.taskAttachmentCount(id),
        hasSchedule: _hasSchedule(row),
      )) {
        await engine.purgeEmptyTask(id);
      }
    } on Object {
      // 닫는 길을 막지 않는다.
    }
  }

  /// 빠지는 할 일이 이 상세에서 새로 만든 행이면: 비었는지 보고 비었으면 영구 삭제를 대기열에 넣는다 (넣기 → 고치기 → 정리 순서가 지켜진다, 00 §8.1).
  /// 이 정리는 최선이다: 실패해도 빈 행이 남을 뿐이고 아무 글도 잃지 않는다.
  static Future<void> _purgeIfEmpty(
    SyncEngine engine,
    LocalStore store,
    String id,
    Future<void> saving,
    OpenedCopy opened,
    String title,
    String content,
  ) async {
    try {
      await saving;
      final row = await store.getRow('tasks', id);
      final dependents = await engine.taskHasDependents(id);
      if (shouldPurgeEmptyTask(
        createdInThisDetail: true,
        opened: opened,
        title: title,
        content: content,
        hasDependents: dependents,
        attachmentCount: await engine.taskAttachmentCount(id),
        hasSchedule: _hasSchedule(row),
      )) {
        await engine.purgeEmptyTask(id);
      }
    } on Object {
      // 닫는 길을 막지 않는다.
    }
  }

  /// 날짜나 반복이 있는가 (빈 할 일 정리의 판정에 쓴다).
  static bool _hasSchedule(Map<String, Object?>? row) => [
    row?['start_local'],
    row?['due_local'],
    row?['repeat_rule'],
  ].any((value) => '${value ?? ''}'.isNotEmpty);

  /// 항목 쓰기의 순서: 뒤의 내보내기(닫기)는 앞의 것(앱이 가려질 때)이 끝난 뒤에 끝나야 빈 행 정리 판정이 그 항목을 본다.
  Future<void> _itemWrites = Future<void>.value();

  /// 치던 항목이 [next] 에 없다(다른 곳에서 지웠거나 글 모드로 바꿨다): 칸이 없어지기 전에 친 글을 꺼내 보관한다 (00 §8.3).
  /// 내가 비워 지우거나 글 모드로 바꾼 것은 그 전에 글을 꺼내 저장하므로 여기 남지 않는다.
  void _keepVanishedDrafts(List<JsonRow> next) {
    final live = {for (final item in next) item['id']};
    final taskId = _boundId;
    final drafts = _drafts;
    final engine = widget.session.engine;
    for (final item in _items) {
      final itemId = item['id']! as String;
      final draft = live.contains(itemId) ? null : drafts.take(itemId);
      if (draft == null) {
        continue;
      }
      final previous = _itemWrites;
      _itemWrites = () async {
        await previous;
        try {
          await engine.keepTypedItem(taskId, draft.text, itemId: itemId);
          drafts.journal?.saved(itemSlot(itemId), draft.text);
        } on Object {
          // 저장소 오류: 웹 기록이 남아 다음 실행이 다시 한다.
        }
      }();
    }
  }

  /// 되살린 「항목 추가」 글을 연다: 여는 사이 읽기가 끝났으면 칸의 글 앞에 넣는다. 한도 때문에 남았던 글이고 아직 한도면 까닭을 알린다.
  Future<void> _adoptRestored(String id) async {
    if (!mounted || _boundId != id) {
      return;
    }
    final session = widget.session;
    final limited = session.restoredFull.remove(id);
    final kept = session.checklistAddDrafts.remove(id);
    if (kept != null) {
      _drafts.replaceAdd(_drafts.returned.prepend(kept, _drafts.add));
      session.draftRows.itemField(
        id,
        _drafts.add,
        reason: limited ? draftReasonLimit : null,
      );
      setState(() {});
    }
    if (limited && await session.engine.checklistIsFull(id)) {
      final notice = await _checklistLimitText();
      if (mounted && _boundId == id) {
        _showToast(notice);
      }
    }
  }

  /// 치던 항목 제목과 「항목 추가」 줄을 저장한다 (S18·P3). 꺼내는 것은 부르는 즉시이고 넣기가 끝나면 끝난다.
  /// 편집이 막혔거나 항목·할 일이 더는 받지 못하면 (지워짐·글 모드) 저장하지 않고 보관한다 (00 §8.3).
  /// 앞서 Enter 로 보내 아직 끝나지 않은 더하기도 기다린다. 「항목 추가」 글이 칸에 남았으면(한도·저장소 오류) false.
  /// [blanks] 가 거짓이면(앱이 가려짐) 비운 제목은 두고 보낸다: 다시 치려던 항목이 지워지지 않게.
  Future<bool> _flushItems({bool blanks = true}) {
    final id = _boundId;
    final drafts = _drafts;
    drafts.flushes += 1;
    final renames = drafts.takeAll(blanks: blanks);
    final blocked = _block != EditBlock.none;
    final live = {for (final item in _items) item['id']};
    final add = closingAddsTypedChecklistItem ? drafts.add : '';
    String? addId;
    if (add.trim().isNotEmpty) {
      addId = _takeAddId(id, drafts, add);
      drafts.replaceAdd(''); // 바로 비운다: 가려짐과 닫기가 이어져도 한 번만 더한다
    }
    final session = widget.session;
    final previous = _itemWrites;
    final done = () async {
      await previous;
      for (final MapEntry(key: itemId, value: draft) in renames.entries) {
        try {
          if (blocked || !live.contains(itemId)) {
            await session.engine.keepTypedItem(id, draft.text, itemId: itemId);
          } else {
            await session.engine.renameChecklistItem(
              itemId,
              draft.text,
              seen: draft.seen,
              autosave: true,
            );
          }
          drafts.journal?.saved(itemSlot(itemId), draft.text);
        } on Object {
          // 닫는 길을 막지 않는다: 남은 제목과 새 항목은 이어서 저장한다.
          await _returnTitle(id, drafts, itemId, draft.text, draft.seen);
        }
      }
      if (add.trim().isEmpty) {
        return drafts.add.trim().isEmpty;
      }
      final added = await _sendAdd(id, drafts, add, addId, blocked: blocked);
      _addSaveFailed = !added;
      return added;
    }();
    _itemWrites = done;
    return done;
  }

  /// 「항목 추가」 글 [text] 를 더하기 시작한다: 그 항목의 ID. 치던 글 기록이 없는 곳에서는 앱이 꺼져도 남게 먼저 적는다.
  String? _takeAddId(String taskId, ChecklistDrafts drafts, String text) {
    final rows = widget.session.draftRows;
    final addId =
        drafts.journal?.takeAdd() ??
        (rows.enabled ? widget.session.engine.newItemId() : null);
    if (addId != null) {
      rows.sendingItem(taskId, addId, text);
    }
    return addId;
  }

  /// 저장하지 못한 고친 제목을 돌려놓는다: 그 칸을 보고 있으면 칸에(안내), 떠났으면 보관한다 (00 §8.3). 던지지 않는다.
  Future<void> _returnTitle(
    String taskId,
    ChecklistDrafts drafts,
    String itemId,
    String title,
    String seen,
  ) async {
    if (mounted &&
        identical(drafts, _drafts) &&
        _items.any((item) => item['id'] == itemId)) {
      drafts.restore(itemId, title, seen);
      _showToast(str.saveFailedNotice);
      return;
    }
    try {
      await widget.session.engine.keepTypedItem(taskId, title, itemId: itemId);
      drafts.journal?.saved(itemSlot(itemId), title);
    } on Object {
      // 보관도 못 한다: 웹 기록이 남는다.
    }
  }

  /// 「항목 추가」 글 하나를 더한다. Enter 와 닫는 길·가려짐이 같이 쓴다 (S18·P3). 어떻게 끝나든 글은 남는다: 더했거나,
  /// 그 할 일의 칸에 있거나(한도·저장소 오류), 보관함에 있다(글 모드·휴지통·보관·영구 삭제). 상세를 떠났어도 같다.
  ///
  /// [enterFlushes] 는 Enter 로 보낸 때의 `drafts.flushes` 다(칸에 글이 그대로 있다). 닫는 길은 칸을 비우고 와서 null.
  /// 돌려주는 값: 칸의 글을 치워도 되면(더했거나 보관했다) true. 던지지 않는다.
  Future<bool> _sendAdd(
    String taskId,
    ChecklistDrafts drafts,
    String text,
    String? addId, {
    required bool blocked,
    int? enterFlushes,
  }) async {
    // Enter 를 친 칸 앞에 그대로 있다: 그 뒤에 닫는 길·가려짐을 지나지 않았다.
    bool staying() =>
        enterFlushes != null &&
        drafts.flushes == enterFlushes &&
        mounted &&
        identical(drafts, _drafts);
    final session = widget.session;
    final rows = session.draftRows;
    void sent() {
      if (addId != null) {
        rows.sentItem(taskId, addId);
      }
    }

    // 글을 남긴 뒤에 「더하는 중」 줄을 지운다. 남기지 못하면 그 줄이 남는다.
    Future<void> giveBack({String? reason}) async {
      await _returnTyped(taskId, drafts, text, addId, reason: reason);
      sent();
    }

    try {
      var result = AddItemResult.notAllowed;
      if (!blocked) {
        (result, _) = await session.engine.addChecklistItem(
          taskId,
          text,
          id: addId,
        );
      }
      if (result == AddItemResult.added) {
        drafts.journal?.added(addId);
        sent();
        return true;
      }
      if (result == AddItemResult.limitReached) {
        drafts.journal?.addFailed(addId);
        final stayed = staying();
        if (!stayed) {
          session.restoredFull.add(taskId); // 다음에 열 때 까닭을 알린다
        }
        await giveBack(reason: draftReasonLimit);
        if (!stayed) {
          session.engine.noticeChecklistLimit();
          return false;
        }
        final notice = await _checklistLimitText();
        if (staying()) {
          _showToast(notice);
        }
        return false;
      }
      if (staying()) {
        // 칸에 그대로 둔다: 닫을 때 보관한다.
        drafts.journal?.addFailed(addId);
        await giveBack();
        return false;
      }
      // 글 모드·휴지통·보관·영구 삭제라 더할 수 없다: 칸이 보이지 않거나 쓸 수 없으므로 보관한다.
      await session.engine.keepTypedItem(taskId, text, itemId: addId);
      drafts.journal?.added(addId);
      sent();
      return true;
    } on Object {
      drafts.journal?.addFailed(addId);
      final stayed = staying();
      try {
        await giveBack();
      } on Object {
        // 보관도 못 한다: 웹 기록이 남는다.
      }
      if (stayed) {
        _showToast(str.saveFailedNotice);
      }
      return false;
    }
  }

  /// 더하지 못한 「항목 추가」 글을 돌려놓는다: 그 할 일을 보고 있으면 칸에, 떠났으면 다시 열 때의 칸에. 보낸 뒤 그 칸 앞을
  /// 떠나지 않았으면([from] 이 지금 칸의 것) 그 뒤에 친 글 앞에 합쳐 보인다. 떠났다 온 칸이나 다시 열 때의 칸에 이미 다른 글이
  /// 있으면 보관한다(00 §8.3): 어느 쪽도 덮지 않는다. 칸에 넣는 것은 부르는 즉시 한다.
  Future<void> _returnTyped(
    String taskId,
    ChecklistDrafts from,
    String text,
    String? addId, {
    String? reason,
  }) async {
    final rows = widget.session.draftRows;
    if (mounted && _boundId == taskId) {
      final current = _drafts.add.trim();
      if (current == text.trim()) {
        rows.itemReturned(taskId, addId, _drafts.add, reason: reason);
        return;
      }
      if (current.isEmpty || identical(from, _drafts)) {
        final merged = _drafts.returned.merge(text, _drafts.add);
        _drafts.replaceAdd(merged);
        if (merged != text) {
          // 치던 글 기록에도 합친 한 줄만 남긴다: 따로 남으면 다시 열 때 앞의 글이 한 번 더 더해진다.
          _drafts.journal?.added(addId);
          _drafts.journal?.typeAdd(merged);
        }
        rows.itemReturned(taskId, addId, merged, reason: reason);
        return;
      }
    } else {
      final kept = widget.session.checklistAddDrafts[taskId];
      if (kept == null || kept.trim().isEmpty) {
        widget.session.checklistAddDrafts[taskId] = text;
        rows.itemReturned(taskId, addId, text, reason: reason);
        return;
      }
      if (kept.trim() == text.trim()) {
        rows.itemReturned(taskId, addId, kept, reason: reason);
        return;
      }
    }
    await widget.session.engine.keepTypedItem(taskId, text, itemId: addId);
    from.journal?.added(addId);
  }

  /// 내용 자리의 마지막 높이 (낮은 모양에서 커서를 따라 스크롤하는 데만 쓴다).
  double _contentHeight = 0;

  /// 낮은 모양에서 내용 자리가 바뀌면 지금 치는 칸의 커서가 보이게 스크롤한다. 글 칸의 자동 스크롤은 자판이 뜨는 순간에 돌고 팝업은
  /// 그 뒤에 줄어들어, 그대로 두면 치는 칸이 화면 밖에 남는다.
  void _followCaret(double height) {
    final changed = height != _contentHeight;
    _contentHeight = height;
    if (!widget.compact || !changed) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final focused = mounted
          ? FocusManager.instance.primaryFocus?.context
          : null;
      final editable =
          focused is StatefulElement && focused.state is EditableTextState
          ? focused.state as EditableTextState
          : focused?.findAncestorStateOfType<EditableTextState>();
      final selection = editable?.textEditingValue.selection;
      if (editable != null && selection != null && selection.isValid) {
        editable.bringIntoView(selection.extent);
      }
    });
  }

  /// 예약된 저장을 바로 실행한다 (닫을 때·갈아 끼울 때 위쪽 틀이 부른다).
  void flushPending() => _autosave.flushNow();

  /// Esc 한 번의 처리 (B §4.4, 4B-1 평가 권장 3, 4B-2 F5 6): 입력 막대의 태그 입력 칸이 떠 있으면 **칸만 닫고** 상세는 남는다.
  /// 화면 기록이 둘 이상이면 **한 단계 뒤로** 간다. 바닥이면 상세를 닫는다.
  /// 날짜를 고르던 [id] 가 없어졌다: 안내를 눈에 남는 한 곳에 낸다.
  Future<void> _noticeGone(String id) async {
    final engine = widget.session.engine;
    // 막 사라진 때에는 아직 그 하위를 가리킨다: 돌아갈 앞 할 일이 있으면 곧 그것이 목록을 가린다. 그 앞 할 일도 함께
    // 없어졌으면 상세가 바로 닫혀 여기에 띄운 것은 함께 사라진다.
    final previous = !mounted || widget.frame == DetailFrame.panel
        ? null
        : _boundId != id
        ? _boundId
        : _trail.lastOrNull;
    final stays =
        previous != null &&
        await widget.session.store.getRow('tasks', previous) != null;
    if (stays && mounted) {
      _showToast(str.taskDeletedSaveFailedNotice);
    } else {
      engine.noticeTaskGone(id);
    }
  }

  /// 시트·팝업은 이 위젯의 단축키가, 패널은 [DetailPanel] 의 키 처리가 같은 곳을 부른다. 위에 다른 창이 떠 있으면(메뉴·이동 창 등) 그 창의 몫이라 여기에 오지 않는다.
  /// 상세를 닫지 않고 처리했으면(칸 닫기·한 단계 뒤로) true.
  bool handleEscape() {
    if (_tagOpen) {
      _tagFocusTimer?.cancel();
      setState(() {
        _tagOpen = false;
        _tagText.clear();
      });
      return true;
    }
    if (_trail.isNotEmpty) {
      _popLevel();
      return true;
    }
    widget.onClose();
    return false;
  }

  /// 화면 기록에서 한 단계 뒤로 (`상세 뒤로`·Esc·안드로이드 뒤로가기): 지금 할 일은 상세에서 빠지므로(저장 → 정리 판정) 바로 이전 할 일로 돌아간다.
  /// 바닥(기록이 없음)이면 상세를 닫는다.
  void _popLevel() {
    if (_trail.isEmpty) {
      widget.onClose();
      return;
    }
    final previous = _trail.removeLast();
    unawaited(_unbind());
    setState(() => _bind(previous));
  }

  /// 하위 할 일 [childId] 로 들어간다 (F5 6): 지금 할 일은 저장만 하고 정리 판정 없이 화면 기록에 쌓인다. [createdHere] 는 이 상세에서 막 만든 빈 행이라는 표시다.
  void _enterChild(String childId, {bool createdHere = false}) {
    final parentId = _boundId;
    unawaited(_unbind(leaving: false));
    _trail.add(parentId);
    if (createdHere) {
      _newHere.add(childId);
    }
    setState(() => _bind(childId, focusTitle: true));
  }

  /// 이 할 일(또는 그 항목·자손)의 쓰기를 서버가 거절해 로컬이 되돌려졌다 (§7.1, A11): 거절 코드를 문구 표로 바꿔 같은 토스트를 띄운다.
  /// 값은 이미 서버 값으로 돌아갔다.
  void _onNotice(SyncNotice notice) {
    final rowId = notice.rowId;
    final mine =
        rowId == _boundId ||
        _descendants.contains(rowId) ||
        _items.any((i) => i['id'] == rowId);
    if (notice.kind == SyncNoticeKind.changedElsewhere &&
        (rowId == _boundId || _items.any((i) => i['id'] == rowId))) {
      // 같은 안내가 다시 와도 새로 보인다 (객체가 다르다).
      _syncNotice.value = notice;
    }
    if (mine && notice.kind == SyncNoticeKind.movedToInbox) {
      _showToast(str.movedToInboxNotice);
    }
    if (notice.kind != SyncNoticeKind.saveFailed || !mine) {
      return;
    }
    if (rowId == _boundId) {
      _rejectedHere = true; // 이 행의 쓰기가 거절됐다 (새 행 넣기 거절이면 곧 행이 사라진다, Q125)
      // 로컬이 서버 값으로 되돌려졌다: 치는 중이던 칸도 저장한 글이면 따라간다.
      _texts.title.typed = false;
      _texts.content.typed = false;
      unawaited(_refreshText(_boundId, _texts));
    }
    unawaited(
      rejectionTextFor(
        widget.session.store,
        code: notice.code,
        table: notice.table,
        rowId: rowId,
      ).then((text) {
        if (mounted) {
          _showToast(text);
        }
      }),
    );
  }

  static int _bySortOrder(JsonRow a, JsonRow b) =>
      ((a['sort_order'] as num?) ?? 0).compareTo(
        (b['sort_order'] as num?) ?? 0,
      );

  void _onTasks(List<JsonRow> rows) {
    final row = rows.where((r) => r['id'] == _boundId).firstOrNull;
    if (row == null) {
      // 할 일이 사라졌다(다른 기기에서 영구 삭제 등): 닫는다.
      if (!_closeRequested) {
        _closeRequested = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            return;
          }
          // 화면 기록에 쌓인 할 일이 있으면 그 사이로 돌아간다. 바닥이면 닫는다.
          void leave() {
            if (_trail.isNotEmpty) {
              _popLevel();
              return;
            }
            // 시트·팝업 위에 연 창(날짜 시트 등)이 있으면 그것부터 닫는다. 안 그러면 [onClose] 가 맨 위의 창만 닫고
            // 없는 할 일의 상세가 남는다. 고르던 것을 버리게 되므로 알린다. 패널은 경로가 아니라 위의 창을 남긴다.
            final route = ModalRoute.of(context);
            if (widget.frame != DetailFrame.panel &&
                route != null &&
                !route.isCurrent) {
              if (!route.isActive) {
                return; // 이미 닫히는 중이다: 닫을 것이 없다 (아래 [popUntil] 은 없는 경로를 찾아 화면까지 닫는다)
              }
              Navigator.of(context).popUntil((r) => r == route);
              // 저장할 것이 있던 창(날짜 시트)일 때만 알린다.
              if (_datePicking) {
                widget.session.engine.noticeTaskGone(_boundId);
              }
            }
            widget.onClose();
          }

          if (_rejectedHere) {
            // 새 행 넣기를 서버가 거절했다 (Q125): 안내(토스트)가 이 상세 안에 뜨므로 읽을 시간만큼 두었다가 닫는다.
            widget.session.scheduler.after(noticeToastDuration, () {
              if (mounted) {
                leave();
              }
            });
          } else {
            leave();
          }
        });
      }
      return;
    }
    final children = [
      for (final r in rows)
        if (r['parent_id'] == _boundId && r['deleted_at'] == null) r,
    ]..sort(_bySortOrder);
    final byParent = <String, List<String>>{};
    for (final r in rows) {
      final parent = r['parent_id'];
      if (parent is String && r['deleted_at'] == null) {
        byParent.putIfAbsent(parent, () => []).add(r['id']! as String);
      }
    }
    final descendants = <String>{};
    void walk(String id) {
      for (final child in byParent[id] ?? const <String>[]) {
        if (descendants.add(child)) {
          walk(child);
        }
      }
    }

    walk(_boundId);
    setState(() {
      _task = row;
      _allTasks = rows;
      _children = children;
      _descendants = descendants;
      if (!_seen) {
        _seen = true;
        _opened ??= OpenedCopy(
          title: '${row['title'] ?? ''}',
          content: '${row['content'] ?? ''}',
        );
        _adoptText(row, first: true);
        if (_focusTitleWhenSeen) {
          _focusTitleWhenSeen = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _boundId == row['id']) {
              _titleFocus.requestFocus();
            }
          });
        }
      } else {
        _adoptText(row);
      }
    });
    // 목록 행은 할 일이 정해진 뒤에 읽는다.
    unawaited(
      widget.session.store.getRow('lists', '${row['list_id']}').then((list) {
        if (mounted && _boundId == row['id']) {
          setState(() => _list = list);
        }
      }),
    );
  }

  /// 칸의 글을 서버·로컬 행의 값으로 맞춘다. **치는 중이 아닌 칸만** 맞추고 그 칸의 원본 사본도 함께 옮긴다. 치는 칸은
  /// 글·커서·원본 사본이 그대로다 (Q210). [first] 면 둘 다 맞춘다.
  void _adoptText(JsonRow row, {bool first = false}) {
    final title = '${row['title'] ?? ''}';
    final content = '${row['content'] ?? ''}';
    final slots = _texts;
    if (first ||
        (slots.title.saving == 0 &&
            !slots.title.typed &&
            _title.text == slots.title.base)) {
      slots.title.base = title;
      _replaceText(_title, title, _titleFocus);
    }
    if (first ||
        (slots.content.saving == 0 &&
            !slots.content.typed &&
            normalizeContent(_body.text) ==
                normalizeContent(slots.content.base))) {
      slots.content.base = content;
      _replaceText(_body, content, _bodyFocus);
    }
    _autosave.rebase(_title.text, _body.text);
  }

  static void _replaceText(
    TextEditingController controller,
    String text,
    FocusNode focus,
  ) {
    if (controller.text == text) {
      return;
    }
    final at = controller.selection.extentOffset;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: focus.hasFocus && at >= 0 && at < text.length
            ? at
            : text.length,
      ),
    );
  }

  /// 저장이 끝났거나 칸을 벗어났다: 그 사이 받은 값이 있으면 지금 행으로 맞춘다.
  Future<void> _refreshText(String id, _Texts texts) async {
    try {
      final row = await widget.session.store.getRow('tasks', id);
      if (row != null && mounted && identical(texts, _texts)) {
        _adoptText(row);
      }
    } on Object {
      // 다음에 행이 바뀔 때 맞춘다.
    }
  }

  void _onTitleFocus() => _onFieldFocus(_titleFocus, _texts.title);
  void _onBodyFocus() => _onFieldFocus(_bodyFocus, _texts.content);

  void _onFieldFocus(FocusNode focus, _TextSlot slot) {
    if (!focus.hasFocus && slot.typed) {
      slot.typed = false;
      unawaited(_refreshText(_boundId, _texts));
    }
  }

  // ── 저장 (§5.2) ────────────────────────────────────────────────

  void _onTitleEdited(String _) {
    _texts.title.typed = _titleFocus.hasFocus;
    _onEdited();
  }

  void _onBodyEdited(String _) {
    _texts.content.typed = _bodyFocus.hasFocus;
    _onEdited();
  }

  void _onEdited() {
    _noteTyped();
    _autosave.onEdited(_title.text, _body.text);
  }

  /// 아직 저장되지 않은 제목·본문을 적어 둔다 (Q176, 웹만). 고치지 않은 칸은 적지 않는다.
  void _noteTyped() {
    final journal = widget.session.journal?.forTask(_boundId);
    if (journal == null) {
      return;
    }
    final titleBase = _texts.title.base;
    final contentBase = _texts.content.base;
    if (!_savableTitle(_title.text)) {
      journal.drop(titleSlot); // 저장하지 않을 제목은 다시 읽어서도 저장하지 않는다
    } else if (_title.text != titleBase || journal.has(titleSlot)) {
      journal.type(titleSlot, _title.text, base: titleBase);
    }
    if (_body.text != contentBase || journal.has(contentSlot)) {
      journal.type(
        contentSlot,
        normalizeContent(_body.text),
        base: contentBase,
      );
    }
  }

  static bool _savableTitle(String title) =>
      !(validateTitleBeforeSave && title.trim().isEmpty);

  /// 자동 저장이 실행되는 순간의 최신 제목·본문 가운데 **바꾼 칸만** 저장한다 (Q210). [id] 는 그 저장을 예약한 할 일이다.
  /// 저장 전 검증은 하지 않는다 (`validateTitleBeforeSave` = false: 빈 제목도, 1000자 제목도 그대로 나간다, §5.2 [추정]).
  /// 보낼 것이 없으면 앞의 저장이 끝날 때까지를 돌려준다.
  Future<void> _save(String id, String title, String body) {
    final texts = _texts;
    final content = normalizeContent(body);
    // 저장에 실패한 칸을 원래 글로 되돌렸다: 남은 글이 없으므로 실패도 없다. 남겨 두면 「삭제」가 거절된다.
    if (texts.title.saving == 0 && title == texts.title.seen) {
      texts.title.failed = false;
    }
    if (texts.content.saving == 0 &&
        content == normalizeContent(texts.content.seen)) {
      texts.content.failed = false;
    }
    if (!_savableTitle(title)) {
      return _lastSave;
    }
    final changes = <String, String>{
      if (title != texts.title.seen) 'title': title,
      if (content != normalizeContent(texts.content.seen)) 'content': content,
    };
    if (changes.isEmpty) {
      return _lastSave;
    }
    _TextSlot slotOf(String field) =>
        field == 'title' ? texts.title : texts.content;
    final seen = {for (final field in changes.keys) field: slotOf(field).seen};
    final journal = widget.session.journal?.forTask(id);
    for (final MapEntry(key: field, :value) in changes.entries) {
      slotOf(field)
        ..sent = value
        ..saving += 1;
      journal?.submitted(field == 'title' ? titleSlot : contentSlot, value);
    }
    return () async {
      var saved = false;
      try {
        await widget.session.engine.updateTask(
          id,
          changes,
          autosave: true,
          seen: seen,
        );
        saved = true;
      } on Object {
        if (mounted && _boundId == id) {
          _showToast(str.saveFailedNotice);
        }
      }
      for (final MapEntry(key: field, :value) in changes.entries) {
        final slot = slotOf(field);
        // 그 칸을 다시 저장할 때까지 남는다: 뒤에 끝난 다른 칸의 성공이 지우지 않는다.
        slot.failed = !saved;
        if (saved) {
          journal?.saved(field == 'title' ? titleSlot : contentSlot, value);
          slot.base = value;
        }
        slot.saving -= 1;
        if (slot.saving == 0) {
          slot.sent = null;
        }
      }
      if (saved && mounted && identical(texts, _texts)) {
        unawaited(_refreshText(id, texts));
      }
    }();
  }

  // ── 편집 막기 (§5.1, ITEM-140) ─────────────────────────────────

  EditBlock get _block => editBlock(
    inTrash: _task?['deleted_at'] != null,
    listClosed: _list?['is_closed'] == true,
  );

  bool get _isNote => _task?['kind'] == 'note';

  /// 편집할 수 없는 상태인가. 그렇다면 토스트를 띄우고 true 를 돌려준다.
  bool guardEdit() {
    if (_block == EditBlock.none) {
      return false;
    }
    _showBlocked();
    return true;
  }

  void _showBlocked() {
    final notice = editNotice(_block, isNote: _isNote);
    if (notice != null) {
      _showToast(_noticeText(notice));
    }
  }

  static String _noticeText(BlockNotice notice) => switch (notice) {
    BlockNotice.trashTask => serverRejectionText('IN_TRASH'),
    BlockNotice.trashNote => serverRejectionText('IN_TRASH', isNote: true),
    BlockNotice.archivedTask => serverRejectionText('LIST_CLOSED'),
    BlockNotice.archivedNote => serverRejectionText(
      'LIST_CLOSED',
      isNote: true,
    ),
  };

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() => _toast.value = text);
    _toastTimer = Timer(noticeToastDuration, () {
      if (mounted) {
        setState(() => _toast.value = null);
      }
    });
  }

  late final _blockingFormatter = _BlockingFormatter(
    blocked: () => _block != EditBlock.none,
    onBlocked: _showBlocked,
  );

  // ── 완료 (체크 상자, 4A-2 와 같은 완료 처리) ───────────────────

  Future<void> _toggleDone() async {
    final task = _task;
    if (task == null || guardEdit()) {
      return;
    }
    final engine = widget.session.engine;
    try {
      if (task['status'] == 'open') {
        // ↶ 대상은 되지 않는다. 삭제 대기 중인 하위를 닫지 않는 것만 목록의 완료와 같다.
        await engine.completeTask(
          _boundId,
          skip: widget.session.actions.keptFromClosing,
        );
      } else {
        await engine.reopenTask(_boundId);
      }
    } on Object {
      if (mounted) {
        _showToast(str.saveFailedNotice);
      }
    }
  }

  /// 열린 반복 할 일의 체크 상자: 완료하지 않고 안내만 한다 (5A 계약 3장). 편집할 수 없는 할 일이면 그 거절 안내다.
  void _blockedComplete() {
    if (!guardEdit()) {
      _showToast(str.repeatCompleteBlockedNotice);
    }
  }

  // ── 날짜 (§5.6 「직접 고르기」, 5A 계약 A42) ─────────────────────

  Widget _syncNoticeLine(ValueNotifier<SyncNotice?> notice) =>
      ValueListenableBuilder<SyncNotice?>(
        valueListenable: notice,
        builder: (context, value, _) => value == null
            ? const SizedBox.shrink()
            : SyncNoticeLine(notice: value, store: widget.session.store),
      );

  /// 날짜 시트를 열어 고르는 중이다.
  bool _datePicking = false;

  /// 달력 시트를 열고 고른 일정을 저장한다 (순서는 `quick_date/schedule_actions.dart`).
  Future<void> _openDate() async {
    if (_task == null || guardEdit()) {
      return;
    }
    final id = _boundId;
    final engine = widget.session.engine;
    _datePicking = true;
    await editScheduleWithSheet(
      context,
      widget.session,
      id,
      banner: _syncNoticeLine(_syncNotice),
      stillOpen: () => mounted && _boundId == id,
      // 창이 열린 동안 폭이 바뀌어 이 상세(패널)가 사라져도 고른 값은 저장한다 (A11). 그 사이 편집할 수 없게 됐으면 저장하지 않는다.
      blocked: () async => mounted && _boundId == id && guardEdit(),
      onFailed: () {
        if (mounted) {
          _showToast(str.saveFailedNotice);
        } else {
          engine.noticeSaveFailed(id); // 상세(패널)가 먼저 사라졌다
        }
      },
      // 삭제 안내는 한 곳에만 낸다: 하위의 날짜를 고르는 사이 하위가 없어져 이 상세(시트·팝업)가 바로 앞 할 일로 남았으면
      // 여기에, 그 밖(닫히는 중, 옆에 목록이 보이는 패널, 앞 할 일도 함께 없어짐)에는 목록의 안내 줄에.
      onGone: () => unawaited(_noticeGone(id)),
      // 방금 저장한 것도 돌아간 것처럼 읽히지 않게 지난 안내를 지운다.
      onSaved: () {
        if (mounted && _boundId == id) {
          _syncNotice.value = null;
        }
      },
    );
    _datePicking = false;
  }

  // ── 그리기 ─────────────────────────────────────────────────────

  String get _listName {
    final list = _list;
    if (list == null) {
      return '';
    }
    return list['is_inbox'] == true ? str.inboxTitle : '${list['name'] ?? ''}';
  }

  /// 날짜 줄의 첫 줄: 오늘·내일은 「오늘, 12월 9일」, 다음 주는 「다음 일, 12월 27일」, 그 밖은 「12월 9일」. 시각이 있으면 뒤에
  /// 「, 오후 4:00」 (§5.11.2, 캡처 `45`·`62b`). 시작과 끝이 다르면 둘을 함께 보인다(「오전 9:00 - 오전 11:00」, 「3월 8일 - 3월 10일」
  /// [추정]). 날짜가 없으면 null.
  String? _dateText(JsonRow task) {
    DateTime? wall(Object? v) {
      if (v is! String) {
        return null;
      }
      try {
        return parseWall(v);
      } on FormatException {
        return null;
      }
    }

    final start = wall(task['start_local']);
    final due = wall(task['due_local']);
    final allDay = task['is_all_day'] == true;
    final day = rowDateOf(start: start, due: due, isAllDay: allDay);
    if (day == null) {
      return null;
    }
    final range = rowRangeOf(start: start, due: due, isAllDay: allDay);
    if (range == null) {
      final time = rowTimeOf(start: start, due: due, isAllDay: allDay);
      return time == null
          ? _dayText(day)
          : '${_dayText(day)}, ${timeText(time)}';
    }
    const to = detailDateRangeSeparator;
    if (allDay) {
      return '${_dayText(range.start)}$to${_dayText(range.end)}';
    }
    final first = startOfDay(range.start);
    final last = startOfDay(range.end);
    final head = '${_dayText(first)}, ${timeText(range.start)}';
    return first == last
        ? '$head$to${timeText(range.end)}'
        : '$head$to${_dayText(last)}, ${timeText(range.end)}';
  }

  /// 날짜 줄의 날 하나.
  String _dayText(DateTime day) {
    final today = widget.session.timeZones.today;
    final text = dayLabelOf(day, today: today, texts: rowDateTexts);
    if (day == today || day == addDays(today, 1)) {
      return str.detailDateWithDay(text, day.month, day.day);
    }
    return isNextWeek(day, today: today)
        ? str.detailDateNextWeek(day.weekday, day.month, day.day)
        : text;
  }

  @override
  Widget build(BuildContext context) {
    final task = _task;
    // 시트·창이 닫히기 시작하면(뒤로가기·가림막·끌기·× 모두) 바로 저장한다. 정리(dispose)는 닫는 움직임이 끝난 뒤라 로컬 반영이
    // 그만큼 늦는다 (§5.2 Q108, sync-contract A1 「로컬 DB 우선」).
    return PopScope<Object?>(
      // 화면 기록이 둘 이상이면 뒤로가기·가림막이 한 단계씩 되돌아가고, 바닥에서만 닫힌다 (F5 6). 시트 끌기·← 의 직접 닫기는 이 검사를 거치지 않고 전체를 닫는다.
      // 오른쪽 패널은 경로가 아니라 목록 옆 단이라 뒤로가기를 여기서 받아야 한다(안 받으면 앱이 나간다): 한 단계 뒤로, 바닥이면 패널을 닫는다.
      // 같은 경로에 `PopScope` 를 더 두지 않는다(콜백이 모두 불린다).
      canPop: widget.frame != DetailFrame.panel && _trail.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          flushPending();
        } else if (_trail.isNotEmpty) {
          _popLevel();
        } else {
          widget.onClose();
        }
      },
      child: CallbackShortcuts(
        // 패널은 `DetailPanel` 이 키를 직접 듣는다. 입력 칸에 포커스가 있을 때 이 단축키까지 같이 불리면 Esc 한 번에 두 단계가 돌아간다.
        bindings: {
          if (widget.frame != DetailFrame.panel)
            const SingleActivator(LogicalKeyboardKey.escape): handleEscape,
        },
        child: Focus(
          includeSemantics: false,
          autofocus: widget.frame != DetailFrame.panel,
          child: Material(
            color: Colors.white,
            child: Semantics(
              label: str.a11yTaskDetail,
              container: true,
              explicitChildNodes: true,
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.handle != null) widget.handle!,
                      // 낮은 모양에서도 위젯 자리를 바꾸지 않고 숨긴다(자리가 바뀌면 치던 칸이 새로 만들어져 포커스를 잃는다).
                      Visibility(
                        visible: !(widget.compact && _tagOpen),
                        maintainState: true,
                        child: _toolbar(),
                      ),
                      // 패널은 옆의 목록 안내 줄이 보인다. 자리를 바꾸지 않게 위젯은 늘 둔다.
                      widget.frame == DetailFrame.panel
                          ? const SizedBox.shrink()
                          : _syncNoticeLine(_syncNotice),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            _followCaret(constraints.maxHeight);
                            // 태그 후보 카드는 본문 아래쪽, 입력 막대 바로 위에 겹쳐 뜬다 (캡처 `17`).
                            return Stack(
                              children: [
                                Positioned.fill(
                                  child: task == null
                                      ? const SizedBox.shrink()
                                      : _content(context, task),
                                ),
                                if (task != null && _tagOpen)
                                  Positioned(
                                    left: 16,
                                    top: 0,
                                    bottom: 8,
                                    // 자리가 낮으면 카드가 그 높이 안에서 스크롤한다(위가 잘려 첫 후보가 숨지 않게).
                                    child: Align(
                                      alignment: Alignment.bottomLeft,
                                      child: TagCandidateCard(
                                        store: widget.session.store,
                                        controller: _tagText,
                                        attached: _tagNames,
                                        onAttach: _attachTagFromCandidate,
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                      if (task != null)
                        Visibility(
                          visible: !widget.compact || _tagOpen,
                          maintainState: true,
                          child: _inputBar(task),
                        ),
                    ],
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: _toastLayer(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolbar() {
    // 시트에는 ← 가 없다. 하위로 들어가 있으면(화면 기록 둘 이상) 모든 틀에 `상세 뒤로` ← 가 생기고, 바닥에서는 `상세 닫기` 이다.
    final stacked = _trail.isNotEmpty;
    final showBack = widget.frame != DetailFrame.sheet || stacked;
    final back = stacked ? _popLevel : widget.onClose;
    return Padding(
      padding: EdgeInsets.fromLTRB(showBack ? 4 : 20, 4, 8, 4),
      child: Row(
        children: [
          if (showBack)
            Semantics(
              label: stacked ? str.a11yDetailBack : str.a11yDetailClose,
              button: true,
              onTap: back,
              excludeSemantics: true,
              child: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: back,
              ),
            ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: _listButton(showBack),
            ),
          ),
          if (_task != null && _task!['kind'] != 'note') _priorityButton(),
          if (_task != null) _moreButton(),
        ],
      ),
    );
  }

  // ── 목록 이동 (ITEM-152) ─────────────────────────────────────

  /// 도구 막대의 목록 이름 (눌러 이동 창, 접근성 이름 `목록 이동` + 값 = 지금 목록 이름).
  Widget _listButton(bool showBack) {
    final name = _listName;
    void open() => unawaited(_openMove());
    return Semantics(
      label: str.a11yMoveButton,
      value: name,
      button: true,
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: open,
        child: Padding(
          padding: EdgeInsets.fromLTRB(showBack ? 4 : 0, 8, 8, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF222222),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.unfold_more, size: 20, color: Color(0xFF8B8D96)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openMove() async {
    final task = _task;
    if (task == null || guardEdit()) {
      return;
    }
    final picked = await showMoveDialog(
      context,
      engine: widget.session.engine,
      store: widget.session.store,
      currentListId: task['list_id'] as String?,
      draftOf: widget.session.draft,
    );
    if (picked == null || !mounted) {
      return;
    }
    final result = await widget.session.engine.moveTaskToList(_boundId, picked);
    if (mounted && result == MoveResult.targetGone) {
      _showToast(str.saveFailedNotice);
    }
    if (!mounted || result != MoveResult.limitReached) {
      return;
    }
    final limit = await proTaskLimitOf(widget.session.store);
    if (mounted) {
      _showToast(
        limit == null ? str.saveFailedNotice : taskLimitRejectionText(limit),
      );
    }
  }

  // ── 우선순위 (ITEM-150) ───────────────────────────────────────

  Widget _priorityButton() {
    final current = priorityStep((_task?['priority'] as num?)?.toInt() ?? 0);
    return Builder(
      builder: (buttonContext) {
        void open() => unawaited(
          showAnchoredMenu(buttonContext, [
            for (final entry in str.priorityGroupNames.entries)
              DetailMenuEntry(
                id: '${entry.key}',
                label: entry.value,
                // 「없음」은 빈 깃발 (캡처 `16`).
                icon: entry.key == 0 ? Icons.outlined_flag : Icons.flag,
                iconColor: entry.key == 0
                    ? popupTextColor
                    : priorityColorOf(entry.key),
                semanticLabel: str.a11yPriorityChoice(entry.key),
                selected: entry.key == current,
                onSelected: () => unawaited(_setPriority(entry.key)),
              ),
          ]),
        );
        return Semantics(
          label: str.a11yPriority,
          value: str.priorityGroupNames[current],
          button: true,
          onTap: open,
          excludeSemantics: true,
          child: IconButton(
            icon: Icon(Icons.flag, color: priorityColorOf(current)),
            onPressed: open,
          ),
        );
      },
    );
  }

  Future<void> _setPriority(int step) async {
    if (guardEdit()) {
      return;
    }
    await widget.session.engine.setTaskPriority(_boundId, step);
  }

  // ── 고정 (ITEM-153) ───────────────────────────────────────────

  Future<void> _togglePin() async {
    final task = _task;
    if (task == null || guardEdit()) {
      return;
    }
    final engine = widget.session.engine;
    if (task['pinned_at'] == null) {
      await engine.pinTask(_boundId);
      if (mounted) {
        _showToast(str.pinnedToast);
      }
    } else {
      await engine.unpinTask(_boundId);
      if (mounted) {
        _showToast(str.unpinnedToast);
      }
    }
  }

  // ── 태그 (ITEM-151) ───────────────────────────────────────────

  List<String> get _tagNames => [
    for (final t in (_task?['tags'] as List? ?? const []))
      if (t is String) t,
  ];

  /// 태그 칸의 Enter·후보 누름. 저장을 기다리지 않고 칸을 비워, 그사이 친 글이 남게 한다 (Q256). 편집이 막혀 있으면 글을 그대로 둔다.
  void _attachTagFromInput(String name) {
    if (guardEdit()) {
      return;
    }
    final typed = _tagText.text;
    _tagReturned.reset();
    _tagText.clear();
    _tagFocus.requestFocus();
    final id = _boundId;
    final session = widget.session;
    final slot = _tagDraft;
    final previous = _tagWrites;
    _tagWrites = () async {
      await previous;
      try {
        if (await session.engine.attachTag(id, name) != null) {
          return;
        }
      } on Object {
        if (mounted && _boundId == id) {
          _showToast(str.saveFailedNotice);
        }
      }
      _giveBackTag(id, typed, slot);
    }();
  }

  /// 후보를 눌러 붙인다. 웹(접근성 켠 모드)은 누른 후보가 브라우저 포커스를 가져가므로 `returnFocusToTextField` 로 돌려준다.
  void _attachTagFromCandidate(String name) {
    _attachTagFromInput(name);
    _tagFocusTimer?.cancel();
    _tagFocusTimer = returnFocusToTextField(
      focusNode: _tagFocus,
      controller: _tagText,
      cursor: -1, // 끝
    );
  }

  /// 붙이지 못한 글 [typed] 를 그 뒤에 친 글 앞에 돌려놓는다. 칸이 닫혔거나 다른 할 일을 보고 있으면 맡겨 두었다가 다시 열 때 보인다.
  void _giveBackTag(String id, String typed, DraftSlot slot) {
    if (mounted && _boundId == id && _tagOpen) {
      final text = _tagReturned.merge(typed, _tagText.text);
      _tagText.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    } else {
      slot.keep(_tagReturned.merge(typed, slot.take() ?? ''));
    }
  }

  /// 태그 칸을 열면 커서가 그 칸으로 간다 (캡처 `17`). 상세의 다른 `Focus` 가 이미 포커스를 가지고 있어 칸의 `autofocus` 는 듣지 않으므로,
  /// 칸이 그려진 다음에 직접 옮긴다. 웹(접근성 켠 모드)은 누른 단추가 브라우저 포커스를 가져가므로 `returnFocusToTextField` 를 쓴다.
  void _toggleTagInput() {
    _tagFocusTimer?.cancel();
    setState(() {
      _tagOpen = !_tagOpen;
      _tagText.clear();
    });
    if (!_tagOpen) {
      return;
    }
    // 세션이 끊길 때 맡긴 글.
    _tagText.text = _tagDraft.take() ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _tagOpen) {
        _tagFocusTimer = returnFocusToTextField(
          focusNode: _tagFocus,
          controller: _tagText,
          cursor: -1, // 끝
        );
      }
    });
  }

  Future<void> _openTagDialog() async {
    if (_task == null || guardEdit()) {
      return;
    }
    final before = _tagNames;
    final picked = await showTagDialog(
      context,
      store: widget.session.store,
      attached: before,
      draft: widget.session.draft('tag-dialog:$_boundId'),
      addedDraft: widget.session.draft('tag-dialog-added:$_boundId'),
    );
    if (picked == null || !mounted) {
      return;
    }
    final engine = widget.session.engine;
    for (final name in before) {
      if (!picked.any((p) => tagKey(p) == tagKey(name))) {
        await engine.detachTag(_boundId, name);
      }
    }
    for (final name in picked) {
      if (!before.any((b) => tagKey(b) == tagKey(name))) {
        await engine.attachTag(_boundId, name);
      }
    }
  }

  // ── ⋮ 메뉴 (줄을 목록으로 그린다, 4B-2 가 줄을 더한다) ───────────────

  List<DetailMenuEntry> _menuEntries() {
    final task = _task;
    if (task == null) {
      return const [];
    }
    final kind = task['kind'];
    final pinned = task['pinned_at'] != null;
    return [
      DetailMenuEntry(
        id: 'pin',
        label: pinned ? str.detailMenuUnpin : str.detailMenuPin,
        icon: Icons.vertical_align_top,
        iconColor: popupPinIconColor,
        tile: true,
        onSelected: () => unawaited(_togglePin()),
      ),
      ...detailStatusEntries(
        onAbandon: kind != 'note' && task['status'] == 'open'
            ? () => unawaited(_abandon())
            : null,
        onDelete: () => unawaited(_deleteFromMenu()),
      ),
      // 원본 순서(캡처 `19`): 하위 할일 추가 → 부모 작업 연결 → 노트로 변환 → 태그. 노트에는 앞 두 줄이 없다 (Q120 (2)).
      if (kind != 'note')
        DetailMenuEntry(
          id: 'subtask-add',
          label: str.menuSubtaskAdd,
          icon: Icons.subdirectory_arrow_right,
          onSelected: () => unawaited(_addSubtask()),
        ),
      if (kind != 'note')
        DetailMenuEntry(
          id: 'parent-link',
          label: str.menuParentLink,
          icon: Icons.link,
          onSelected: () => unawaited(_openParentLink()),
        ),
      // 체크리스트 모드에는 「노트로 변환」이 없다 (항목이 있는 노트는 spec 에 없다, Q113).
      if (kind == 'text')
        DetailMenuEntry(
          id: 'to-note',
          label: str.menuConvertToNote,
          icon: Icons.sticky_note_2_outlined,
          onSelected: () => unawaited(_convertKind(toNote: true)),
        ),
      if (kind == 'note')
        DetailMenuEntry(
          id: 'to-task',
          label: str.menuConvertToTask,
          icon: Icons.check_box_outlined,
          onSelected: () => unawaited(_convertKind(toNote: false)),
        ),
      // 「첨부」 (캡처 `19`: 노트로 변환과 태그 사이). 노트에도 있다 `[임시, Q129]`. 누르면 시트가 닫히고 판정 → 가운데 창 (캡처 `28`, Q134).
      if (kind != 'note' || attachmentAllowedOnNotes)
        DetailMenuEntry(
          id: 'attach',
          label: str.menuAttach,
          icon: Icons.attach_file,
          onSelected: () => unawaited(_startAttach(fromMenu: true)),
        ),
      DetailMenuEntry(
        id: 'tag',
        label: str.menuTag,
        icon: Icons.sell_outlined,
        onSelected: () => unawaited(_openTagDialog()),
      ),
      // 맨 아래 별도 카드 「더 보기」 (캡처 `19`): 고르면 ⋮ 시트가 닫힌 뒤 안쪽 시트가 열린다 (갈아 끼움, V16).
      DetailMenuEntry(
        id: 'more',
        label: str.menuMore,
        icon: Icons.chevron_right,
        separateCard: true,
        onSelected: () => unawaited(_openMoreInner()),
      ),
    ];
  }

  /// 「더 보기」 안쪽 시트 (캡처 `19b`): 지금 동작하는 「저장 후 추가」 한 줄만 둔다. 코멘트·위치·링크 복사·복사·템플릿으로 저장은 그 기능이 생길 때 같은 자리에 더한다.
  Future<void> _openMoreInner() async {
    if (!mounted) {
      return;
    }
    await showDetailMoreInnerSheet(context, [
      DetailMenuEntry(
        id: 'save-and-add',
        label: str.menuSaveAndAdd,
        icon: Icons.add_task,
        onSelected: () => unawaited(_saveAndNew()),
      ),
    ]);
  }

  // ── 하위 할 일 추가 (F5, §5.5) ─────────────────────────────────

  /// 「하위 할일 추가」(⋮ 줄·하위 할 일 칸의 「+ 하위 할일 추가」 줄): 조상 수 검사(4 이면 막고 안내) → 지금 할 일 저장(정리 판정은 하지 않는다) →
  /// 「빠른 추가 바」가 켜져 있으면 빠른 추가 팝업(결과 모드, 초기값 = 부모의 목록·부모는 지금 할 일·노트 아님), 꺼져 있으면 빈 하위 행을 만들어 새 상세로 간다.
  /// 팝업에서 Enter 는 창을 열어 두고, 보내기 단추는 저장한 뒤 창을 닫는다. 둘 다 이 상세에 남는다 (§5.5, Q248).
  Future<void> _addSubtask() async {
    final task = _task;
    if (task == null || task['kind'] == 'note' || guardEdit()) {
      return;
    }
    final parentId = _boundId;
    final listId = '${task['list_id']}';
    final session = widget.session;
    final rows = await session.store.allRows('tasks');
    final parentOf = {
      for (final r in rows) r['id']! as String: r['parent_id'] as String?,
    };
    final route = subtaskAddRoute(
      ancestors: ancestorCount(parentId, (id) => parentOf[id]),
      barEnabled: widget.quickAddBarEnabled,
    );
    if (!mounted || _boundId != parentId) {
      return;
    }
    if (route == SubtaskAddRoute.blocked) {
      _showToast(str.subtaskBlockedNotice);
      return;
    }
    await _flushSave(); // 지금 할 일은 이미 행으로 있다: 예약된 저장만 먼저 (C9, §5.5 3)
    if (!mounted || _boundId != parentId) {
      return;
    }
    if (route == SubtaskAddRoute.newDetail) {
      final order = nextChildOrder([
        for (final c in _children) c['sort_order'] as num?,
      ]);
      try {
        final id = await session.engine.createTask(
          '',
          listId: listId,
          parentId: parentId,
          sortOrder: order,
          revertOnReject: true,
        );
        if (id != null && mounted && _boundId == parentId) {
          _enterChild(id, createdHere: true);
        }
      } on Object {
        if (mounted) {
          _showToast(str.saveFailedNotice);
        }
      }
      return;
    }
    final date = quickAddDate(session, startDay: () => null);
    // 커서가 있는 글 칸은 창이 닫힐 때 커서를 돌려받는다: 그대로 두면 닫힌 뒤 친 글이 부모의 제목·본문에 붙는다 (§5.5, Q248).
    // 닫힌 뒤에 푸는 것은 돌려주는 것보다 늦지 않아 열기 전에 푼다.
    final focus = FocusManager.instance.primaryFocus;
    if (focus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
      focus!.unfocus();
    }
    await showQuickAdd(
      context,
      wide: isWideLayout(MediaQuery.sizeOf(context).width),
      store: session.store,
      drafts: session.quickAddDrafts,
      draftKey: QuickAddDraftKey.subtask,
      resultMode: true,
      date: date,
      origin: (parentId: parentId, title: (_task?['title'] as String?) ?? ''),
      notice: _toast,
      onSubmit: (text, schedule, taskId) async {
        final here = mounted && _boundId == parentId;
        if (here && guardEdit()) {
          return null; // 창을 연 뒤 편집이 막혔다. 글은 칸에 남는다
        }
        // Enter 로 이어 만드는 것은 저장이 끝나기를 기다리지 않는다: 부른 순간에 순서값을 정한다.
        final childOrder = nextChildOrder([
          if (here)
            for (final c in _children) c['sort_order'] as num?,
          _childOrderGiven[parentId],
        ]);
        _childOrderGiven[parentId] = childOrder;
        try {
          return await createFromQuickAdd(
            session,
            text,
            initial: QuickAddInitial(listId: listId),
            parentId: parentId,
            sortOrder: childOrder,
            schedule: schedule,
            taskId: taskId,
          );
        } on Object {
          if (mounted) {
            _showToast(str.saveFailedNotice);
          }
          return null; // 입력한 글은 지우지 않는다
        }
      },
    );
  }

  /// 「부모 작업 연결」 (F5 7, H-j·H-s): 후보를 고르는 화면을 연다. 연결은 그 화면의 ✓ 가 한다 (먼저 이 할 일의 예약된 저장 → 깊이 검사 → 목록 옮김 → `parent_id`).
  /// 연결이 끝나면 이 상세는 그대로 남고, 하위 할 일 칸·목록 이름은 로컬 DB 를 따라 바뀐다.
  Future<void> _openParentLink() async {
    final task = _task;
    if (task == null || task['kind'] == 'note' || guardEdit()) {
      return;
    }
    await showParentLinkScreen(
      context,
      session: widget.session,
      selfId: _boundId,
      flushSave: _flushSave,
    );
  }

  /// 하위 줄을 눌러 그 할 일로 들어간다 (H-l): 지금 할 일의 예약된 저장을 먼저 실행하고(C9) 화면 기록에 쌓는다.
  Future<void> _openChild(String childId) async {
    final parentId = _boundId;
    await _flushSave();
    if (!mounted ||
        _boundId != parentId ||
        widget.session.actions.isPendingDelete(childId, (_) => null)) {
      return;
    }
    _enterChild(childId);
  }

  // ── 저장 후 새로 만들기 (F4, §5.3) ─────────────────────────────

  /// 한도 검사 → 지금 할 일 저장 → 이전 할 일의 목록·모드로 새 빈 행을 **바로 뒤**에 만들기 → 상세를 새 할 일로 갈아 끼우고 제목 칸에 포커스.
  /// 이전 할 일이 이 상세에서 만든 빈 행이면 갈아 끼울 때 정리된다 ([_unbind]). 한도에 닿으면 새 할 일을 만들지 않고 안내만 띄우며 지금 상세와 자동 저장은 그대로다 (H-m, Q118).
  Future<void> _saveAndNew() async {
    if (_task == null || guardEdit()) {
      return;
    }
    final engine = widget.session.engine;
    final previousId = _boundId;
    await _flushSave(); // §5.3 2: 지금 할 일의 예약된 저장이 먼저 (C9)
    if (!mounted || _boundId != previousId) {
      return;
    }
    final SaveAndNewResult result;
    try {
      result = await engine.createTaskAfter(
        previousId,
        openedFromAllView: widget.openedFromAllView,
      );
    } on Object {
      if (mounted) {
        _showToast(str.saveFailedNotice);
      }
      return;
    }
    if (!mounted || _boundId != previousId) {
      // 새 행을 만드는 동안 이 상세가 닫혔다(열자마자 닫기, V17): 새 행은 아직 어떤 상세에도 열린 적이 없고 비어 있으므로 바로 정리한다.
      // 대기열에서 넣기 뒤에 정리가 나간다 (넣기 → 정리 순서).
      if (result.outcome == SaveAndNewOutcome.created) {
        unawaited(engine.purgeEmptyTask(result.taskId!));
      }
      return;
    }
    switch (result.outcome) {
      case SaveAndNewOutcome.created:
        _switchTo(result.taskId!);
      case SaveAndNewOutcome.limitReached:
        final limit = await proTaskLimitOf(widget.session.store);
        if (mounted) {
          _showToast(
            limit == null
                ? str.saveFailedNotice
                : taskLimitRejectionText(limit),
          );
        }
      case SaveAndNewOutcome.notAllowed:
        break;
    }
  }

  /// 이 상세를 [id] 의 할 일로 갈아 끼운다 (새로 만든 행으로): 이전 할 일은 상세에서 빠지므로 저장 → 정리 판정을 거친다.
  /// 화면 기록이 둘 이상이면 맨 위 할 일만 바뀐다 (아래 기록은 그대로, `상세 뒤로` 는 이전 할 일로 간다).
  void _switchTo(String id) {
    unawaited(_unbind());
    _newHere.add(id);
    setState(() => _bind(id, focusTitle: true));
  }

  Widget _moreButton() {
    return Builder(
      builder: (buttonContext) {
        void open() =>
            unawaited(showDetailMoreSheet(buttonContext, _menuEntries()));
        return Semantics(
          label: str.a11yDetailMore,
          button: true,
          onTap: open,
          excludeSemantics: true,
          child: IconButton(icon: const Icon(Icons.more_vert), onPressed: open),
        );
      },
    );
  }

  /// 노트 ↔ 작업 변환. 확인 대화상자 없음 (문구가 주어지지 않았다, Q8).
  Future<void> _convertKind({required bool toNote}) async {
    if (guardEdit()) {
      return;
    }
    final done = await widget.session.engine.convertKind(
      _boundId,
      toNote: toNote,
    );
    if (!mounted) {
      return;
    }
    if (done) {
      _showToast(toNote ? str.convertedToNote : str.convertedToTask);
    } else if (toNote) {
      _showToast(str.convertBlockedByChildren);
    }
  }

  // ── 입력 막대: 모드 전환 (노트는 없다, Q8 의 진입점은 ⋮) ─────────────

  Widget _inputBar(JsonRow task) {
    final kind = task['kind'];
    final tagToggle = Semantics(
      label: str.a11yTagInput,
      button: true,
      onTap: _toggleTagInput,
      excludeSemantics: true,
      child: _barButton(
        IconButton(
          icon: Icon(
            Icons.sell_outlined,
            color: _tagOpen ? appPrimaryColor : null,
          ),
          onPressed: _toggleTagInput,
        ),
      ),
    );
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFEDEEF1))),
      ),
      padding: const EdgeInsets.only(left: detailBarLeftPadding, right: 12),
      child: Row(
        children: [
          // 태그를 넣는 동안에는 막대 자리가 입력 칸이 된다 (캡처 `17`). 오른쪽 끝 태그 단추로 닫는다.
          if (_tagOpen) ...[
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: TagInputField(
                  controller: _tagText,
                  focusNode: _tagFocus,
                  onAttach: _attachTagFromInput,
                ),
              ),
            ),
            tagToggle,
          ] else ...[
            tagToggle,
            if (kind == 'text' || kind == 'checklist')
              Semantics(
                label: kind == 'text' ? str.a11yToChecklist : str.a11yToText,
                button: true,
                onTap: () => unawaited(_toggleMode()),
                excludeSemantics: true,
                child: _barButton(
                  IconButton(
                    icon: Icon(
                      kind == 'text' ? Icons.checklist_rtl : Icons.notes,
                    ),
                    onPressed: () => unawaited(_toggleMode()),
                  ),
                ),
              ),
            // 📎 는 셋째 자리 (캡처 `14b`·`23`). 노트에도 있다 `[임시, Q129]`.
            if (kind != 'note' || attachmentAllowedOnNotes)
              Semantics(
                label: str.a11yAttachAdd,
                button: true,
                onTap: () => unawaited(_startAttach()),
                excludeSemantics: true,
                child: _barButton(
                  IconButton(
                    // 첨부 카드는 누름 상자가 아니라 이 아이콘의 보이는 그림에서 잰다.
                    icon: Icon(Icons.attach_file, key: _attachKey),
                    onPressed: () => unawaited(_startAttach()),
                  ),
                ),
              ),
            // 노트에는 날짜 줄이 없어 ⏰ 가 달력 시트를 연다 (캡처 `15b`: 첨부 뒤, A50 [추정]).
            if (kind == 'note')
              Semantics(
                label: str.a11yNoteReminder,
                button: true,
                onTap: () => unawaited(_openDate()),
                excludeSemantics: true,
                child: _barButton(
                  IconButton(
                    icon: const Icon(Icons.alarm),
                    onPressed: () => unawaited(_openDate()),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// 입력 막대의 단추 하나: 플랫폼과 상관없이 같은 크기라 그림 자리가 원본(캡처 `14b`·`23`)과 같다.
  Widget _barButton(Widget button) => SizedBox(
    width: detailBarButtonWidth,
    height: detailBarButtonHeight,
    child: button,
  );

  // ── 모드 전환 (§5.4: 본문 반영 → 모드 변경 → 화면 모드 변경, Q106) ──────

  Future<void> _flushSave() async {
    _autosave.flushNow();
    await _lastSave;
  }

  Future<void> _toggleMode() async {
    final task = _task;
    if (task == null || guardEdit()) {
      return;
    }
    final engine = widget.session.engine;
    if (task['kind'] == 'checklist') {
      // 치던 항목이 본문에 들어가게 먼저 저장한다 (S18). 새 항목이 한도에 걸리면 글이 칸에 남게 바꾸지 않는다.
      final id = _boundId;
      if (await _flushItems() && mounted && _boundId == id) {
        // 치던 본문이 먼저 저장돼야 항목이 그 뒤에 붙는다. 전환이 바꾼 본문은 화면이 받는다.
        await _flushSave();
        if (mounted && _boundId == id) {
          _texts.content.typed = false;
          await engine.switchToText(id); // 확인 없이 바로
        }
      }
      return;
    }
    if (task['kind'] != 'text') {
      return;
    }
    // 마크다운 표지가 있으면 가장 먼저 확인한다. 취소하면 아무것도 바뀌지 않는다.
    if (hasMarkdownMarkers(_body.text) && !await showMarkdownConfirm(context)) {
      return;
    }
    if (!mounted) {
      return;
    }
    await _flushSave(); // 본문 반영이 먼저
    _texts.content.typed = false;
    final result = await engine.switchToChecklist(_boundId);
    if (mounted && result == ModeSwitchResult.limitReached) {
      _showToast(await _checklistLimitText());
    }
  }

  Future<String> _checklistLimitText() async {
    final limit = await proChecklistLimitOf(widget.session.store);
    return limit == null
        ? str.saveFailedNotice
        : checklistLimitRejectionText(limit);
  }

  // ── 체크리스트 항목 ────────────────────────────────────────────

  /// 보일 순서의 항목: 체크한 항목은 아래로 (저장 순서는 그대로). 되돌린 직후 420ms 는 이전 순서를 붙잡는다.
  List<JsonRow> _displayItems() {
    final order = checklistDisplayOrder([
      for (final item in _items) item['is_checked'] == true,
    ]);
    final sorted = [for (final i in order) _items[i]];
    final frozen = _frozen;
    if (frozen == null) {
      return sorted;
    }
    final byId = {for (final item in _items) item['id']! as String: item};
    return [
      for (final id in frozen.order)
        if (byId[id] != null) byId[id]!,
      for (final item in sorted)
        if (!frozen.order.contains(item['id'])) item,
    ];
  }

  Future<void> _toggleItem(String id, bool checked) async {
    if (guardEdit()) {
      return;
    }
    if (!checked) {
      _freezeDisplay();
    }
    try {
      final result = await widget.session.engine.setChecklistItemChecked(
        id,
        checked: checked,
      );
      if (result.completionBlocked && mounted) {
        _showToast(str.repeatCompleteBlockedNotice);
      }
    } on Object {
      if (mounted) {
        _showToast(str.saveFailedNotice);
      }
    }
  }

  /// 항목을 되돌리면 부모를 먼저 되돌리고 420ms 뒤에 목록·진행률을 갱신한다 (§5.11.5, `checklistUncheckRefreshDelay`).
  void _freezeDisplay() {
    final task = _task;
    if (task == null) {
      return;
    }
    _holdTimer?.cancel();
    setState(
      () => _frozen = (
        order: [for (final item in _displayItems()) item['id']! as String],
        task: task,
      ),
    );
    _holdTimer = widget.session.scheduler.after(
      checklistUncheckRefreshDelay,
      () {
        if (mounted) {
          setState(() => _frozen = null);
        }
      },
    );
  }

  /// 「항목 추가」 줄의 Enter. 상세를 떠나는 길이 기다리도록 항목 쓰기의 순서에 잇는다.
  Future<bool> _addItem(String title) {
    final drafts = _drafts;
    if (guardEdit()) {
      // 칸에 돌려놓아 닫을 때 보관하게
      drafts.replaceAdd(drafts.returned.merge(title, drafts.add));
      return Future<bool>.value(false);
    }
    final taskId = _boundId;
    final addId = _takeAddId(taskId, drafts, title);
    final flushes = drafts.flushes;
    final previous = _itemWrites;
    final done = () async {
      await previous;
      return _sendAdd(
        taskId,
        drafts,
        title,
        addId,
        blocked: false,
        enterFlushes: flushes,
      );
    }();
    _itemWrites = done;
    return done;
  }

  /// 항목 칸에서 Enter 를 치거나 벗어났다. 편집이 막혔으면 저장하지 않고 친 글을 보관한다 (00 §8.3): 글은 이미 칸에서
  /// 꺼냈으므로 여기서 버리면 닫을 때도 남지 않는다.
  void _renameItem(String id, String title, String seen) {
    final drafts = _drafts;
    final taskId = _boundId;
    final blocked = guardEdit();
    final engine = widget.session.engine;
    final previous = _itemWrites;
    // 상세를 떠나는 길·세션 끝이 기다리게 항목 쓰기의 순서에 잇는다.
    _itemWrites = () async {
      await previous;
      try {
        await (blocked
            ? engine.keepTypedItem(taskId, title, itemId: id)
            : engine.renameChecklistItem(
                id,
                title,
                seen: seen,
                autosave: true,
              ));
        drafts.journal?.saved(itemSlot(id), title);
      } on Object {
        await _returnTitle(taskId, drafts, id, title, seen);
      }
    }();
  }

  Widget _content(BuildContext context, JsonRow task) {
    final isNote = task['kind'] == 'note';
    final isChecklist = task['kind'] == 'checklist';
    final tags = [
      for (final t in (task['tags'] as List? ?? const []))
        if (t is String) t,
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isNote) _dateRow(_frozen?.task ?? task, isChecklist),
          const SizedBox(height: 16),
          LabeledTextField(
            label: str.a11yDetailTitle,
            hint: str.detailTitleHint,
            controller: _title,
            focusNode: _titleFocus,
            onChanged: _onTitleEdited,
            onSubmitted: (_) => _bodyFocus.requestFocus(),
            inputFormatters: [
              FilteringTextInputFormatter.singleLineFormatter,
              _blockingFormatter,
            ],
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: const Color(0xFF222222),
            ),
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          LabeledTextField(
            label: str.a11yDetailBody,
            hint: str.detailBodyHint,
            controller: _body,
            focusNode: _bodyFocus,
            onChanged: _onBodyEdited,
            inputFormatters: [_blockingFormatter],
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontSize: 16,
              color: const Color(0xFF222222),
            ),
            minLines: 2,
          ),
          if (isChecklist) ...[
            const SizedBox(height: 12),
            ChecklistSection(
              key: ValueKey('checklist-$_boundId'),
              drafts: _drafts,
              items: _displayItems(),
              onToggle: (id, checked) => unawaited(_toggleItem(id, checked)),
              onRename: _renameItem,
              onAdd: _addItem,
              formatter: _blockingFormatter,
            ),
          ],
          // 첨부 칸: 체크리스트·본문 아래, 태그 줄 바로 위 (캡처 `24` 의 위치, `[추정]`). 줄이 하나도 없으면 그리지 않는다.
          if (_attachmentLines().isNotEmpty) ...[
            const SizedBox(height: 16),
            AttachmentSection(
              lines: _attachmentLines(),
              onOpen: (id) => unawaited(_openAttachment(id)),
              onPrefetch: (id) =>
                  unawaited(widget.session.engine.signedAttachmentUri(id)),
            ),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final tag in tags) _tagChip(tag)],
            ),
          ],
          // 하위 할 일 칸 (노트에는 없다, Q120 (2)): 하위가 없어도 칸과 「+ 하위 할일 추가」 줄이 보인다.
          if (!isNote) ...[const SizedBox(height: 16), _childrenCard()],
        ],
      ),
    );
  }

  // ── 첨부 (spec §5.8, ITEM-154·155, 4B-3) ─────────────────────────────

  List<AttachmentLine> _attachmentLines() => attachmentLines(
    taskId: _boundId,
    rows: [
      for (final row in _attachRows)
        if (!widget.session.engine.isDiscardedAttachment(row.id)) row,
    ],
    uploading: [
      for (final item in _uploading)
        if (item.taskId == _boundId) item.mark,
    ],
  );

  /// 「첨부」(⋮ 줄, [fromMenu])·📎: 편집 막힘 → **오프라인·한도 판정(카드·창·파일 선택 창보다 먼저, 캡처 `27`)** →
  /// 갈래 고르기(📎 는 단추 위 카드 `23`, ⋮ 는 가운데 창 `28`) → 고르기 → 올리기. 막히면 안내만 띄우고 아무것도 열지 않는다.
  Future<void> _startAttach({bool fromMenu = false}) async {
    if (_task == null || guardEdit()) {
      return;
    }
    final engine = widget.session.engine;
    final taskId = _boundId;
    final block = await engine.attachBlock(taskId);
    if (!mounted || taskId != _boundId) {
      return;
    }
    if (block != null) {
      _showToast(_attachNoticeText(block));
      return;
    }
    final PickKind? kind;
    if (!attachmentEntryShowsKindCard) {
      kind = PickKind.any;
    } else if (fromMenu) {
      kind = await showAttachDialog(context);
    } else {
      kind = await _showAttachCard();
    }
    if (kind == null || !mounted || taskId != _boundId) {
      return;
    }
    final picker = widget.session.filePicker;
    if (picker == null) {
      _showToast(str.attachReadFailedNotice);
      return;
    }
    final result = await engine.attachFile(taskId, picker, kind);
    if (!mounted) {
      return;
    }
    final text = _attachNoticeText(result);
    if (text.isNotEmpty) {
      _showToast(text);
    }
  }

  /// 첨부 카드 (캡처 `23`): 📎 **위**에 두 줄 「사진 선택」·「파일」. 고른 갈래를 돌려주고 밖을 누르거나 Esc 면 null (아무 일 없음).
  Future<PickKind?> _showAttachCard() async {
    final anchor = _attachKey.currentContext;
    if (anchor == null || !anchor.mounted) {
      return null;
    }
    PickKind? picked;
    await showAnchoredMenu(
      anchor,
      [
        DetailMenuEntry(
          id: 'attach-image',
          label: str.attachCardPhoto,
          icon: Icons.image_outlined,
          onSelected: () => picked = PickKind.image,
        ),
        DetailMenuEntry(
          id: 'attach-file',
          label: str.attachCardFile,
          icon: Icons.folder_outlined,
          onSelected: () => picked = PickKind.any,
        ),
      ],
      placement: const AnchoredMenuPlacement(
        width: attachCardWidth,
        rowHeight: attachCardRowHeight,
        gap: attachCardGap,
        glyph: Rect.fromLTRB(
          attachGlyphLeftFraction,
          attachGlyphTopFraction,
          attachGlyphRightFraction,
          attachGlyphBottomFraction,
        ),
        leftFromGlyphCenter: attachCardLeftFromGlyphCenter,
        verticalPadding: attachCardVerticalPadding,
      ),
    );
    return picked;
  }

  /// 판정·올리기 결과의 안내 글자. 올렸거나 취소했으면 빈 글자(안내 없음).
  String _attachNoticeText(AttachResult result) {
    return switch (result.outcome) {
      AttachOutcome.uploaded || AttachOutcome.cancelled => '',
      AttachOutcome.offline => str.attachOfflineNotice,
      AttachOutcome.perTaskLimit => attachmentPerTaskLimitText,
      AttachOutcome.dailyLimit =>
        result.dailyLimit == null
            ? str.attachFailedNotice
            : attachmentDailyLimitText(remaining: 0, limit: result.dailyLimit!),
      AttachOutcome.tooLarge =>
        result.maxBytes == null
            ? str.attachFailedNotice
            : str.attachTooLargeNotice(
                result.maxBytes! ~/ (bytesPerKiB * bytesPerKiB),
              ),
      AttachOutcome.readFailed => str.attachReadFailedNotice,
      AttachOutcome.failed || AttachOutcome.notFound => str.attachFailedNotice,
    };
  }

  /// 첨부 줄을 눌러 연다: 서명 주소(미리 받은 것이 있으면 곧바로)를 외부 앱·새 탭으로 연다. 못 열면 안내하고 앱은 그대로다 (A25).
  Future<void> _openAttachment(String id) async {
    final opener = widget.session.linkOpener;
    var opened = false;
    if (opener != null) {
      try {
        opened = await widget.session.engine.openAttachment(id, opener);
      } on Object {
        opened = false;
      }
    }
    if (!opened && mounted) {
      _showToast(str.attachOpenFailedNotice);
    }
  }

  /// 날짜 줄의 둘째 줄: 「매일,5회 후」. 반복이 아니거나 날짜를 읽지 못하면 null. 날짜로 끝나는 반복의 종료일은 원본에서 못 봐
  /// 반복 글만 보인다.
  String? _repeatText(JsonRow task) {
    final columns = ScheduleColumns.fromRow(task);
    final rule = columns.repeatRule;
    final start = columns.date.start;
    if (columns.unreadable || start == null || rule == null) {
      return null;
    }
    if (RepeatRule.tryParse(rule)?.isNone ?? true) {
      return null;
    }
    return detailRepeatText(
      rule,
      columns.storedBasis,
      start: start,
      today: widget.session.timeZones.today,
    );
  }

  bool _showsAlarm(JsonRow task) => detailReminderMarkNeedsUpcoming
      ? rowHasUpcomingReminder(
          task,
          now: widget.session.clock.now(),
          deviceZone: widget.session.timeZones.zones.deviceZone,
        )
      : (task['reminders'] as List?)?.isNotEmpty ?? false;

  Widget _dateRow(JsonRow task, bool isChecklist) {
    final date = _dateText(task);
    final repeat = date == null ? null : _repeatText(task);
    final done = task['status'] != 'open';
    final blocked = !done && '${task['repeat_rule'] ?? ''}'.isNotEmpty;
    final percent = (task['progress'] as num?)?.toInt() ?? 0;
    final priority = (task['priority'] as num?)?.toInt() ?? 0;
    return Row(
      children: [
        if (isChecklist)
          const ExcludeSemantics(
            child: Padding(
              padding: EdgeInsets.only(right: 12),
              child: Icon(
                Icons.checklist_rtl,
                size: 26,
                color: Color(0xFFABADAD),
              ),
            ),
          )
        else
          TaskCheckBox(
            title: '${task['title'] ?? ''}',
            color: priorityColorOf(priority),
            checked: done,
            label: done ? str.a11yDetailUncomplete : str.a11yDetailComplete,
            faded: blocked,
            onTap: blocked ? _blockedComplete : () => unawaited(_toggleDone()),
          ),
        Expanded(
          child: Semantics(
            container: true,
            button: true,
            label: date == null
                ? str.detailDatePlaceholder
                : str.a11yDetailDate([date, ?repeat].join(' ')),
            onTap: () => unawaited(_openDate()),
            excludeSemantics: true,
            child: InkWell(
              onTap: () => unawaited(_openDate()),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            date ?? str.detailDatePlaceholder,
                            style: TextStyle(
                              fontSize: 17,
                              color: date == null
                                  ? const Color(inputHintColor)
                                  : appPrimaryColor,
                            ),
                          ),
                        ),
                        // 앞으로 울릴 알림이 있으면 날짜 뒤에 ⏰ (캡처 `45`).
                        if (date != null && _showsAlarm(task))
                          const Padding(
                            key: Key('detail-alarm'),
                            padding: EdgeInsets.only(left: 6),
                            child: LineIcon(
                              LineGlyph.alarm,
                              size: 16,
                              color: appPrimaryColor,
                            ),
                          ),
                      ],
                    ),
                    if (repeat != null)
                      Row(
                        key: const Key('detail-repeat-line'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              repeat,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF8B8D96),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const LineIcon(
                            LineGlyph.repeat,
                            size: 13,
                            color: Color(0xFF8B8D96),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (isChecklist)
          Semantics(
            container: true,
            label: str.a11yDetailProgress(percent),
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    value: percent / 100,
                    strokeWidth: 3,
                    backgroundColor: const Color(0xFFE3E4E8),
                    color: const Color(0xFF8B8D96),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$percent%',
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF8B8D96),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _tagChip(String name) => Semantics(
    label: str.a11yTagChip(name),
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFD3CFFC),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        name,
        style: const TextStyle(fontSize: 15, color: Color(0xFF222222)),
      ),
    ),
  );

  /// 하위 할 일 칸에 보일 줄: 삭제 대기 중인 것은 뺀다 (00 §8.5). [_children] 은 새 하위의 순서값을 정하므로 그대로 둔다.
  Iterable<JsonRow> get _shownChildren {
    final hidden = widget.session.actions.hiddenAmong(_allTasks);
    return _children.where((c) => !hidden.contains(c['id']));
  }

  /// 하위 할 일 칸 (캡처 `14`): 연한 파랑 카드 안에 하위 줄들(체크 모양 + 제목)과 맨 아래 「+ 하위 할일 추가」 줄.
  /// 하위 줄은 체크 모양을 포함해 줄 전체가 `하위 {제목} 열기` 단추 하나다 (H-l, 체크 모양은 표시만 — 체크 동작은 스프린트 6). 제목 글자 노드는 따로 남는다.
  Widget _childrenCard() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF0FE),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final child in _shownChildren) _childRow(child),
        Semantics(
          label: str.menuSubtaskAdd,
          button: true,
          onTap: () => unawaited(_addSubtask()),
          excludeSemantics: true,
          child: InkWell(
            onTap: () => unawaited(_addSubtask()),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.add, size: 20, color: appPrimaryColor),
                  SizedBox(width: 8),
                  Text(
                    str.menuSubtaskAdd,
                    style: TextStyle(fontSize: 16, color: appPrimaryColor),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _childRow(JsonRow child) {
    final id = child['id']! as String;
    final title = '${child['title'] ?? ''}';
    void open() => unawaited(_openChild(id));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      label: str.a11ySubtaskOpen(title),
      onTap: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: child['status'] == 'open' ? null : priorityColorOf(0),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: priorityColorOf(
                      (child['priority'] as num?)?.toInt() ?? 0,
                    ),
                    width: 1.6,
                  ),
                ),
                child: child['status'] == 'open'
                    ? null
                    : const Icon(Icons.check, size: 13, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title.isEmpty ? str.emptyTitleText : title,
                  style: TextStyle(
                    fontSize: 16,
                    color: title.isEmpty
                        ? const Color(inputHintColor)
                        : const Color(0xFF222222),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 안내(토스트): 상세 안에서 잠깐 뜬다. 자체 타이머로 닫는다 (SnackBar 는 접근성이 켜지면 저절로 닫히지 않는다, 4A-2 교훈).
  Widget _toastLayer() {
    final text = _toast.value;
    if (text == null) {
      return const SizedBox.shrink();
    }
    return Semantics(
      label: str.a11yDetailNotice,
      container: true,
      explicitChildNodes: true,
      child: Material(
        color: const Color(0xFF323232),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Semantics(
            liveRegion: true,
            child: Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ),
      ),
    );
  }
}
