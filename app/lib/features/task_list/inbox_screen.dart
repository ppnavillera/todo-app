import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../app/sync_session.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../data/local/local_store.dart';
import '../../data/sync/sync_engine.dart';
import '../../data/sync/sync_notice.dart';
import '../menu/menu_data.dart';
import '../quick_add/quick_add.dart';
import 'completed_card.dart';
import 'list_body.dart';
import 'rejection_text.dart';
import 'sort_sheet.dart';

/// 목록 화면 (1T 받은편지함 최소 화면에서 일반화, 문구는 Q30·Q84 임시). 메뉴에서 고른 줄의 제목과 그 줄의 미완료 할 일을
/// **평평하게** 보여 주는 바탕이다 (4A-1 계약 Q-b (가): 체크 상자·우선순위 색·정렬·묶음·접기·완료 칸은 4A-2). 파일 이름은 1T 때 그대로 둔다.
///
/// 화면 데이터 = 로컬 DB (B-flutter §4.3). 제목 입력은 빠른 추가(아래 시트·가운데 대화상자)에서 받고 서버 응답을 기다리지 않고 바로 목록에 보인다.
/// 삭제 버튼은 **1T 임시**로 되돌리기 안내 없이 바로 R4 를 보낸다 (spec §5.11.7 과 다름, 6단계에서 00 §8.5 로 교체).
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({
    super.key,
    required this.model,
    required this.wide,
    this.onOpenMenu,
  });

  /// 메뉴와 같이 쓰는 데이터와 고른 줄.
  final MenuModel model;

  /// 폭 600 이상(2단)인가. 좁으면 ☰ 로 서랍 메뉴를 열고, 빠른 추가는 아래 시트로 뜬다.
  final bool wide;

  /// ☰(메뉴 열기)를 눌렀다. 넓은 화면은 메뉴가 고정이라 단추가 없다.
  final VoidCallback? onOpenMenu;

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

/// 제목 줄 오른쪽 여백 (⋮ 가운데가 오른쪽 가장자리에서 약 25dp, 원본 `03-inbox` 캡처 ≈385dp @411).
const double listOptionsRightInset = 2;

class _InboxScreenState extends ConsumerState<InboxScreen> {
  /// 만들기·삭제 호출이 던진 오류가 있는지 (Q61 임시 오류 줄). 다음 호출이 성공하면 지운다.
  final _actionFailed = ValueNotifier<bool>(false);

  /// 엔진이 알린 가장 최근 안내 (「다른 기기에서 바뀜」·「저장 못 함」, Q61 임시 줄). 다음 안내가 오면 바뀐다.
  final _notice = ValueNotifier<SyncNotice?>(null);
  StreamSubscription<SyncNotice>? _noticeSubscription;

  @override
  void initState() {
    super.initState();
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

  /// 완료 직후 안내 줄 (「작업이 완료되었습니다.」 + 「되돌리기」): 가장 최근에 완료한 할 일 ID. 없으면 안내가 없다.
  /// 닫는 시간은 `undoNoticeDuration` 을 이 화면의 타이머로 센다 (SnackBar 는 접근성 탐색이 켜지면 저절로 닫히지 않는다).
  final _completeNotice = ValueNotifier<String?>(null);
  Timer? _completeNoticeTimer;

  /// 안내 줄은 Overlay 에 그려 서랍과 가림막 위에 둔다 (Q100). 자리는 목록 화면 아래 왼쪽 모서리에 맞춘다.
  final _noticePortal = OverlayPortalController();
  final _noticeLink = LayerLink();

  Widget _noticeOverlay(double bodyWidth, double bottomInset) {
    final rightGap = _canQuickAdd ? 88.0 : 16.0;
    return Align(
      alignment: Alignment.topLeft,
      child: CompositedTransformFollower(
        link: _noticeLink,
        showWhenUnlinked: false,
        targetAnchor: Alignment.bottomLeft,
        followerAnchor: Alignment.bottomLeft,
        offset: Offset(
          16,
          -(16 +
              bottomInset +
              (widget.onOpenMenu != null ? completeNoticeNarrowLift : 0)),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: (bodyWidth - 16 - rightGap).clamp(0.0, double.infinity),
          ),
          child: ValueListenableBuilder<String?>(
            valueListenable: _completeNotice,
            builder: (context, id, _) => id == null
                ? const SizedBox.shrink()
                : _CompleteNoticeLine(
                    onUndo: () {
                      _closeCompleteNotice();
                      unawaited(_reopen(id));
                    },
                  ),
          ),
        ),
      ),
    );
  }

  void _closeCompleteNotice() {
    _completeNoticeTimer?.cancel();
    _completeNoticeTimer = null;
    _completeNotice.value = null;
    if (_noticePortal.isShowing) {
      _noticePortal.hide();
    }
  }

  /// 체크 상자: 행을 바로 완료 모양으로 붙잡고(150ms) R1 을 로컬 먼저 보낸다. 같이 닫히는 하위 할 일도 같이 붙잡는다.
  Future<void> _complete(String id) async {
    final model = widget.model;
    final engine = ref.read(syncSessionProvider).engine;
    final ids = [
      id,
      ...descendantsToClose(id, [
        for (final t in model.inputs.tasks)
          ChildNode(
            id: t.id,
            parentId: t.parentId,
            status: t.status,
            isDeleted: t.deletedAt != null,
          ),
      ]),
    ];
    model.holdCompleting(ids);
    try {
      final closed = await engine.completeTask(id);
      if (closed.isEmpty) {
        model.releaseHeld(ids);
        return;
      }
    } on Object {
      model.releaseHeld(ids);
      _actionFailed.value = true;
      return;
    }
    if (!mounted) {
      return;
    }
    _completeNotice.value = id;
    _noticePortal.show();
    _completeNoticeTimer?.cancel();
    _completeNoticeTimer = Timer(undoNoticeDuration, _closeCompleteNotice);
  }

  /// 「되돌리기」·완료 칸의 체크 해제: 그 할 일만 미완료로 (Q85). 한도에 닿으면 아무것도 바뀌지 않는다 (안내 문구 없음, §5.11.5).
  Future<void> _reopen(String id) async {
    widget.model.releaseHeld([id]);
    try {
      await ref.read(syncSessionProvider).engine.reopenTask(id);
    } on Object {
      _actionFailed.value = true;
    }
  }

  @override
  void dispose() {
    _completeNoticeTimer?.cancel();
    _completeNotice.dispose();
    _actionFailed.dispose();
    unawaited(_noticeSubscription?.cancel());
    _notice.dispose();
    super.dispose();
  }

  /// 「+」가 있는 화면: 기본함·일반 목록만 (스마트·태그·폴더 보기는 4B).
  bool get _canQuickAdd =>
      widget.model.selected == MenuTarget.inbox || widget.model.selected.isList;

  /// 빠른 추가에서 한 건 저장한다. 저장했으면 true. 빈 입력·공백만이면 만들지 않고 false (Q34), 기본함 행이 아직 없으면 글을 두고 false.
  Future<bool> _add(String text, LocalList? inbox) async {
    if (inbox == null) {
      return false; // 받은편지함이 아직 로컬에 없으면 입력한 글을 지우지 않고 기다린다
    }
    if (quickInputBlockBlankTitle && text.trim().isEmpty) {
      return false; // 빈 입력·공백만이면 만들지 않는다 (Q34)
    }
    final target = widget.model.selected;
    // 앞뒤를 자르지 않고 그대로 저장한다. 저장소 오류는 잡히지 않는 예외로 번지지 않게 오류 줄로 보인다 (Q61).
    try {
      // 새 할 일은 목록 **맨 위** (Q83 4, D-20): 엔진이 같은 트랜잭션에서 보이는 줄의 가장 작은 순서 값보다 작게 정한다.
      final id = await ref
          .read(syncSessionProvider)
          .engine
          .createTask(
            text,
            listId: target.isList ? target.id : null,
            atTop: true,
          );
      if (id != null && mounted) {
        _actionFailed.value = false;
      }
      return id != null;
    } on Object {
      if (mounted) {
        _actionFailed.value = true; // 입력한 글은 지우지 않는다
      }
      return false;
    }
  }

  void _openQuickAdd(LocalList? inbox) {
    if (!_canQuickAdd || inbox == null) {
      return;
    }
    unawaited(
      showQuickAdd(
        context,
        wide: widget.wide,
        onSubmit: (text) => _add(text, inbox),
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
                                      ),
                                    ],
                                  ),
                                ),
                                ValueListenableBuilder<SyncNotice?>(
                                  valueListenable: _notice,
                                  builder: (context, notice, _) =>
                                      notice == null
                                      ? const SizedBox.shrink()
                                      : _SyncNoticeLine(
                                          notice: notice,
                                          store: session.store,
                                        ),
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
                                    onReopen: (id) => unawaited(_reopen(id)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // 완료 안내 줄: 아래 왼쪽, 「+」 단추 자리를 비운다. 서랍(메뉴)과 그 가림막 **위**에 뜬다 (Overlay 에 그린다,
                      // 4A-2 검수 1회차 필수 수정 2, 계약 단계 4 「서랍은 목록 화면 안내를 가리지 않는다」). 목록 화면 아래 왼쪽 모서리에 붙여 둔다.
                      // 자리 기준(Target)과 Overlay 로 올리는 쪽(Portal)은 크기가 0 인 별도 자식이다: 화면 전체 크기의 접근성 노드가
                      // 생겨 아래 화면의 클릭을 가로채면 안 된다.
                      Positioned.fill(
                        child: LayoutBuilder(
                          builder: (context, box) => Stack(
                            children: [
                              IgnorePointer(
                                child: ExcludeSemantics(
                                  child: CompositedTransformTarget(
                                    link: _noticeLink,
                                    child: SizedBox(
                                      width: box.maxWidth,
                                      height: box.maxHeight,
                                    ),
                                  ),
                                ),
                              ),
                              OverlayPortal(
                                controller: _noticePortal,
                                overlayChildBuilder: (_) => _noticeOverlay(
                                  box.maxWidth,
                                  MediaQuery.paddingOf(context).bottom,
                                ),
                                child: const SizedBox.shrink(),
                              ),
                            ],
                          ),
                        ),
                      ),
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

/// 목록 화면 오른쪽 위 ⋮ (접근성 이름 「목록 옵션」): 「그룹 및 정렬」과 「완료된 할일 숨기기」(켜져 있으면 「완료된 할일 보이기」) 둘만 둔다
/// (spec §5.11.9, 4A-2 계약 단계 3, 캡처 `09-sort-menu` 의 나머지 항목은 만들지 않는다).
class _ListOptionsButton extends ConsumerStatefulWidget {
  const _ListOptionsButton({
    required this.model,
    required this.target,
    required this.wide,
    required this.onActionError,
  });

  final MenuModel model;

  /// 실제로 보여 주는 보기 (숨김 설정인 특수 목록은 기본함으로 바뀐 것).
  final MenuTarget target;
  final bool wide;
  final VoidCallback onActionError;

  @override
  ConsumerState<_ListOptionsButton> createState() => _ListOptionsButtonState();
}

enum _ListOption { groupAndSort, toggleCompleted }

class _ListOptionsButtonState extends ConsumerState<_ListOptionsButton> {
  final _menuKey = GlobalKey<PopupMenuButtonState<_ListOption>>();

  void _open() => _menuKey.currentState?.showButtonMenu();

  Future<void> _selected(_ListOption option) async {
    final engine = ref.read(syncSessionProvider).engine;
    switch (option) {
      case _ListOption.groupAndSort:
        await showSortPanel(
          context,
          model: widget.model,
          target: widget.target,
          wide: widget.wide,
          onChange: (next) => _saveSettings(engine, next),
        );
      case _ListOption.toggleCompleted:
        try {
          await engine.setShowCompleted(
            show: !widget.model.inputs.showCompleted,
          );
        } on Object {
          widget.onActionError();
        }
    }
  }

  /// 칩을 눌렀을 때: 일반 목록은 `lists` 의 `group_by`·`sort_by`·`sort_dir`, 그 밖의 보기는 `user_settings` 에 저장한다 (K1).
  Future<void> _saveSettings(SyncEngine engine, ListViewSettings next) async {
    final write = viewSettingsWriteOf(widget.target, widget.model.inputs, next);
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
      widget.onActionError();
      rethrow;
    }
  }

  /// 메뉴 항목 한 줄: 앞 그림 + 글자 (캡처 `09-sort-menu` 의 모양, 그림은 기본 아이콘).
  PopupMenuItem<_ListOption> _optionItem(
    _ListOption value,
    IconData icon,
    String text,
  ) => PopupMenuItem<_ListOption>(
    value: value,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(
          child: Icon(icon, size: 22, color: const Color(0xFF222222)),
        ),
        const SizedBox(width: 14),
        Text(text),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yListOptions,
      button: true,
      onTap: _open,
      excludeSemantics: true,
      child: PopupMenuButton<_ListOption>(
        key: _menuKey,
        icon: const Icon(Icons.more_vert),
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        onSelected: (option) => unawaited(_selected(option)),
        itemBuilder: (_) => [
          _optionItem(
            _ListOption.groupAndSort,
            Icons.swap_vert,
            str.a11yGroupAndSort,
          ),
          _optionItem(
            _ListOption.toggleCompleted,
            Icons.check_box_outlined,
            widget.model.inputs.showCompleted
                ? str.menuHideCompleted
                : str.menuShowCompleted,
          ),
        ],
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

/// 엔진 안내 한 줄 (접근성 이름 `동기화 안내`). 「다른 기기에서 바뀜」은 00 §8.3 따옴표 문구 그대로, 「저장 못 함」은 서버 거절 코드가 있으면
/// 문구 표(Q6·Q7, `core/errors/error_messages.dart`)의 글자, 없으면 Q61 임시 문구다.
class _SyncNoticeLine extends StatelessWidget {
  const _SyncNoticeLine({required this.notice, required this.store});

  final SyncNotice notice;
  final LocalStore store;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      key: ValueKey(notice),
      future: switch (notice.kind) {
        SyncNoticeKind.changedElsewhere => Future.value('다른 기기에서 바뀜'),
        SyncNoticeKind.saveFailed => rejectionTextFor(
          store,
          code: notice.code,
          table: notice.table,
          rowId: notice.rowId,
        ),
      },
      builder: (context, snapshot) {
        final text = snapshot.data;
        if (text == null) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: Semantics(
            label: '동기화 안내',
            child: Text(
              text,
              key: const Key('sync-notice'),
              style: TextStyle(color: Theme.of(context).colorScheme.tertiary),
            ),
          ),
        );
      },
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

/// 영구 거절된 쓰기 한 줄 (접근성 이름 `동기화 오류`). 서버 오류 코드를 글자로 보이지 않고 문구 표의 글자를 보인다 (4A-2 권장 수정 4, K6).
class _SyncErrorLine extends StatelessWidget {
  const _SyncErrorLine({required this.store});

  final LocalStore store;

  /// 가장 앞의 실패 항목이 쓰려던 테이블·행 (문구가 대상을 가린다).
  Future<String> _text(String code) async {
    final entries = await store.queueEntries();
    final failed = entries.where((e) => !e.isPending).firstOrNull;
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

/// 완료 직후 안내 줄 (접근성 이름 `완료 안내`): 본문 「작업이 완료되었습니다.」 [추정] + 단추 「되돌리기」 (ITEM-185).
class _CompleteNoticeLine extends StatelessWidget {
  const _CompleteNoticeLine({required this.onUndo});

  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yCompleteNotice,
      container: true,
      explicitChildNodes: true,
      child: Material(
        color: const Color(0xFF323232),
        elevation: 4,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  str.taskCompletedNotice,
                  key: const Key('complete-notice'),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
              Semantics(
                container: true,
                label: str.a11yUndo,
                button: true,
                onTap: onUndo,
                excludeSemantics: true,
                child: TextButton(
                  onPressed: onUndo,
                  child: const Text(
                    str.undoButton,
                    style: TextStyle(color: Color(0xFF8AB4F8)),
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

class _TaskList extends ConsumerWidget {
  const _TaskList({
    required this.inbox,
    required this.model,
    required this.target,
    required this.input,
    required this.onActionError,
    required this.onComplete,
    required this.onReopen,
  });

  final LocalList? inbox;
  final MenuModel model;

  /// 실제로 보여 줄 줄 (숨김 설정인 특수 목록은 기본함으로 바뀐 것, §5.11.12).
  final MenuTarget target;
  final MenuInputs input;
  final VoidCallback onActionError;

  /// 체크 상자를 눌렀다 / 완료 칸에서 체크를 풀었다 (할 일 ID).
  final void Function(String id) onComplete;
  final void Function(String id) onReopen;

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
            trailingOf: (row) => row.task == null
                ? const SizedBox.shrink()
                : _TaskRowActions(
                    task: row.task!,
                    onActionError: onActionError,
                  ),
            onToggleFold: (row) => unawaited(_toggleFold(engine, row)),
            onComplete: (row) {
              final task = row.task;
              if (task != null) {
                onComplete(task.id);
              }
            },
            footer: completed.isEmpty
                ? null
                : CompletedCard(tasks: completed, onReopen: onReopen),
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

/// 행 오른쪽 끝의 임시 수정·삭제 단추 (원본에는 없다 — 4A-2 계약 단계 2 「임시 조작 유지」, 상세는 4B, 휴지통은 6).
class _TaskRowActions extends ConsumerWidget {
  const _TaskRowActions({required this.task, required this.onActionError});

  final MenuTaskRow task;
  final VoidCallback onActionError;

  /// 삭제 호출이 던진 오류는 오류 줄로 보인다 (Q61).
  Future<void> _delete(WidgetRef ref) async {
    try {
      await ref.read(syncSessionProvider).engine.deleteTask(task.id);
    } on Object {
      onActionError();
    }
  }

  /// 임시 수정 대화상자 (3B, Q61·Q73 임시 — 4단계 상세 화면이 바꾼다): 새 제목을 받아 엔진 `updateTask` 로 로컬 먼저 고친다
  /// (00 §8.1 쓰기, 오프라인에서도 화면에 바로). 같은 제목이거나 공백뿐이면 아무것도 하지 않는다(Q73).
  /// 앞뒤는 자르지 않고 그대로 저장한다(Q30). 호출이 던진 오류는 오류 줄로 보인다 (Q61).
  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    // 대화상자를 기다리는 동안 행이 다시 그려지거나 사라질 수 있어 엔진을 먼저 잡아 둔다.
    final engine = ref.read(syncSessionProvider).engine;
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
      onActionError();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 제목 노드와 삭제 버튼 노드가 하나로 합쳐지지 않게 각각 따로 둔다.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          label: '${task.title} 수정',
          button: true,
          onTap: () => unawaited(_edit(context, ref)),
          excludeSemantics: true,
          child: IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: () => unawaited(_edit(context, ref)),
          ),
        ),
        Semantics(
          container: true,
          label: '${task.title} 삭제',
          button: true,
          onTap: () => unawaited(_delete(ref)),
          excludeSemantics: true,
          child: IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: () => unawaited(_delete(ref)),
          ),
        ),
      ],
    );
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
