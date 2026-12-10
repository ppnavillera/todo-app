import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../app/screen_strings.dart' as str;
import '../../core/errors/error_messages.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../data/sync/sync_engine.dart';
import '../../data/sync/sync_notice.dart';
import 'menu_data.dart';
import 'new_item_dialogs.dart';

/// 슬라이드 메뉴 (spec §5.11.12, 캡처 `02-menu`, 4A-1 단계 3). 좁은 화면에서는 서랍 안에, 넓은 화면에서는 왼쪽 고정 칸에 들어간다.
///
/// 위에서부터 고정 → (전체) → 오늘 → (내일) → (다음 7일) → 기본함 → 태그(펼치는 줄) → 폴더·목록, 아래 「추가」. 줄마다 미완료 개수.
/// 줄을 길게 누르거나 오른쪽 클릭하면 「고정」/「고정 취소」 메뉴가 뜬다.
/// 완료됨·포기함·휴지통 줄, 검색·알림·스마트 목록 설정 아이콘은 만들지 않는다 (계약 단계 3).
class MenuPanel extends StatefulWidget {
  const MenuPanel({
    super.key,
    required this.model,
    required this.engine,
    required this.email,
    required this.onSelect,
    required this.onOpenSettings,
    this.toastSaveFailedNotice = false,
  });

  final MenuModel model;
  final SyncEngine engine;

  /// 머리에 보이는 이메일. 모르면 빈 줄.
  final String? email;

  /// 줄을 눌렀다. 서랍이면 부른 쪽이 닫는다.
  final ValueChanged<MenuTarget> onSelect;
  final VoidCallback onOpenSettings;

  /// 엔진의 「저장하지 못했습니다」 안내를 메뉴 안에서도 알린다. 서랍(좁은 화면)이 목록 화면의 안내 줄을 가릴 때만 켠다.
  final bool toastSaveFailedNotice;

  @override
  State<MenuPanel> createState() => _MenuPanelState();
}

class _MenuPanelState extends State<MenuPanel> {
  String? _toast;
  Timer? _toastTimer;
  StreamSubscription<SyncNotice>? _noticeSubscription;

  @override
  void initState() {
    super.initState();
    // 서버가 만들기를 거절해 엔진이 로컬 행을 되돌렸을 때(예: 목록 수 한도) 서랍이 열려 있어도 보이게 메뉴 안에서도 알린다.
    _noticeSubscription = widget.engine.notices.listen((notice) {
      if (widget.toastSaveFailedNotice && notice.kind == SyncNoticeKind.saveFailed && mounted) {
        // 서버가 거절한 코드가 있으면 문구 표의 글자(목록 한도 → Q6 문구), 없으면 「저장하지 못했습니다」 (4A-2 권장 수정 4).
        _showToast(serverRejectionText(notice.code, target: rejectedTargetOfTable(notice.table)));
      }
    });
  }

  @override
  void dispose() {
    unawaited(_noticeSubscription?.cancel());
    _toastTimer?.cancel();
    super.dispose();
  }

  /// 메뉴 안에 잠깐 뜨는 안내. 서랍이 안내 줄(스낵바)을 가리지 않게 메뉴 안에서 보인다.
  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) {
        setState(() => _toast = null);
      }
    });
  }

  Future<void> _togglePin(MenuTarget target) async {
    final input = widget.model.inputs;
    final wasPinned = pinnedTargets(input).contains(target);
    final items = <({String type, String id})>[];
    for (final t in toggledPins(target, input)) {
      final item = pinItemOf(t, input);
      if (item != null) {
        items.add(item);
      }
    }
    try {
      await widget.engine.savePins(items);
      _showToast(wasPinned ? str.unpinnedNotice : str.pinnedNotice);
    } on Object {
      _showToast(str.saveFailedNotice);
    }
  }

  Future<void> _showPinMenu(
    BuildContext rowContext,
    Offset position,
    MenuTarget target,
  ) async {
    final overlay =
        Overlay.of(rowContext).context.findRenderObject()! as RenderBox;
    final pinned = pinnedTargets(widget.model.inputs).contains(target);
    final choice = await showMenu<bool>(
      context: rowContext,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(position.dx, position.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem<bool>(
          value: true,
          child: Text(pinned ? str.menuUnpin : str.menuPin),
        ),
      ],
    );
    if (choice ?? false) {
      await _togglePin(target);
    }
  }

  Future<void> _openAdd(bool showTags) async {
    final kind = await showAddMenuDialog(context, showTags: showTags);
    if (kind == null || !mounted) {
      return;
    }
    final name = await showNameDialog(
      context,
      title: kind == NewItemKind.list
          ? str.newListDialogTitle
          : str.newTagDialogTitle,
    );
    if (name == null || name.trim().isEmpty) {
      return;
    }
    try {
      if (kind == NewItemKind.list) {
        await widget.engine.createList(name);
      } else {
        await widget.engine.createTag(name);
      }
    } on Object {
      _showToast(str.saveFailedNotice);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: str.a11yMenu,
      container: true,
      explicitChildNodes: true,
      child: Material(
        color: menuBackground,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: widget.model,
            builder: (context, _) {
              final input = widget.model.inputs;
              final tree = widget.model.tree(input);
              return Stack(
                children: [
                  Column(
                    children: [
                      _header(context),
                      Expanded(child: _lines(context, tree)),
                      _addRow(context, tree),
                    ],
                  ),
                  if (_toast != null) _toastView(_toast!),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      // 원본 머리는 사진·이메일 아래에 검색·알림 줄이 더 있어 첫 줄이 더 아래에서 시작한다 (평가 1회차 권고: 첫 줄이 약 17dp 위였다).
      padding: const EdgeInsets.fromLTRB(20, 16, 8, 25),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 20,
            backgroundColor: Color(0xFFE8E8EE),
            child: Icon(Icons.person, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.email ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: menuTextColor,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Semantics(
            label: str.a11ySettings,
            button: true,
            onTap: widget.onOpenSettings,
            excludeSemantics: true,
            child: IconButton(
              icon: const Icon(Icons.settings_outlined, color: menuTextColor),
              onPressed: widget.onOpenSettings,
            ),
          ),
        ],
      ),
    );
  }

  Widget _lines(BuildContext context, MenuTree tree) {
    final model = widget.model;
    final children = <Widget>[];
    for (final line in tree.pinned) {
      children.add(_line(context, line));
    }
    for (final line in tree.smart) {
      children.add(_line(context, line));
    }
    if (tree.inbox != null) {
      children.add(_line(context, tree.inbox!));
    }
    if (tree.showTags) {
      children.add(
        _row(
          context,
          label: str.menuTagsRow,
          semanticName: str.a11yMenuRow(str.menuTagsRow),
          icon: Icons.sell,
          iconColor: const Color(0xFF1CB5E8),
          selected: false,
          count: null,
          trailing: Icon(
            model.tagsExpanded ? Icons.expand_more : Icons.chevron_right,
            color: menuCountColor,
          ),
          onTap: model.toggleTags,
        ),
      );
      if (model.tagsExpanded) {
        for (final line in tree.tags) {
          children.add(
            _line(context, line, indent: 24, icon: Icons.sell_outlined),
          );
        }
      }
    }
    if (tree.divider && tree.lists.isNotEmpty) {
      children.add(
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: Divider(height: 1, color: menuCountColor),
        ),
      );
    }
    for (final node in tree.lists) {
      if (node.isGroup) {
        final expanded = !model.collapsedGroups.contains(node.line.target.id);
        children.add(
          _line(
            context,
            node.line,
            icon: Icons.folder_open,
            chevron: node.children.isEmpty
                ? null
                : (expanded ? Icons.expand_more : Icons.chevron_right),
            onChevron: node.children.isEmpty
                ? null
                : () => model.toggleGroup(node.line.target.id!),
          ),
        );
        if (expanded) {
          for (final child in node.children) {
            children.add(_line(context, child, indent: 32));
          }
        }
      } else {
        children.add(_line(context, node.line));
      }
    }
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: children,
    );
  }

  static IconData _iconOf(MenuTarget target) {
    if (target.isSmart) {
      return switch (target.smart!) {
        SpecialList.all => Icons.layers_outlined,
        SpecialList.today => Icons.today,
        SpecialList.tomorrow => Icons.event,
        _ => Icons.date_range,
      };
    }
    if (target == MenuTarget.inbox) {
      return Icons.inbox;
    }
    if (target.isGroup) {
      return Icons.folder_open;
    }
    if (target.isTag) {
      return Icons.sell_outlined;
    }
    return Icons.menu;
  }

  static Color? _iconColorOf(MenuTarget target) {
    if (target.isSmart && target.smart == SpecialList.today ||
        target == MenuTarget.inbox) {
      return const Color(0xFFFF5A00);
    }
    if (target.isTag) {
      return const Color(0xFF1CB5E8);
    }
    return null;
  }

  Widget _line(
    BuildContext context,
    MenuLine line, {
    double indent = 0,
    IconData? icon,
    IconData? chevron,
    VoidCallback? onChevron,
  }) {
    return _row(
      context,
      label: line.name,
      semanticName: str.a11yMenuRow(line.name),
      icon: icon ?? _iconOf(line.target),
      iconColor: _iconColorOf(line.target),
      selected: widget.model.selected == line.target,
      count: line.count,
      indent: indent,
      trailing: chevron == null
          ? null
          : GestureDetector(
              onTap: onChevron,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Semantics(
                  label:
                      '${line.name} ${chevron == Icons.expand_more ? '접기' : '펼치기'}',
                  button: true,
                  excludeSemantics: true,
                  child: Icon(chevron, color: menuCountColor),
                ),
              ),
            ),
      onTap: () => widget.onSelect(line.target),
      pinTarget: line.target,
    );
  }

  Widget _row(
    BuildContext context, {
    required String label,
    required String semanticName,
    required IconData icon,
    required bool selected,
    required int? count,
    required VoidCallback onTap,
    Color? iconColor,
    Widget? trailing,
    double indent = 0,
    MenuTarget? pinTarget,
  }) {
    return Builder(
      builder: (rowContext) {
        void openPinMenu(Offset? at) {
          if (pinTarget == null) {
            return;
          }
          final box = rowContext.findRenderObject()! as RenderBox;
          unawaited(
            _showPinMenu(
              rowContext,
              at ??
                  box.localToGlobal(
                    Offset(box.size.width / 2, box.size.height / 2),
                  ),
              pinTarget,
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            child: Stack(
              children: [
                ExcludeSemantics(
                  child: Material(
                  color: selected ? menuSelectedBackground : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: onTap,
                    onLongPress: pinTarget == null
                        ? null
                        : () => openPinMenu(null),
                    onSecondaryTapDown: pinTarget == null
                        ? null
                        : (details) => openPinMenu(details.globalPosition),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(16 + indent, 11, 16, 11),
                      child: Row(
                        children: [
                          Icon(
                            icon,
                            color: iconColor ?? menuTextColor,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ExcludeSemantics(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: menuTextColor,
                                  fontSize: menuLineFontSize,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                          if (count != null)
                            ExcludeSemantics(
                              child: Text(
                                '$count',
                                style: const TextStyle(
                                  color: menuCountColor,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          if (trailing != null) ...[
                            const SizedBox(width: 4),
                            trailing,
                          ],
                        ],
                      ),
                    ),
                  ),
                  ),
                ),
                // 접근성: 줄 이름은 `메뉴 {이름}` 하나, 개수는 따로 읽는다 (그림 위에 겹쳐 두는 보이지 않는 노드).
                Positioned.fill(
                  child: Semantics(
                      label: semanticName,
                      button: true,
                      selected: selected,
                      excludeSemantics: true,
                      onTap: onTap,
                      onLongPress: pinTarget == null
                          ? null
                          : () => openPinMenu(null),
                    ),
                ),
                if (count != null)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: IgnorePointer(
                      child: Semantics(
                        label: str.a11yMenuCount(count),
                        container: true,
                        child: const SizedBox(width: 1, height: 1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _addRow(BuildContext context, MenuTree tree) {
    return Padding(
      // 원본의 「추가」 줄은 우리보다 약 8dp 아래에 있다 (평가 2회차 권장).
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Semantics(
        label: str.a11yAdd,
        button: true,
        onTap: () => unawaited(_openAdd(tree.showTags)),
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => unawaited(_openAdd(tree.showTags)),
          child: const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                Icon(Icons.add_box_outlined, color: menuTextColor, size: 24),
                SizedBox(width: 8),
                Text(
                  str.menuAddButton,
                  style: TextStyle(
                    color: menuTextColor,
                    fontSize: menuLineFontSize,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _toastView(String text) {
    return Positioned(
      left: 16,
      right: 16,
      bottom: 72,
      child: IgnorePointer(
        child: Semantics(
          liveRegion: true,
          label: text,
          container: true,
          excludeSemantics: true,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black87,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(
                  text,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
