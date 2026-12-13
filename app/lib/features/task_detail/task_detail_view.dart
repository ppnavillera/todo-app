import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../app/sync_session.dart';
import '../../core/errors/error_messages.dart';
import '../../core/rules/autosave/autosave.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/time/wall_clock.dart';
import '../../data/remote/remote.dart';
import '../../data/sync/sync_notice.dart';
import '../common/labeled_text_field.dart';
import '../quick_add/quick_add.dart' show quickAddHintColor;
import '../task_list/list_body.dart' show rowDateTexts;
import '../task_list/task_row.dart';
import 'detail_frame.dart';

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
  });

  /// 로그인한 사용자의 로컬 DB·엔진 묶음 (시트·팝업은 `ProviderScope` 위쪽 경로에 열리므로 명시해서 받는다).
  final SyncSession session;
  final String taskId;
  final DetailFrame frame;

  /// 닫기 (← 단추, Esc). 시트 가림막·뒤로가기·끌기는 틀이 닫는다.
  final VoidCallback onClose;

  /// 맨 위에 붙는 끌기 띠 (시트·전체 화면 틀만 넘긴다).
  final Widget? handle;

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

class TaskDetailViewState extends State<TaskDetailView> {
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
  List<JsonRow> _children = const [];
  bool _seen = false;
  bool _closeRequested = false;

  /// 원본 사본: 저장에 성공할 때마다 방금 값으로 바뀐다 (§5.2).
  DetailOriginal _original = const DetailOriginal(title: '', content: '');
  late AutosaveController _autosave;

  Timer? _toastTimer;
  String? _toast;

  @override
  void initState() {
    super.initState();
    _autosave = _makeAutosave(widget.taskId, '', '');
    _bind(widget.taskId);
  }

  @override
  void didUpdateWidget(TaskDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.taskId != widget.taskId) {
      // 다른 할 일로 바뀐다 (C9): 이전 할 일의 예약된 저장을 먼저 실행한 뒤(그 할 일의 ID 로) 정리하고 새 할 일을 연다.
      _unbind();
      _bind(widget.taskId);
    }
  }

  @override
  void dispose() {
    _unbind();
    _toastTimer?.cancel();
    _title.dispose();
    _body.dispose();
    _titleFocus.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  AutosaveController _makeAutosave(String id, String title, String content) =>
      AutosaveController(
        clock: widget.session.clock,
        scheduler: widget.session.scheduler,
        title: title,
        body: content,
        save: (t, b) => unawaited(_save(id, t, b)),
      );

  void _bind(String id) {
    _boundId = id;
    _task = null;
    _list = null;
    _items = const [];
    _children = const [];
    _seen = false;
    _closeRequested = false;
    _title.clear();
    _body.clear();
    _original = const DetailOriginal(title: '', content: '');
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
        store
            .watchRows('checklist_items')
            .listen(
              (rows) => setState(() {
                _items = [
                  for (final r in rows)
                    if (r['task_id'] == _boundId && r['deleted_at'] == null) r,
                ]..sort(_bySortOrder);
              }),
            ),
      );
  }

  /// 예약된 저장을 먼저 실행하고(Q108) 구독·예약을 정리한다.
  void _unbind() {
    _autosave.flushNow();
    _autosave.dispose();
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
  }

  /// 예약된 저장을 바로 실행한다 (닫을 때·갈아 끼울 때 위쪽 틀이 부른다).
  void flushPending() => _autosave.flushNow();

  /// 이 할 일의 쓰기를 서버가 거절해 로컬이 되돌려졌다 (§7.1, A11): 같은 토스트를 띄운다. 값은 이미 서버 값으로 돌아갔다.
  void _onNotice(SyncNotice notice) {
    if (notice.kind != SyncNoticeKind.saveFailed ||
        notice.table != 'tasks' ||
        notice.rowId != _boundId) {
      return;
    }
    _showToast(serverRejectionText(notice.code, isNote: _isNote));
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
          if (mounted) {
            widget.onClose();
          }
        });
      }
      return;
    }
    final children = [
      for (final r in rows)
        if (r['parent_id'] == _boundId && r['deleted_at'] == null) r,
    ]..sort(_bySortOrder);
    setState(() {
      _task = row;
      _children = children;
      if (!_seen) {
        _seen = true;
        _adoptText(row);
      } else if (!_dirty) {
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

  /// 저장되지 않은 입력이 있는가 (예약된 저장이 있거나 원본 사본과 다르다).
  bool get _dirty =>
      _autosave.hasPending ||
      detailChanged(
        title: _title.text,
        content: _body.text,
        original: _original,
      );

  /// 칸의 글을 서버·로컬 행의 값으로 맞춘다 (입력 중인 글이 없을 때만 부른다).
  void _adoptText(JsonRow row) {
    final title = '${row['title'] ?? ''}';
    final content = '${row['content'] ?? ''}';
    _original = DetailOriginal(title: title, content: content);
    if (_title.text != title) {
      _title.value = TextEditingValue(
        text: title,
        selection: TextSelection.collapsed(offset: title.length),
      );
    }
    if (_body.text != content) {
      _body.value = TextEditingValue(
        text: content,
        selection: TextSelection.collapsed(offset: content.length),
      );
    }
    _autosave.dispose();
    _autosave = _makeAutosave(_boundId, title, content);
  }

  // ── 저장 (§5.2) ────────────────────────────────────────────────

  void _onEdited(String _) => _autosave.onEdited(_title.text, _body.text);

  /// 자동 저장이 실행되는 순간의 최신 제목·본문을 저장한다 (예약 때의 값이 아니다). [id] 는 그 저장을 예약한 할 일이다.
  /// 저장 전 검증은 하지 않는다 (`validateTitleBeforeSave` = false: 빈 제목도, 1000자 제목도 그대로 나간다, §5.2 [추정]).
  Future<void> _save(String id, String title, String body) async {
    if (validateTitleBeforeSave && title.trim().isEmpty) {
      return;
    }
    final content = normalizeContent(body);
    try {
      await widget.session.engine.updateTask(id, {
        'title': title,
        'content': content,
      }, autosave: true);
      if (mounted && _boundId == id) {
        _original = DetailOriginal(title: title, content: content);
      }
    } on Object {
      if (mounted && _boundId == id) {
        _showToast(str.saveFailedNotice);
      }
    }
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
    setState(() => _toast = text);
    _toastTimer = Timer(noticeToastDuration, () {
      if (mounted) {
        setState(() => _toast = null);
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
        await engine.completeTask(_boundId);
      } else {
        await engine.reopenTask(_boundId);
      }
    } on Object {
      if (mounted) {
        _showToast(str.saveFailedNotice);
      }
    }
  }

  // ── 그리기 ─────────────────────────────────────────────────────

  String get _listName {
    final list = _list;
    if (list == null) {
      return '';
    }
    return list['is_inbox'] == true ? str.inboxTitle : '${list['name'] ?? ''}';
  }

  /// 날짜 줄의 글자: 오늘·내일은 「오늘, 12월 9일」, 그 밖은 「12월 9일」, 날짜가 없으면 null.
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

    final day = rowDateOf(
      start: wall(task['start_local']),
      due: wall(task['due_local']),
      isAllDay: task['is_all_day'] == true,
    );
    if (day == null) {
      return null;
    }
    final now = widget.session.clock.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final label = dayLabelOf(day, today: today, texts: rowDateTexts);
    return isTodayOrTomorrow(day, today: today)
        ? str.detailDateWithDay(label, day.month, day.day)
        : label;
  }

  @override
  Widget build(BuildContext context) {
    final task = _task;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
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
                    _toolbar(),
                    Expanded(
                      child: task == null
                          ? const SizedBox.shrink()
                          : _content(context, task),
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
    );
  }

  Widget _toolbar() {
    final showBack = widget.frame != DetailFrame.sheet;
    return Padding(
      padding: EdgeInsets.fromLTRB(showBack ? 4 : 20, 4, 8, 4),
      child: Row(
        children: [
          if (showBack)
            Semantics(
              label: str.a11yDetailClose,
              button: true,
              onTap: widget.onClose,
              excludeSemantics: true,
              child: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onClose,
              ),
            ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: showBack ? 4 : 0),
              child: Text(
                _listName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF222222),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, JsonRow task) {
    final isNote = task['kind'] == 'note';
    final isChecklist = task['kind'] == 'checklist';
    final tags = [
      for (final t in (task['tags'] as List? ?? const []))
        if (t is String) t,
    ];
    final order = checklistDisplayOrder([
      for (final item in _items) item['is_checked'] == true,
    ]);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isNote) _dateRow(task, isChecklist),
          const SizedBox(height: 16),
          LabeledTextField(
            label: str.a11yDetailTitle,
            hint: str.detailTitleHint,
            controller: _title,
            focusNode: _titleFocus,
            onChanged: _onEdited,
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
            onChanged: _onEdited,
            inputFormatters: [_blockingFormatter],
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontSize: 16,
              color: const Color(0xFF222222),
            ),
            minLines: 2,
          ),
          if (_items.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final i in order) _itemRow(_items[i]),
          ],
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final tag in tags) _tagChip(tag)],
            ),
          ],
          if (_children.isNotEmpty) ...[
            const SizedBox(height: 16),
            _childrenCard(),
          ],
        ],
      ),
    );
  }

  Widget _dateRow(JsonRow task, bool isChecklist) {
    final date = _dateText(task);
    final done = task['status'] != 'open';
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
            enabled:
                !(task['repeat_rule'] != null &&
                    '${task['repeat_rule']}'.isNotEmpty),
            onTap: () => unawaited(_toggleDone()),
          ),
        Expanded(
          child: Semantics(
            container: true,
            label: date ?? str.detailDatePlaceholder,
            excludeSemantics: true,
            child: Text(
              date ?? str.detailDatePlaceholder,
              style: TextStyle(
                fontSize: 17,
                color: date == null ? quickAddHintColor : appPrimaryColor,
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

  /// 체크리스트 항목 한 줄 (이번 단계는 읽기 전용). 체크한 항목은 아래로 내려가 연한 글자다.
  Widget _itemRow(JsonRow item) {
    final checked = item['is_checked'] == true;
    final title = '${item['title'] ?? ''}';
    return Semantics(
      container: true,
      label: title,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFFEDEEF1))),
        ),
        child: Row(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: checked ? const Color(0xFFE3E4E8) : null,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFFC4C6CC), width: 1.6),
              ),
              child: checked
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  color: checked
                      ? const Color(0xFFBDBEC6)
                      : const Color(0xFF222222),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tagChip(String name) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFD3CFFC),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(
      name,
      style: const TextStyle(fontSize: 15, color: Color(0xFF222222)),
    ),
  );

  /// 하위 할 일 칸 (읽기 전용): 있는 것만 연한 파랑 카드에 제목·완료 모양으로 보인다. 눌러도 아무 일 없으므로 버튼이 아니다 (4B-2 가 줄을 더한다).
  Widget _childrenCard() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF0FE),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        for (final child in _children)
          Semantics(
            container: true,
            label: '${child['title'] ?? ''}',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: child['status'] == 'open'
                          ? null
                          : priorityColorOf(0),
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
                        : const Icon(
                            Icons.check,
                            size: 13,
                            color: Colors.white,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${child['title'] ?? ''}',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF222222),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  /// 안내(토스트): 상세 안에서 잠깐 뜬다. 자체 타이머로 닫는다 (SnackBar 는 접근성이 켜지면 저절로 닫히지 않는다, 4A-2 교훈).
  Widget _toastLayer() {
    final text = _toast;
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
