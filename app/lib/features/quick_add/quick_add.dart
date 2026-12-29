import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';

import '../../app/app_theme.dart';
import '../../app/layout.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/rules/list_rules/tag_name.dart';
import '../../core/rules/policies/policies.dart';
import '../../core/rules/quick_add/draft.dart';
import '../../core/rules/quick_add/hash_tags.dart';
import '../../core/rules/schedule/schedule_draft.dart';
import '../../data/local/local_store.dart';
import '../../data/remote/remote.dart' show JsonRow;
import '../../platform/input_focus/input_focus.dart';
import '../task_detail/tag_widgets.dart' show liveTagNames;

/// 단추를 누른 뒤 칸이 이어 칠 수 있게 포커스를 되돌리는 함수의 모양 (`platform/input_focus` 의 [returnFocusToTextField] 와 같다).
/// 시험이 가짜를 넣어 호출 시점·인자를 본다 (4B-3 단계 1, 평가자 권장 (a)).
typedef QuickAddFocusReturner =
    Timer? Function({
      required FocusNode focusNode,
      required TextEditingController controller,
      required int cursor,
    });

/// Enter 뒤에도 이어 치는 칸의 자판 동작을 고르는 함수의 모양 (`platform/input_focus` 의 [keepTypingInputAction]).
typedef QuickAddInputAction = TextInputAction Function();

/// 칸의 글 [text] 와 그때 고른 일정 [schedule] 을 저장하고 만든 할 일의 ID 를 돌려준다. 거절·실패면 null.
/// [taskId] 가 있으면 그 ID 로 만든다 (보낸 글의 줄에 이미 적었다, D-차).
typedef QuickAddSubmit =
    Future<String?> Function(
      String text,
      ScheduleDraft? schedule,
      String? taskId,
    );

/// 날짜 단추의 상태. 고른 일정을 들고 있다가 저장할 때 [onSubmit] 쪽이 읽고, 저장하면 비운다. 저장하지 않고 닫으면 글과 함께 [QuickAddDrafts] 가 보관한다.
class QuickAddDate {
  QuickAddDate(this.pick);

  /// 날짜 화면을 연다. null 이면 바꾸지 않는다.
  final Future<ScheduleDraft?> Function(
    BuildContext context,
    ScheduleDraft? chosen,
  )
  pick;

  ScheduleDraft? chosen;
}

/// 빠른 추가 (spec §5.7, F2, 캡처 `10`·`11`·`10b`, 4A-1 단계 3 + 4B-2 단계 3 + 4B-3 단계 1): 「무엇을 하고 싶으신가요?」 칸·「#」 태그 단추·보내기.
/// 좁은 화면(폭 600 미만)은 아래 시트, 넓은 화면은 가운데 대화상자.
///
/// 「#」 후보 카드는 입력 시트 **바로 위에 시트 밖으로 겹쳐** 뜬다(왼쪽 정렬, 카드 아래 끝 = 시트 위 끝, 캡처 `10b`). 카드가 떠도 시트·칸·도구 줄의 자리와 크기는 변하지 않는다.
/// - 좁은 폭: 시트 경로의 바탕을 투명으로 두고 builder 가 **카드 자리(투명, 위)와 흰 시트(아래)** 를 한 덩어리로 돌려준다. 시트는 화면 아래에 붙어 있어 카드 자리가 늘면 위로 자라고 흰 시트는 그대로다.
///   카드 아닌 투명 영역을 누르면 가림막을 누른 것처럼 시트를 닫는다(입력은 보관).
/// - 넓은 폭: 지금과 같은 `Dialog`(위치·크기 그대로)와 **형제**인 카드를 `Stack` 에 둔다(대화상자 위 왼쪽). 카드가 대화상자의 크기·위치에 영향을 주지 않는다.
/// `OverlayPortal`·`Overlay.insert` 는 쓰지 않는다(4A-2: 안드로이드 접근성 트리에서 노드가 빠졌다).
///
/// [onSubmit] 은 보낸 글과 그때 고른 일정(`date`)을 저장하고 **만든 할 일의 ID** 를 돌려준다 (빈 제목 거절·저장소 오류면 null).
///
/// 저장을 기다리는 사이에도 칸은 이어 칠 수 있다 (Q228·Q230). 보내는 순간 글과 날짜를 함께 떼어 칸을 비우고, 저장하지 못하면 둘을 돌려놓는다
/// ([QuickAddDrafts.giveBack]). 공백뿐이면 아무것도 하지 않는다.
/// 저장하면 창은 열린 채다 ([quickAddKeepsOpenAfterSave]). 바깥을 누르거나 Esc 로 닫는다.
/// [resultMode] 이면(하위 할 일 추가) Enter(✓)는 위와 같이 창을 열어 두고 다음 하위 할 일을 받는다 (§5.5 [확인: 원본 화면], Q228·Q229).
/// 보내기 단추는 저장되면 창을 닫는다 (§5.5, Q248). 그때 만든 ID 를 돌려준다(하위 할 일 추가는 그 ID 로 넘어가지 않고 부모 상세에 남는다). 위에 날짜 창이 있으면 그것이 닫힌 뒤에 닫고,
/// 그 저장을 기다리는 동안의 Enter·단추는 만들지 않는다.
/// [notice] 는 호출한 화면의 안내다: 창이 가리므로 창 안에도 한 줄로 보인다.
///
/// 입력 보관(ITEM-161, H-i): 닫을 때 칸에 남은 글(과 고른 날짜·반복)을 [drafts] 의 [draftKey] 칸에 두었다가 다시 열 때 되살린다.
/// [origin] 은 하위 할 일 창의 부모다. 다른 부모에게 치던 글이 되살아나면 그 제목을 알리는 줄을 보인다.
/// [focusReturner]·[inputAction] 은 시험이 바꿔 끼우는 자리다(기본값 = 실제 구현).
Future<String?> showQuickAdd(
  BuildContext context, {
  required bool wide,
  required QuickAddSubmit onSubmit,
  required LocalStore store,
  required QuickAddDrafts drafts,
  QuickAddDraftKey draftKey = QuickAddDraftKey.general,
  bool resultMode = false,
  QuickAddFocusReturner focusReturner = returnFocusToTextField,
  QuickAddInputAction inputAction = keepTypingInputAction,
  QuickAddDate? date,
  QuickAddOrigin? origin,
  ValueListenable<String?>? notice,
}) {
  Widget panel(_CandidateState candidates) => _QuickAddPanel(
    onSubmit: onSubmit,
    store: store,
    drafts: drafts,
    draftKey: draftKey,
    resultMode: resultMode,
    candidates: candidates,
    focusReturner: focusReturner,
    inputAction: inputAction,
    date: date,
    origin: origin,
    notice: notice,
  );
  if (wide) {
    return showDialog<String?>(
      context: context,
      barrierColor: quickAddScrimColor,
      builder: (_) => _CandidateScope(
        builder: (candidates) =>
            _WideQuickAdd(candidates: candidates, panel: panel(candidates)),
      ),
    );
  }
  return showModalBottomSheet<String?>(
    context: context,
    isScrollControlled: true,
    showDragHandle: false,
    barrierColor: quickAddScrimColor,
    // 시트 자체는 투명이다: 위의 카드 자리(투명)와 아래의 흰 시트를 builder 가 한 덩어리로 그린다.
    backgroundColor: Colors.transparent,
    elevation: 0,
    builder: (sheetContext) => _CandidateScope(
      builder: (candidates) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: _NarrowQuickAdd(
          candidates: candidates,
          panel: panel(candidates),
        ),
      ),
    ),
  );
}

/// 「#」 후보 카드의 상태(커서가 들어 있는 `#낱말`과 걸러진 후보 이름). 입력 칸의 주인(패널)이 갱신하고 카드(시트 밖)가 듣는다.
/// 카드를 패널 밖 형제로 그리려고 패널 안에 있던 계산 결과를 여기로 올렸다.
class _CandidateState extends ChangeNotifier {
  HashToken? _token;
  List<String> _names = const [];
  bool _disposed = false;

  /// 후보를 눌렀을 때 패널이 하는 일(칸의 글을 바꾸고 포커스를 돌려준다).
  void Function(HashToken token, String name)? onPick;

  HashToken? get token => _token;
  List<String> get names => _names;
  bool get visible => _token != null && _names.isNotEmpty;

  void update(HashToken? token, List<String> names) {
    if (token == _token && listEquals(names, _names)) {
      return;
    }
    _token = token;
    _names = names;
    // 레이아웃·빌드 중에 칸이 바뀌어도(예: 포커스를 잡으며 선택 영역이 바뀜) 빌드 중 다시 그리기 요청을 하지 않는다.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) {
          notifyListeners();
        }
      });
    } else {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// 창이 열려 있는 동안 [_CandidateState] 를 들고 있다가 창과 함께 버린다.
class _CandidateScope extends StatefulWidget {
  const _CandidateScope({required this.builder});

  final Widget Function(_CandidateState candidates) builder;

  @override
  State<_CandidateScope> createState() => _CandidateScopeState();
}

class _CandidateScopeState extends State<_CandidateScope> {
  final _candidates = _CandidateState();

  @override
  void dispose() {
    _candidates.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_candidates);
}

/// 흰 시트(좁은 폭)·대화상자 몸통(넓은 폭)을 가리키는 열쇠 이름: 시험·평가자가 「시트 위 끝」을 잴 때 쓴다.
const Key quickAddSurfaceKey = Key('quick-add-surface');

/// 접근성 순서: 입력 칸·도구 줄이 먼저, 후보 카드가 그 뒤다 (카드는 위쪽에 그려지므로 기본 순서(위에서 아래)로는 칸보다 먼저 읽힌다).
const OrdinalSortKey _panelSortKey = OrdinalSortKey(0);
const OrdinalSortKey _candidateSortKey = OrdinalSortKey(1);

/// 좁은 폭: 위의 카드 자리(투명)와 아래의 흰 시트. 카드가 없으면 위 자리의 높이는 0 이고 있으면 카드 높이만큼 위로 자란다(시트는 화면 아래에 붙어 있다).
class _NarrowQuickAdd extends StatelessWidget {
  const _NarrowQuickAdd({required this.candidates, required this.panel});

  final _CandidateState candidates;
  final Widget panel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: _CandidateSlot(
              candidates: candidates,
              // 카드 아닌 투명 영역을 누르면 가림막을 누른 것과 같다: 시트가 닫히고 입력은 보관된다 (시트의 바탕 Material 은 투명이어도 눌림을 흡수한다).
              onDismiss: () => Navigator.of(context).pop(),
            ),
          ),
          Material(
            key: quickAddSurfaceKey,
            color: Colors.white,
            elevation: 1,
            shadowColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: panel,
          ),
        ],
      ),
    );
  }
}

/// 좁은 폭의 카드 자리. 카드가 없으면 높이 0, 있으면 카드 높이 = min(최대 높이, 시트 위의 남는 자리 − 안전 영역 − 8dp).
class _CandidateSlot extends StatelessWidget {
  const _CandidateSlot({required this.candidates, required this.onDismiss});

  final _CandidateState candidates;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) => ListenableBuilder(
        listenable: candidates,
        builder: (context, _) {
          final room =
              constraints.maxHeight - safeTop - quickAddCandidateSafeGap;
          if (!candidates.visible || room < quickAddCandidateRowHeight) {
            return const SizedBox.shrink();
          }
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: onDismiss,
            child: Row(
              children: [
                const SizedBox(width: quickAddCandidateLeft),
                _CandidateCard(candidates: candidates, maxHeight: room),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 넓은 폭: 지금과 같은 `Dialog`(위치·크기 그대로)와 **형제**인 카드를 대화상자 위 왼쪽에 붙인다. 가림막·Esc 는 `showDialog` 의 것을 그대로 쓰고,
/// `Stack` 의 빈 곳은 눌림을 가로채지 않는다(카드 자리만 눌림을 받는다).
class _WideQuickAdd extends StatefulWidget {
  const _WideQuickAdd({required this.candidates, required this.panel});

  final _CandidateState candidates;
  final Widget panel;

  @override
  State<_WideQuickAdd> createState() => _WideQuickAddState();
}

class _WideQuickAddState extends State<_WideQuickAdd> {
  final _link = LayerLink();
  final _surfaceKey = GlobalKey();

  /// 대화상자 위 끝의 화면 y (레이아웃 뒤에 잰다). 아직 모르면 null 이고 그동안은 최대 높이로 그린다.
  double? _surfaceTop;

  /// 레이아웃이 끝난 뒤 대화상자 위 끝을 재서 카드 높이를 정한다 (대화상자는 가운데 정렬이라 위 끝은 레이아웃 뒤에야 안다).
  void _measureAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final box = _surfaceKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) {
        return;
      }
      final top = box.localToGlobal(Offset.zero).dy;
      if (_surfaceTop == null || (top - _surfaceTop!).abs() > 0.5) {
        setState(() => _surfaceTop = top);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _measureAfterLayout();
    final view = View.of(context);
    final safeTop = MediaQueryData.fromView(
      view,
    ).padding.top; // 대화상자의 SafeArea 가 지운 값을 화면에서 다시 읽는다.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Stack(
        children: [
          // 대화상자와 카드는 형제라 순서 열쇠를 둘 다 달아야 카드가 뒤에 읽힌다 (대화상자 0, 카드 1).
          Semantics(
            container: true,
            sortKey: _panelSortKey,
            child: Dialog(
              insetPadding: const EdgeInsets.all(24),
              child: CompositedTransformTarget(
                link: _link,
                child: ConstrainedBox(
                  key: _surfaceKey,
                  constraints: const BoxConstraints(
                    maxWidth: quickAddDialogWidth,
                  ),
                  // 대화상자 몸통의 열쇠: 흰 면의 위 끝을 잰다.
                  child: KeyedSubtree(
                    key: quickAddSurfaceKey,
                    child: widget.panel,
                  ),
                ),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: widget.candidates,
            builder: (context, _) {
              final room = _surfaceTop == null
                  ? quickAddCandidateMaxHeight
                  : _surfaceTop! - safeTop - quickAddCandidateSafeGap;
              if (!widget.candidates.visible ||
                  room < quickAddCandidateRowHeight) {
                return const SizedBox.shrink();
              }
              return CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: Alignment.topLeft,
                followerAnchor: Alignment.bottomLeft,
                offset: const Offset(quickAddCandidateLeft, 0),
                // 따라가는 면은 카드 크기여야 아래 끝이 대화상자 위 끝에 붙는다 (Align 으로 화면 전체를 채우지 않는다).
                child: _CandidateCard(
                  candidates: widget.candidates,
                  maxHeight: room,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 「#」 후보 카드 (캡처 `10b`): 흰 둥근 카드에 줄마다 `#이름`(줄 높이 40dp), 첫 줄만 옅은 회색 알약(모양만, 눌림·Enter 동작 없음 `[임시, Q133]`).
/// 후보를 눌러도 칸의 포커스(자판)를 뺏지 않는다. 최대 높이를 넘으면 안에서 스크롤한다.
class _CandidateCard extends StatelessWidget {
  const _CandidateCard({required this.candidates, required this.maxHeight});

  final _CandidateState candidates;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final token = candidates.token!;
    final height = maxHeight < quickAddCandidateMaxHeight
        ? maxHeight
        : quickAddCandidateMaxHeight;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      sortKey: _candidateSortKey,
      child: TextFieldTapRegion(
        // 카드 안(줄 사이·여백)을 눌러도 시트가 닫히지 않게 눌림을 받아 둔다. 접근성 노드는 만들지 않는다.
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: () {},
          child: Container(
            key: const Key('quick-add-tag-candidates'),
            width: quickAddCandidateWidth,
            constraints: BoxConstraints(maxHeight: height),
            decoration: BoxDecoration(
              color: quickAddCandidateBackground,
              borderRadius: BorderRadius.circular(popupCardRadius),
              boxShadow: const [
                BoxShadow(
                  color: quickAddCandidateShadow,
                  blurRadius: 12,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(popupCardRadius),
              child: Material(
                type: MaterialType.transparency,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    vertical: quickAddCandidateVerticalPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, name) in candidates.names.indexed)
                        _CandidateRow(
                          name: name,
                          highlighted: index == 0,
                          onTap: () => candidates.onPick?.call(token, name),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({
    required this.name,
    required this.highlighted,
    required this.onTap,
  });

  final String name;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yQuickAddTagCandidate(name),
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: SizedBox(
        height: quickAddCandidateRowHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: quickAddCandidateHighlightInset,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: highlighted ? quickAddCandidateHighlight : null,
              borderRadius: BorderRadius.circular(
                quickAddCandidateHighlightRadius,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(
                quickAddCandidateHighlightRadius,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal:
                      quickAddCandidateTextInset -
                      quickAddCandidateHighlightInset,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '#$name',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAddPanel extends StatefulWidget {
  const _QuickAddPanel({
    required this.onSubmit,
    required this.store,
    required this.drafts,
    required this.draftKey,
    required this.resultMode,
    required this.candidates,
    required this.focusReturner,
    required this.inputAction,
    required this.date,
    required this.origin,
    required this.notice,
  });

  final ValueListenable<String?>? notice;
  final QuickAddDate? date;
  final QuickAddOrigin? origin;
  final QuickAddSubmit onSubmit;
  final LocalStore store;
  final QuickAddDrafts drafts;
  final QuickAddDraftKey draftKey;
  final bool resultMode;
  final _CandidateState candidates;
  final QuickAddFocusReturner focusReturner;
  final QuickAddInputAction inputAction;

  @override
  State<_QuickAddPanel> createState() => _QuickAddPanelState();
}

class _QuickAddPanelState extends State<_QuickAddPanel>
    with WidgetsBindingObserver {
  late final TextEditingController _controller;
  final _focus = FocusNode();
  Timer? _refocusTimer;
  StreamSubscription<List<JsonRow>>? _tagSubscription;
  List<JsonRow> _tagRows = const [];

  /// 저장을 기다리는 보내기의 수.
  int _sending = 0;

  /// 하위 창: 보내기 단추로 보낸 것을 저장하는 중이다 (저장되면 창이 닫힌다).
  bool _closingSend = false;

  /// 하위 창: 저장은 끝났는데 위에 날짜 창이 있어 닫기를 미룬 ID.
  String? _closeAfterSheet;

  /// 칸의 글을 보관함에 넘겼다 (창이 닫히기 시작했다). 그 뒤에는 이 창이 적지 않는다.
  bool _handed = false;

  /// 다른 부모에게 치던 글이 칸에 있으면 그 부모와 그 글.
  QuickAddOrigin? _from;
  String _fromText = '';
  bool _noteShown = false;

  /// 칸에 다른 부모에게 치던 글이 그대로 들어 있다.
  bool get _fromOther =>
      _from != null &&
      _from!.parentId != widget.origin?.parentId &&
      _controller.text.contains(_fromText);

  @override
  void initState() {
    super.initState();
    final restored = widget.drafts.restore(widget.draftKey);
    widget.date?.chosen = widget.drafts.restoreSchedule(widget.draftKey);
    _controller = TextEditingController.fromValue(
      TextEditingValue(
        text: restored,
        selection: TextSelection.collapsed(offset: restored.length),
      ),
    );
    final from = widget.drafts.restoreOrigin(widget.draftKey);
    if (from != null && restored.isNotEmpty) {
      _from = from;
      _fromText = restored;
    }
    _noteShown = _fromOther;
    _controller.addListener(_updateNote);
    _lastText = restored;
    _controller.addListener(_forgetCleared);
    widget.drafts.listen(
      widget.draftKey,
      _takeBack,
      flush: _saveField,
      field: () => _controller.text,
    );
    WidgetsBinding.instance.addObserver(this);
    // 「#」 후보 카드는 패널 밖(시트 위)에 그려지므로 후보 계산은 입력 칸의 주인인 여기서 하고 결과만 카드에 넘긴다.
    widget.candidates.onPick = _pickCandidate;
    _controller.addListener(_recomputeCandidates);
    _tagSubscription = widget.store.watchRows('tags').listen((rows) {
      _tagRows = rows;
      _recomputeCandidates();
    });
  }

  /// 칸 글 속 `#낱말`(커서가 안에 있는 것) 뒤에 이어 칠 수 있는 기존 태그 후보를 구해 카드에 알린다. 없으면 카드가 사라진다.
  void _recomputeCandidates() {
    final selection = _controller.selection;
    final token = hashTokenAt(
      _controller.text,
      selection.isValid ? selection.baseOffset : -1,
    );
    final query = token == null ? '' : tagKey(token.query);
    final names = token == null
        ? const <String>[]
        : [
            for (final name in liveTagNames(_tagRows))
              if (query.isEmpty || tagKey(name).contains(query)) name,
          ];
    widget.candidates.update(names.isEmpty ? null : token, names);
  }

  String _lastText = '';

  /// 칸을 비웠으면 적어 둔 글도 지운다.
  void _forgetCleared() {
    if (!_handed && _controller.text.isEmpty && _lastText.isNotEmpty) {
      widget.drafts.note(widget.draftKey, '');
    }
    _lastText = _controller.text;
  }

  QuickAddOrigin? get _keptOrigin =>
      _from != null && _controller.text.contains(_fromText)
      ? _from
      : widget.origin;

  void _saveField() {
    if (!_handed) {
      widget.drafts.note(
        widget.draftKey,
        _controller.text,
        origin: _keptOrigin,
        schedule: widget.date?.chosen,
      );
    }
  }

  /// 남은 글(과 고른 날짜·반복)을 보관함에 넘긴다. 비어 있으면 보관을 지운다. 보낸 글은 이미 칸에서 뗐다.
  /// 창이 **닫히기 시작할 때** 한다: 닫히는 움직임이 끝나기 전에 새 창이 열려 읽는다. [dispose] 때 넘기면 새 창은 빈 칸으로
  /// 뜨고, 그 창을 닫으며 이 글을 지운다.
  void _handOver() {
    if (_handed) {
      return;
    }
    _handed = true;
    widget.drafts.unlisten(widget.draftKey, _takeBack);
    widget.drafts.keep(
      widget.draftKey,
      _controller.text,
      schedule: widget.date?.chosen,
      origin: _keptOrigin,
    );
  }

  /// 앱이 가려진다: 그대로 종료되면 닫는 길을 지나지 않는다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _saveField();
    }
  }

  void _updateNote() {
    if (mounted && _noteShown != _fromOther) {
      setState(() => _noteShown = _fromOther);
    }
  }

  /// 저장하지 못한 글을 칸에 돌려놓는다. 저장을 기다리는 사이 친 글은 그 뒤에 둔다. 적는 것은 돌려받은 쪽이 한다.
  ({String text, QuickAddOrigin? origin, ScheduleDraft? schedule}) _takeBack(
    String failed,
    ScheduleDraft? schedule,
    QuickAddOrigin? origin,
  ) {
    final current = _controller.text;
    final text = widget.drafts.returnedText(widget.draftKey, failed, current);
    final date = widget.date;
    if (date != null) {
      date.chosen = current.trim().isEmpty
          ? schedule ?? date.chosen
          : date.chosen ?? schedule;
    }
    if (origin != null) {
      _from = origin;
      _fromText = failed;
    }
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    if (mounted) {
      setState(() {}); // 날짜 단추의 색
    }
    return (text: text, origin: _keptOrigin, schedule: date?.chosen);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // 닫기(pop) 없이 없어지는 때.
    _handOver();
    _refocusTimer?.cancel();
    unawaited(_tagSubscription?.cancel());
    _controller.removeListener(_recomputeCandidates);
    _controller.removeListener(_updateNote);
    _controller.removeListener(_forgetCleared);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// [button] 은 보내기 단추로 보냈다. 거짓이면 Enter(✓)다.
  Future<void> _submit({required bool button}) async {
    if (_closingSend) {
      return; // 곧 닫힌다. 그 뒤에 친 글은 칸에 둔다
    }
    final closes = widget.resultMode && button;
    final sent = _controller.text;
    if (quickInputBlockBlankTitle && sent.trim().isEmpty) {
      return;
    }
    // 보내는 순간 글과 날짜를 함께 뗀다: 저장을 기다리는 사이 친 글·고른 날짜와 섞이지 않는다.
    final schedule = widget.date?.chosen;
    widget.date?.chosen = null;
    final taskId = widget.drafts.newId?.call();
    final ticket = widget.drafts.detached(
      widget.draftKey,
      sent,
      origin: widget.origin,
      schedule: schedule,
      taskId: taskId,
    );
    _controller.clear();
    setState(() {}); // 날짜 단추의 색
    _sending++;
    _closingSend = closes;
    String? id;
    try {
      id = await widget.onSubmit(sent, schedule, taskId);
    } finally {
      _sending--;
      if (id == null) {
        if (closes) {
          _closingSend = false;
        }
        widget.drafts.giveBack(
          widget.draftKey,
          sent,
          schedule: schedule,
          origin: widget.origin,
          ticket: ticket,
        );
      } else {
        widget.drafts.done(ticket);
      }
    }
    if (!mounted || id == null) {
      return;
    }
    if (closes) {
      _close(id);
    } else if (!widget.resultMode && !quickAddKeepsOpenAfterSave) {
      _close(null);
    } else if (ModalRoute.of(context)?.isCurrent ?? true) {
      _focus.requestFocus();
    }
  }

  /// 창을 닫는다. 이미 닫히는 중이면 아무것도 하지 않고, 위에 다른 화면이 있으면 [_pickDate] 가 돌아온 뒤에 닫는다.
  void _close(String? id) {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) {
      return;
    }
    if (!route.isCurrent) {
      _closeAfterSheet = id;
      return;
    }
    // 단추 뒤의 늦은 포커스 되돌리기(웹)가 닫히는 창의 칸을 다시 잡지 않게 한다.
    _refocusTimer?.cancel();
    Navigator.of(context).pop(id);
  }

  void _send() {
    unawaited(_submit(button: true));
    // 웹 접근성 모드에서는 단추가 입력 요소의 포커스를 가져간다 (도구 줄의 다른 단추와 같다).
    _returnFocusToField(-1);
  }

  /// 날짜 단추: 달력 시트를 열고 고른 것을 담아 둔다.
  Future<void> _pickDate() async {
    final date = widget.date!;
    final selection = _controller.selection;
    final cursor = selection.isValid
        ? selection.baseOffset
        : _controller.text.length;
    final picked = await date.pick(context, date.chosen);
    if (!mounted) {
      return;
    }
    if (picked != null) {
      setState(() => date.chosen = picked);
      _saveField(); // 고른 것만으로도 적는다: 글을 친 뒤에 고르고 앱이 죽을 수 있다
    }
    final closing = _closeAfterSheet;
    if (closing != null) {
      _closeAfterSheet = null;
      _close(closing);
      return;
    }
    _returnFocusToField(cursor);
  }

  /// 「#」 단추: 커서 위치에 `#` 을 넣고 포커스를 칸에 둔다 (후보는 아래 칸이 글을 보고 띄운다).
  void _insertHash() {
    final selection = _controller.selection;
    final result = insertHashAt(
      _controller.text,
      selection.isValid ? selection.baseOffset : -1,
    );
    _controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection.collapsed(offset: result.cursor),
    );
    _returnFocusToField(result.cursor);
  }

  /// 단추를 누른 뒤 칸이 이어 칠 수 있게 포커스를 돌려준다 (웹 접근성 모드의 포커스 이탈은 `platform/input_focus` 가 다룬다, 필수 수정 1).
  void _returnFocusToField(int cursor) {
    _refocusTimer?.cancel();
    _refocusTimer = widget.focusReturner(
      focusNode: _focus,
      controller: _controller,
      cursor: cursor,
    );
  }

  void _pickCandidate(HashToken token, String name) {
    final result = applyHashCandidate(_controller.text, token, name);
    _controller.value = TextEditingValue(
      text: result.text,
      selection: TextSelection.collapsed(offset: result.cursor),
    );
    _returnFocusToField(result.cursor);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _handOver();
        }
      },
      child: _buildPanel(context),
    );
  }

  Widget _buildPanel(BuildContext context) {
    return Semantics(
      label: str.a11yQuickAdd,
      container: true,
      explicitChildNodes: true,
      sortKey: _panelSortKey,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.notice != null)
              ValueListenableBuilder<String?>(
                valueListenable: widget.notice!,
                builder: (context, text, _) => text == null
                    ? const SizedBox.shrink()
                    : Semantics(
                        container: true,
                        liveRegion: true,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          // 창을 가린 상세의 안내를 대신하는 줄이라 읽을 수 있는 본문 글자색이다 (Q251). 힌트 색이 아니다.
                          child: Text(
                            text,
                            style: const TextStyle(
                              color: popupTextColor,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
              ),
            if (_noteShown)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  str.quickAddFromOtherParent(_from!.title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: popupTextColor, fontSize: 13),
                ),
              ),
            Semantics(
              label: str.a11yNewTaskTitle,
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                autofocus: true,
                textInputAction: widget.inputAction(),
                // 기본 동작은 Enter 에 칸의 포커스를 뺀다: 저장을 기다리는 사이 친 글자가 갈 곳이 없어진다 (Q230). 조합만 끝내고,
                // 보내는 중인 것이 없는 빈 칸의 Enter 만 자판을 내린다.
                onEditingComplete: () {
                  _controller.clearComposing();
                  if (_sending == 0 && _controller.text.trim().isEmpty) {
                    _focus.unfocus();
                  }
                },
                onSubmitted: (_) => unawaited(_submit(button: false)),
                // 힌트 글자는 접근성 이름에 섞이지 않게 뺀다 (이름은 `새 할 일 제목` 그대로).
                decoration: const InputDecoration(
                  hint: ExcludeSemantics(
                    child: Text(
                      str.quickAddHint,
                      style: TextStyle(color: Color(quickAddHintColor)),
                    ),
                  ),
                  border: InputBorder.none,
                ),
              ),
            ),
            // 칸과 도구 줄 사이는 늘 평소 간격이다. 「#」 후보 카드는 시트 밖 위에 겹쳐 뜨므로(캡처 `10b`) 카드가 나타나도 칸·도구 줄의 자리와 크기는 변하지 않는다.
            const SizedBox(height: quickAddToolGap),
            Row(
              children: [
                // 도구 줄 (H-g): 날짜 단추, 「#」 태그 단추 (캡처 `10` 의 순서). 우선순위 단추는 그 기능이 생길 때 같은 줄에 더한다.
                if (widget.date != null)
                  TextFieldTapRegion(
                    child: Semantics(
                      label: str.a11yQuickAddDate,
                      button: true,
                      onTap: () => unawaited(_pickDate()),
                      excludeSemantics: true,
                      child: IconButton(
                        onPressed: () => unawaited(_pickDate()),
                        icon: Icon(
                          Icons.calendar_today_outlined,
                          color: widget.date!.chosen?.date.start == null
                              ? null
                              : appPrimaryColor,
                        ),
                      ),
                    ),
                  ),
                TextFieldTapRegion(
                  child: Semantics(
                    label: str.a11yQuickAddTag,
                    button: true,
                    onTap: _insertHash,
                    excludeSemantics: true,
                    child: IconButton(
                      onPressed: _insertHash,
                      icon: const Icon(Icons.tag),
                    ),
                  ),
                ),
                const Spacer(),
                TextFieldTapRegion(
                  child: Semantics(
                    label: str.a11yTaskAdd,
                    button: true,
                    onTap: _send,
                    excludeSemantics: true,
                    child: IconButton.filled(
                      onPressed: _send,
                      icon: const Icon(Icons.arrow_upward),
                      // 원본 캡처 `11` 의 가로로 긴 알약 (필수 수정 6). 눌리는 자리는 48 높이까지 그대로 둔다.
                      style: IconButton.styleFrom(
                        fixedSize: const Size(
                          quickAddSendButtonWidth,
                          quickAddSendButtonHeight,
                        ),
                        minimumSize: const Size(
                          quickAddSendButtonWidth,
                          quickAddSendButtonHeight,
                        ),
                        padding: EdgeInsets.zero,
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
