import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../app/sync_session.dart';
import '../../core/errors/error_messages.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/time/wall_clock.dart';
import '../../data/remote/remote.dart';
import '../../data/sync/sync_engine.dart';
import '../common/labeled_text_field.dart';
import '../task_list/list_body.dart' show rowDateTexts;
import '../task_list/rejection_text.dart';
import '../task_list/task_row.dart';

/// 부모 연결 화면 (spec §5.5 「부모 연결」·F5 7, 원본 화면 `22`, 4B-2 계약 단계 5·H-s): 머리에 ✕·「부모 작업 연결」·✓, 검색 칸, 「다른 상위 작업 연결」 머리 글과 후보 카드.
/// 후보를 누르면 **고른 표시만** 하고(한 번에 하나, 다시 누르면 해제) 연결하지 않는다. ✓ 를 눌러야 연결하고 닫는다. ✕·Esc·뒤로가기는 연결 없이 닫는다.
/// 후보는 로컬 DB 에서 같은 규칙으로 찾는다(서버 R14 를 부르지 않는다 — 오프라인에서도 된다, Q121 (1)). 연결했으면 true 를 돌려준다.
///
/// [flushSave] 는 ✓ 를 누른 직후, 연결하기 전에 지금 할 일의 예약된 저장을 바로 실행한다 (§5.5).
Future<bool?> showParentLinkScreen(
  BuildContext context, {
  required SyncSession session,
  required String selfId,
  required Future<void> Function() flushSave,
}) {
  final wide = isWideLayout(MediaQuery.sizeOf(context).width);
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    barrierColor: popupScrimColor,
    constraints: const BoxConstraints(maxWidth: popupSheetMaxWidth),
    builder: (sheetContext) {
      final media = MediaQuery.of(sheetContext);
      // 모달 시트 경로는 위쪽 안전 영역을 지운 채 넘기므로(`media.padding.top` 이 0, `useSafeArea` 기본 false) 상태 표시줄 높이를
      // 창에서 직접 읽는다 (detail_host.dart 와 같은 방식). 안 그러면 좁은 화면(화면 전체 높이)의 ✕·✓ 가 상태 표시줄 밑에 깔려 눌리지 않는다.
      final statusBar = MediaQueryData.fromView(
        View.of(sheetContext),
      ).padding.top;
      // 좁은 화면은 화면 전체를 덮고(캡처 `22`), 넓은 화면은 가운데 아래에서 올라온다. 자판이 뜨면 그만큼 줄인다.
      final full = wide
          ? media.size.height * parentLinkSheetHeightFraction
          : media.size.height;
      final height = math.min(
        full,
        media.size.height - media.viewInsets.bottom,
      );
      // 시트 위 끝이 상태 표시줄에 닿는 만큼만 안쪽 위를 비운다 (넓은 화면은 위에 여유가 있어 0).
      final topInset = math.max(
        0.0,
        statusBar - (media.size.height - media.viewInsets.bottom - height),
      );
      return Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: SizedBox(
          key: const Key('parent-link-sheet'),
          height: height,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(popupSheetTopRadius),
            ),
            child: ColoredBox(
              color: popupSheetBackground,
              child: Padding(
                padding: EdgeInsets.only(top: topInset),
                child: ParentLinkScreen(
                  session: session,
                  selfId: selfId,
                  flushSave: flushSave,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class ParentLinkScreen extends StatefulWidget {
  const ParentLinkScreen({
    super.key,
    required this.session,
    required this.selfId,
    required this.flushSave,
  });

  final SyncSession session;
  final String selfId;
  final Future<void> Function() flushSave;

  @override
  State<ParentLinkScreen> createState() => _ParentLinkScreenState();
}

/// 글줄 높이를 글꼴과 상관없이 [lineHeight] dp 로 고정한다 (후보 줄 높이·제목 → 목록 이름 간격을 캡처 `22` 에 맞추려고).
StrutStyle _lineStrut(double fontSize, double lineHeight) => StrutStyle(
  fontSize: fontSize,
  height: lineHeight / fontSize,
  forceStrutHeight: true,
);

final StrutStyle _subStrut = _lineStrut(
  parentCandidateSubFontSize,
  parentCandidateSubLineHeight,
);

class _ParentLinkScreenState extends State<ParentLinkScreen> {
  final _search = TextEditingController();
  String? _selected;
  bool _busy = false;
  String? _notice;
  Timer? _noticeTimer;

  /// 서버에 간 적 없이 화면에 남은 할 일 (3C): 서버의 할 일은 그 밑에 붙일 수 없어 후보에서 뺀다.
  Set<String> _kept = const {};

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.session.engine.keptTaskIds().then((ids) {
        if (mounted && ids.isNotEmpty) {
          setState(() => _kept = ids);
        }
      }),
    );
  }

  @override
  void dispose() {
    _noticeTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _showNotice(String text) {
    _noticeTimer?.cancel();
    setState(() => _notice = text);
    _noticeTimer = Timer(noticeToastDuration, () {
      if (mounted) {
        setState(() => _notice = null);
      }
    });
  }

  Future<void> _confirm(String parentId) async {
    if (_busy) {
      return;
    }
    _busy = true;
    try {
      await widget.flushSave(); // 먼저 저장 (§5.5)
      final result = await widget.session.engine.linkParent(
        widget.selfId,
        parentId,
      );
      if (!mounted) {
        return;
      }
      switch (result) {
        case ParentLinkResult.linked:
          Navigator.of(context).pop(true);
        case ParentLinkResult.depthExceeded:
          _showNotice(str.subtaskBlockedNotice); // 화면은 열린 채, ✓ 도 그대로
        case ParentLinkResult.limitReached:
          final limit = await proTaskLimitOf(widget.session.store);
          if (mounted) {
            _showNotice(
              limit == null
                  ? str.saveFailedNotice
                  : taskLimitRejectionText(limit),
            );
          }
        case ParentLinkResult.notAllowed:
          _showNotice(str.saveFailedNotice);
      }
    } finally {
      _busy = false;
    }
  }

  List<ParentTask> _toTasks(List<JsonRow> rows) => [
    for (final r in rows)
      ParentTask(
        id: r['id']! as String,
        title: '${r['title'] ?? ''}',
        listId: '${r['list_id']}',
        parentId: r['parent_id'] as String?,
        kind: '${r['kind'] ?? 'text'}',
        status: switch (r['status']) {
          'completed' => 2,
          'abandoned' => -1,
          _ => 0,
        },
        isDeleted: r['deleted_at'] != null,
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final store = widget.session.store;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(false),
      },
      child: Focus(
        autofocus: true,
        includeSemantics: false,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          label: str.a11yParentLinkScreen,
          child: Material(
            color: popupSheetBackground,
            child: SafeArea(
              child: StreamBuilder<List<JsonRow>>(
                stream: store.watchRows('tasks'),
                builder: (context, tasksSnapshot) =>
                    StreamBuilder<List<JsonRow>>(
                      stream: store.watchRows('lists'),
                      builder: (context, listsSnapshot) => ListenableBuilder(
                        listenable: widget.session.actions,
                        builder: (context, _) {
                          final taskRows = tasksSnapshot.data ?? const [];
                          final listRows = listsSnapshot.data ?? const [];
                          return _content(context, taskRows, listRows);
                        },
                      ),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static num _order(JsonRow r) => (r['sort_order'] as num?) ?? 0;

  Widget _content(
    BuildContext context,
    List<JsonRow> taskRows,
    List<JsonRow> listRows,
  ) {
    final listsById = {for (final l in listRows) l['id']! as String: l};
    final closed = {
      for (final l in listRows)
        if (l['is_closed'] == true) l['id']! as String,
    };
    // 삭제 대기 중인 할 일 밑에는 붙이지 않는다 (00 §8.5).
    final pending = widget.session.actions.hiddenAmong(taskRows);
    final all = parentCandidates(
      selfId: widget.selfId,
      tasks: _toTasks([
        for (final r in taskRows)
          if (!pending.contains(r['id']) &&
              (!_kept.contains(r['id']) || _kept.contains(widget.selfId)))
            r,
      ]),
      closedListIds: closed,
    );
    final byId = {for (final r in taskRows) r['id']! as String: r};
    all.sort((a, b) {
      final la = listsById[a.listId];
      final lb = listsById[b.listId];
      final byList = (la == null ? 0 : _order(la)).compareTo(
        lb == null ? 0 : _order(lb),
      );
      if (byList != 0) {
        return byList;
      }
      final byOrder = _order(byId[a.id]!).compareTo(_order(byId[b.id]!));
      return byOrder != 0
          ? byOrder
          : '${byId[a.id]!['created_at']}'.compareTo(
              '${byId[b.id]!['created_at']}',
            );
    });
    final shown = parentCandidates(
      selfId: widget.selfId,
      tasks: all,
      closedListIds: closed,
      query: _search.text,
    );
    final enabled = parentConfirmEnabled(
      selectedId: _selected,
      allCandidates: all,
    );
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, enabled),
            Container(
              key: const Key('parent-search-box'),
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: popupFieldBackground,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search, color: popupIconColor, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LabeledTextField(
                      label: str.a11yParentSearch,
                      hint: str.parentSearchHint,
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
              child: Text(
                str.parentCandidatesHeader,
                style: const TextStyle(fontSize: 13, color: Color(0xFF8B8D96)),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  ClipRRect(
                    key: const Key('parent-candidate-card'),
                    borderRadius: BorderRadius.circular(
                      parentCandidateCardRadius,
                    ),
                    child: Container(
                      color: Colors.white,
                      child: Column(
                        children: [
                          for (final task in shown)
                            _candidate(
                              task,
                              byId[task.id]!,
                              listsById[task.listId],
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_notice != null)
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            // 상세의 안내(`task_detail_view.dart` `_toastLayer`)와 같은 구조: 바깥 노드가 이름 「상세 안내」 를 가지고,
            // 글자는 안쪽 알림 노드에 둔다 (한 노드에 이름과 liveRegion 을 같이 두면 웹 DOM 에 aria-label 이 생기지 않는다, 4B-2 검수 1회차 필수 수정 7).
            child: Semantics(
              label: str.a11yDetailNotice,
              container: true,
              explicitChildNodes: true,
              child: Material(
                color: const Color(0xE6222222),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _notice!,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _header(BuildContext context, bool enabled) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          Semantics(
            label: str.a11yParentLinkClose,
            button: true,
            onTap: () => Navigator.of(context).pop(false),
            excludeSemantics: true,
            child: IconButton(
              icon: const Icon(Icons.close, color: popupTextColor),
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              str.parentLinkTitle,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: popupTextColor,
              ),
            ),
          ),
          // ✓: 고르기 전에는 회색이고 눌러도 아무 일 없다 (H-s).
          Semantics(
            label: str.a11yParentLinkConfirm,
            button: true,
            enabled: enabled,
            onTap: enabled ? () => unawaited(_confirm(_selected!)) : null,
            excludeSemantics: true,
            child: IconButton(
              icon: Icon(
                Icons.check,
                color: enabled ? appPrimaryColor : const Color(0xFFBDBFC7),
              ),
              onPressed: enabled ? () => unawaited(_confirm(_selected!)) : null,
            ),
          ),
        ],
      ),
    );
  }

  /// 날짜 줄 글자와 지난 날짜인지 (없으면 null).
  (String, bool)? _dateLine(JsonRow row) {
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
      start: wall(row['start_local']),
      due: wall(row['due_local']),
      isAllDay: row['is_all_day'] == true,
    );
    if (day == null) {
      return null;
    }
    final today = widget.session.timeZones.today;
    return (
      dayLabelOf(day, today: today, texts: rowDateTexts),
      day.isBefore(today),
    );
  }

  Widget _candidate(ParentTask task, JsonRow row, JsonRow? list) {
    final selected = _selected == task.id;
    final strip = parseListColor(list?['color'] as String?);
    final listName = list == null
        ? ''
        : (list['is_inbox'] == true ? str.inboxTitle : '${list['name'] ?? ''}');
    final date = _dateLine(row);
    final priority = priorityColorOf((row['priority'] as num?)?.toInt() ?? 0);
    void toggle() =>
        setState(() => _selected = toggleParentSelection(_selected, task.id));
    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      selected: selected,
      label: str.a11yParentCandidate(task.title),
      onTap: toggle,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: toggle,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 같은 목록이 이어지면 띠도 이어진다 (캡처 `22`).
              Container(
                width: parentCandidateStripWidth,
                color: strip ?? Colors.transparent,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  parentSelectMarkLeft,
                  parentCandidateTopPadding,
                  parentSelectMarkRight,
                  0,
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    width: parentSelectMarkSize,
                    height: parentSelectMarkSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? priority : null,
                      border: Border.all(color: priority, width: 1.6),
                    ),
                    child: selected
                        ? const Icon(
                            Icons.check,
                            size: parentSelectCheckSize,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    0,
                    parentCandidateTopPadding,
                    parentCandidateRightPadding,
                    parentCandidateBottomPadding,
                  ),
                  // 꽉 채워야 아래 줄의 목록 이름이 후보 줄의 오른쪽 끝에 붙는다 (캡처 `22`, 필수 수정 4).
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        task.title.isEmpty ? str.emptyTitleText : task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        strutStyle: _lineStrut(
                          parentCandidateTitleFontSize,
                          parentCandidateTitleLineHeight,
                        ),
                        style: TextStyle(
                          fontSize: parentCandidateTitleFontSize,
                          color: task.title.isEmpty
                              ? const Color(inputHintColor)
                              : const Color(0xFF222222),
                        ),
                      ),
                      const SizedBox(height: parentCandidateLineGap),
                      Row(
                        children: [
                          if (date != null)
                            Text(
                              date.$1,
                              strutStyle: _subStrut,
                              style: TextStyle(
                                fontSize: parentCandidateSubFontSize,
                                color: date.$2
                                    ? const Color(rowDateOverdueColor)
                                    : appPrimaryColor,
                              ),
                            ),
                          // Spacer 와 Flexible 을 같이 쓰면 남은 폭을 반씩 나눠 글자가 줄 가운데에서 시작한다. 남은 폭을 다 받고 오른쪽 끝에 붙인다 (캡처 `22`).
                          Expanded(
                            child: Text(
                              listName,
                              textAlign: TextAlign.end,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              strutStyle: _subStrut,
                              style: const TextStyle(
                                fontSize: parentCandidateSubFontSize,
                                color: Color(0xFF9A9CA6),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
