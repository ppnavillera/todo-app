import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/rules/list_rules/list_rules.dart' show MenuTarget, SpecialList;
import '../features/menu/menu_data.dart';
import '../features/menu/menu_panel.dart';
import '../features/reminder/reminder_prompts.dart';
import '../features/reminder/reminder_strings.dart' as reminder_str;
import '../features/task_list/inbox_screen.dart';
import 'app_services.dart';
import 'app_theme.dart';
import 'detail_host.dart';
import 'layout.dart';
import 'reminder_tap.dart';
import 'settings_route.dart';
import 'sync_session.dart';

/// 로그인한 뒤의 반응형 틀 (B-flutter §4.4, 4A-1 단계 3). 폭 600 미만은 1단(☰ 로 여는 서랍 메뉴 + 목록, 빠른 추가는 아래 시트),
/// 600 이상은 왼쪽 고정 메뉴 + 목록(빠른 추가는 가운데 대화상자). 1200 이상도 같은 2단이다 (상세 패널은 4B).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  /// 폭 1200 이상에서 오른쪽 패널로 열려 있는 할 일 (열었을 때만 패널이 있다, D-62). 없으면 null.
  String? _panelTaskId;

  /// 패널을 「전체」 보기에서 열었는가 (열 때 정한다).
  bool _panelFromAll = false;
  ReminderTapCenter? _taps;
  bool _handlingTaps = false;
  late final MenuModel _model;
  late final SyncSession _session;

  /// 목록이 선택 모드인 동안은 서랍을 끌어 열지 않는다 (뒤로가기가 선택 모드를 끝낸다).
  bool _selecting = false;

  @override
  void initState() {
    super.initState();
    _session = ref.read(syncSessionProvider);
    _model = MenuModel(
      store: _session.store,
      clock: _session.clock,
      me: _session.userId,
      timeZones: _session.timeZones,
      deletes: _session.actions,
    )..start();
    WidgetsBinding.instance.addObserver(this);
    _reminderSaved = _session.reminderSaved.listen((_) => _askPermissions());
    final taps = _taps = ref.read(appServicesProvider).reminderTaps;
    if (taps != null) {
      taps.addListener(_handleTaps);
      // 로그인 전에 안내로 끝낸 누름은 다시 처리하지 않게 적어 둔다.
      unawaited(
        rememberReminderTaps(
          _session.store,
          taps.handledKeys,
        ).catchError((Object _) {}),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleTaps());
    }
  }

  /// 누른 알림을 하나씩 처리한다 (B-flutter §4.1, §5.11.6).
  Future<void> _handleTaps() async {
    final taps = _taps;
    if (taps == null || _handlingTaps) {
      return;
    }
    _handlingTaps = true;
    try {
      while (mounted && !_session.ended) {
        final next = taps.take();
        if (next == null) {
          break;
        }
        await handleReminderTap(
          next,
          center: taps,
          store: _session.store,
          engine: _session.engine,
          actions: _session.actions,
          restored: _session.restored,
          scheduler: _session.scheduler,
          userId: _session.userId,
          alive: () => mounted && !_session.ended,
          openDetail: _openDetail,
          openToday: _openToday,
          gone: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text(reminder_str.tapGoneNotice)),
          ),
        );
      }
    } finally {
      _handlingTaps = false;
    }
  }

  /// 「놓친 할일 n개 더 있음」을 눌렀다: 오늘 목록을 고르고 서랍을 닫는다. 위에 띄운 창은 닫지 않는다(고치던 것이 있다).
  void _openToday() {
    _model.select(MenuTarget.smart(SpecialList.today));
    _scaffoldKey.currentState?.closeDrawer();
  }

  StreamSubscription<void>? _reminderSaved;
  final _reminderNotices = ReminderNotices();

  /// 알림을 저장했다: 권한을 묻고 안내한다 (B-flutter §4.1).
  void _askPermissions() {
    unawaited(
      _session.reminderPermissions?.onReminderSaved(
        askExact: () async => mounted ? askExactAlarm(context) : null,
        notice: (text) {
          if (mounted) {
            _reminderNotices.show(context, text);
          }
        },
        changed: () => unawaited(_session.reminders?.request()),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _taps?.removeListener(_handleTaps);
    unawaited(_reminderSaved?.cancel());
    _reminderNotices.dispose();
    _model.dispose();
    super.dispose();
  }

  /// 앱이 안 보이게 되면(웹은 탭 숨김·닫기) 가장 최근 삭제를 확정한다 (§5.11.7, 00 §8.5).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _session.actions.listLeft();
    } else if (state == AppLifecycleState.resumed) {
      _session.actions.listShown();
    }
  }

  void _openSettings({required bool closeDrawer}) {
    if (closeDrawer) {
      _scaffoldKey.currentState?.closeDrawer();
    }
    final actions = _session.actions;
    // 설정 화면은 목록을 다 덮는다 (결A15).
    actions.listLeft();
    unawaited(
      Navigator.of(
        context,
      ).push(settingsRoute(_session)).whenComplete(actions.listShown),
    );
  }

  /// 행의 제목 영역을 눌렀다: 폭에 따라 패널(1200 이상)·가운데 팝업(600~1199)·아래 시트(600 미만)로 상세를 연다 (B-flutter §4.4).
  void _openDetail(String taskId) {
    // 삭제 대기 중이거나 대기에 들려는 할 일의 상세는 열지 않는다.
    final parents = _model.parentIds;
    if (_session.actions.isPendingDelete(taskId, (id) => parents[id])) {
      return;
    }
    final width = MediaQuery.sizeOf(context).width;
    // 「전체」 보기에서 연 상세는 「저장 후 새로 만들기」의 한도 검사가 무료도 Pro 한도로 본다 (§5.3 1).
    final fromAll = _model.selected == MenuTarget.smart(SpecialList.all);
    if (isDetailPanelLayout(width)) {
      setState(() {
        _panelTaskId = taskId;
        _panelFromAll = fromAll;
      });
    } else if (isWideLayout(width)) {
      unawaited(
        showTaskDetailPopup(
          context,
          session: _session,
          taskId: taskId,
          openedFromAllView: fromAll,
        ),
      );
    } else {
      unawaited(
        showTaskDetailSheet(
          context,
          session: _session,
          taskId: taskId,
          openedFromAllView: fromAll,
        ),
      );
    }
  }

  Widget _panel({required bool wide}) {
    return MenuPanel(
      model: _model,
      engine: _session.engine,
      email: ref.read(appServicesProvider).auth.currentUserEmail,
      toastSaveFailedNotice: !wide,
      onSelect: (target) {
        _model.select(target);
        if (!wide) {
          _scaffoldKey.currentState?.closeDrawer();
        }
      },
      onOpenSettings: () => _openSettings(closeDrawer: !wide),
      draftOf: _session.draft,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = isWideLayout(constraints.maxWidth);
        if (wide) {
          final statusBar = MediaQuery.paddingOf(context).top;
          final panelTaskId = _panelTaskId;
          final showPanel =
              panelTaskId != null && isDetailPanelLayout(constraints.maxWidth);
          // 가로 화면의 옆 여백(카메라 구멍·둥근 모서리)은 그 끝에 닿은 단만 비운다: 메뉴는 오른쪽 끝에 닿지 않고, 목록은 왼쪽 끝에
          // (패널이 있으면 오른쪽 끝에도) 닿지 않는다. 안 지우면 가운데 단이 같은 폭을 또 비운다. 바깥 `context` 를 쓰면 아래에서 지운
          // 위 여백이 되살아나므로 `Builder` 의 것을 쓴다.
          final row = Row(
            children: [
              SizedBox(
                width: menuPanelWidth,
                child: Builder(
                  builder: (context) => MediaQuery.removePadding(
                    context: context,
                    removeRight: true,
                    child: _panel(wide: true),
                  ),
                ),
              ),
              Expanded(
                key: const Key('list-column'),
                child: Builder(
                  builder: (context) => MediaQuery.removePadding(
                    context: context,
                    removeLeft: true,
                    removeRight: showPanel,
                    child: InboxScreen(
                      model: _model,
                      wide: true,
                      onOpenTask: _openDetail,
                    ),
                  ),
                ),
              ),
              if (showPanel)
                DetailPanel(
                  session: _session,
                  taskId: panelTaskId,
                  openedFromAllView: _panelFromAll,
                  onClose: () => setState(() => _panelTaskId = null),
                ),
            ],
          );
          if (statusBar <= 0) {
            return row; // 웹·데스크톱: 상태 표시줄이 없다.
          }
          // 안드로이드 가로: 상태 표시줄 글자색은 하나뿐이라 남색 메뉴와 밝은 목록 바탕 위에서 함께 읽히지 않는다 (4A-1 권장 수정 6, A66).
          // 상태 표시줄 높이만큼의 윗부분을 남색 띠로 통일하고 글자를 밝게 하며, 그 아래에 메뉴와 목록을 둔다 (윗 여백은 띠가 이미 채웠다).
          return Column(
            children: [
              _StatusBarBand(height: statusBar),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: row,
                ),
              ),
            ],
          );
        }
        // ↶ 단추는 서랍(Scaffold 안)과 그 가림막 위에 있어야 해서 Scaffold 밖에서 겹쳐 그린다 (Q100).
        // 서랍 맨 아래 「추가」 줄을 덮지 않게 그 높이만큼 올린다.
        final scaffold = Scaffold(
          key: _scaffoldKey,
          drawer: Drawer(
            width: math.min(
              constraints.maxWidth * menuDrawerWidthFraction,
              menuDrawerMaxWidth,
            ),
            backgroundColor: menuBackground,
            shape: const RoundedRectangleBorder(),
            child: _panel(wide: false),
          ),
          drawerEnableOpenDragGesture: !_selecting,
          body: InboxScreen(
            model: _model,
            wide: false,
            onSelectingChanged: (selecting) =>
                setState(() => _selecting = selecting),
            onOpenMenu: () => _scaffoldKey.currentState?.openDrawer(),
            undoOutside: true,
            onOpenTask: _openDetail,
          ),
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            scaffold,
            SessionUndoLayer(
              session: _session,
              model: _model,
              bottomLift: undoButtonNarrowLift,
            ),
          ],
        );
      },
    );
  }
}

/// 안드로이드 가로(2단)에서 상태 표시줄 뒤를 남색으로 칠하고 상태 표시줄 글자를 밝게 한다 (4A-2 권장 수정 6, 계약 A66).
class _StatusBarBand extends StatelessWidget {
  const _StatusBarBand({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light, // 안드로이드: 밝은 글자
        statusBarBrightness: Brightness.dark, // iOS 쪽 표현 (밝은 글자)
      ),
      child: SizedBox(
        key: const Key('status-bar-band'),
        height: height,
        width: double.infinity,
        child: const ColoredBox(color: menuBackground),
      ),
    );
  }
}
