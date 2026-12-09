import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_services.dart';
import '../../app/screen_strings.dart' as str;
import '../../app/sync_session.dart';
import '../../core/rules/list_rules/list_rules.dart';
import '../../core/rules/policies/policies.dart';
import '../../data/local/local_store.dart';
import '../../data/sync/sync_engine.dart';
import '../../data/sync/sync_notice.dart';
import '../settings/settings_screen.dart';

/// 받은편지함 최소 화면 (스프린트 1T, 문구는 Q30 임시). 정식 화면(반응형 틀·메뉴·정렬·상세)은 4단계.
///
/// 화면 데이터 = 로컬 DB (B-flutter §4.3). 제목 입력은 서버 응답을 기다리지 않고 바로 목록에 보인다.
/// 삭제 버튼은 **1T 임시**로 되돌리기 안내 없이 바로 R4 를 보낸다 (spec §5.11.7 과 다름, 6단계에서 00 §8.5 로 교체).
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();

  /// 만들기·삭제 호출이 던진 오류가 있는지 (Q61 임시 오류 줄). 다음 호출이 성공하면 지운다.
  final _actionFailed = ValueNotifier<bool>(false);

  /// 엔진이 알린 가장 최근 안내 (「다른 기기에서 바뀜」·「저장 못 함」, Q61 임시 줄). 다음 안내가 오면 바뀐다.
  final _notice = ValueNotifier<SyncNoticeKind?>(null);
  StreamSubscription<SyncNotice>? _noticeSubscription;

  @override
  void initState() {
    super.initState();
    // 화면 진입 (00 §8.1 당겨오는 때).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final engine = ref.read(syncSessionProvider).engine;
        _noticeSubscription = engine.notices.listen((notice) => _notice.value = notice.kind);
        engine.screenEntered();
      }
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    _actionFailed.dispose();
    unawaited(_noticeSubscription?.cancel());
    _notice.dispose();
    super.dispose();
  }

  Future<void> _add(LocalList? inbox) async {
    if (inbox == null) {
      return; // 받은편지함이 아직 로컬에 없으면 입력한 글을 지우지 않고 기다린다
    }
    final text = _input.text;
    if (quickInputBlockBlankTitle && text.trim().isEmpty) {
      return; // 빈 입력·공백만이면 만들지 않는다 (Q34)
    }
    // 앞뒤를 자르지 않고 그대로 저장한다. 저장소 오류는 잡히지 않는 예외로 번지지 않게 오류 줄로 보인다 (Q61).
    try {
      final id = await ref.read(syncSessionProvider).engine.createTask(text);
      if (id != null && mounted) {
        _actionFailed.value = false;
        _input.clear();
        _focus.requestFocus();
      }
    } on Object {
      if (mounted) {
        _actionFailed.value = true; // 입력한 글은 지우지 않는다
      }
    }
  }

  void _openSettings(SyncSession session) {
    unawaited(
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(backgroundSync: session.backgroundSync))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(syncSessionProvider);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: '받은편지함 화면',
      container: true,
      explicitChildNodes: true,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: StreamBuilder<LocalList?>(
                stream: session.store.watchInbox(),
                builder: (context, inboxSnapshot) {
                  final inbox = inboxSnapshot.data;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Row(
                          children: [
                            // 화면 제목은 서버 행 이름과 상관없이 「기본함」 (D-12). 행이 아직 없어도(Q79) 틀은 그대로다.
                            Flexible(child: Text(str.inboxTitle, style: textTheme.titleLarge)),
                            _OfflineUnavailableBadge(store: session.store),
                            _SendRoleMarker(session: session),
                            const Spacer(),
                            // 임시: 메뉴(단계 3)가 생기기 전까지 설정으로 가는 길. 단계 3 에서 메뉴 머리의 톱니로 옮긴다.
                            Semantics(
                              label: str.a11ySettings,
                              button: true,
                              onTap: () => _openSettings(session),
                              excludeSemantics: true,
                              child: IconButton(icon: const Icon(Icons.settings_outlined), onPressed: () => _openSettings(session)),
                            ),
                          ],
                        ),
                      ),
                      ValueListenableBuilder<SyncNoticeKind?>(
                        valueListenable: _notice,
                        builder: (context, kind, _) => kind == null ? const SizedBox.shrink() : _SyncNoticeLine(kind: kind),
                      ),
                      if (inboxSnapshot.hasError) const _StorageErrorLine(),
                      ValueListenableBuilder<bool>(
                        valueListenable: _actionFailed,
                        builder: (context, failed, _) => failed ? const _StorageErrorLine() : const SizedBox.shrink(),
                      ),
                      _SyncErrorLine(store: session.store),
                      Expanded(child: _TaskList(inbox: inbox, onActionError: () => _actionFailed.value = true)),
                      _InputBar(
                        controller: _input,
                        focusNode: _focus,
                        enabled: inbox != null,
                        onAdd: () => unawaited(_add(inbox)),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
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
              if (!failed) const Text(str.inboxLoading, key: Key('inbox-loading')),
              if (failed) ...[
                Text(str.inboxLoadFailed, key: const Key('first-pull-failed'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                const SizedBox(height: 12),
                Semantics(
                  label: str.a11yRetry,
                  button: true,
                  onTap: () => unawaited(engine.pull()),
                  excludeSemantics: true,
                  child: OutlinedButton(onPressed: () => unawaited(engine.pull()), child: const Text(str.inboxRetryButton)),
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
                style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.error),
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

/// 엔진 안내 한 줄 (접근성 이름 `동기화 안내`). 「다른 기기에서 바뀜」은 00 §8.3 따옴표 문구 그대로, 「저장 못 함」은 Q61 임시 문구.
class _SyncNoticeLine extends StatelessWidget {
  const _SyncNoticeLine({required this.kind});

  final SyncNoticeKind kind;

  @override
  Widget build(BuildContext context) {
    final text = switch (kind) {
      SyncNoticeKind.changedElsewhere => '다른 기기에서 바뀜',
      SyncNoticeKind.saveFailed => '저장하지 못했습니다',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Semantics(
        label: '동기화 안내',
        child: Text(text, key: const Key('sync-notice'), style: TextStyle(color: Theme.of(context).colorScheme.tertiary)),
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
        child: Text('저장하지 못했습니다', key: const Key('storage-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ),
    );
  }
}

class _SyncErrorLine extends StatelessWidget {
  const _SyncErrorLine({required this.store});

  final LocalStore store;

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
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Semantics(
            label: '동기화 오류',
            child: Text(code, key: const Key('sync-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        );
      },
    );
  }
}

class _TaskList extends ConsumerWidget {
  const _TaskList({required this.inbox, required this.onActionError});

  final LocalList? inbox;
  final VoidCallback onActionError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = inbox;
    final session = ref.watch(syncSessionProvider);
    if (list == null) {
      return _FirstPullFrame(engine: session.engine);
    }
    return StreamBuilder<List<LocalTask>>(
      stream: session.store.watchTasks(list.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Align(alignment: Alignment.topLeft, child: _StorageErrorLine());
        }
        // spec §5.11.2 공통 조건 「삭제 표시가 없고」 — 삭제 표시가 켜진 할 일은 뺀다 (원래 순서 유지).
        final tasks = withoutDeleted(snapshot.data ?? const <LocalTask>[], (t) => t.deletedAt);
        return Stack(
          children: [
            Semantics(
              label: '할 일 목록',
              container: true,
              explicitChildNodes: true,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: tasks.length,
                itemBuilder: (context, index) => _TaskRow(task: tasks[index], onActionError: onActionError),
              ),
            ),
            // 그 목록의 로컬 데이터를 읽은 **뒤에만** 있다 (계약 3장). `받은편지함 화면` 은 불러오는 중에도 있어 완료 판정에 쓰지 않는다.
            if (snapshot.hasData)
              Positioned(left: 0, top: 0, child: Semantics(label: str.a11yListLoaded, container: true, child: const SizedBox(width: 1, height: 1))),
          ],
        );
      },
    );
  }
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({required this.task, required this.onActionError});

  final LocalTask task;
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
    final title = await showDialog<String>(context: context, builder: (_) => const _EditTitleDialog());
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
    // 제목 노드와 삭제 버튼 노드가 하나로 합쳐지지 않게 행을 경계로 두고 각각 따로 둔다.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          children: [
            // 행 본문의 접근성 이름 = 제목 그대로 (제목만 든 노드). 수정·삭제 버튼은 별도 노드.
            Expanded(
              child: Semantics(
                container: true,
                label: task.title,
                excludeSemantics: true,
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(task.title)),
              ),
            ),
            Semantics(
              container: true,
              label: '${task.title} 수정',
              button: true,
              onTap: () => unawaited(_edit(context, ref)),
              excludeSemantics: true,
              child: IconButton(
                icon: const Icon(Icons.edit_outlined),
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
                icon: const Icon(Icons.delete_outline),
                onPressed: () => unawaited(_delete(ref)),
              ),
            ),
          ],
        ),
      ),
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

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.focusNode, required this.enabled, required this.onAdd});

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: '새 할 일 제목',
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => onAdd(),
                decoration: InputDecoration(
                  label: const ExcludeSemantics(child: Text('새 할 일')),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            label: '할 일 추가',
            button: true,
            enabled: enabled,
            onTap: enabled ? onAdd : null,
            excludeSemantics: true,
            child: FilledButton(onPressed: enabled ? onAdd : null, child: const Text('추가')),
          ),
        ],
      ),
    );
  }
}
