/// spec.md §5.2 자동 저장 예약 [확인].
///
/// - 제목이나 본문이 실제로 바뀌었을 때만 예약한다.
/// - 이미 예약된 저장이 있으면 새로 예약하지 않는다. 그 요청도 지연 계산에는 든다 (Q1, 2026-11-11 결정).
/// - 예약된 작업은 예약할 때의 값을 들고 있지 않고, 실행될 때 저장을 부른다. 그래서 실행 시점의 최신 제목·본문을 저장한다
///   (이 해석은 [추정] — `autosaveSavesValueAtRunTime`).
library;

import '../../clock/clock.dart';
import '../../clock/scheduler.dart';
import '../policies/policies.dart';
import 'autosave_delay.dart';

class AutosaveController {
  AutosaveController({
    required Clock clock,
    required Scheduler scheduler,
    required void Function(String title, String body) save,
    String title = '',
    String body = '',
    bool savesValueAtRunTime = autosaveSavesValueAtRunTime,
  }) : _clock = clock,
       _scheduler = scheduler,
       _save = save,
       _savesValueAtRunTime = savesValueAtRunTime,
       _title = title,
       _body = body;

  final Clock _clock;
  final Scheduler _scheduler;
  final void Function(String title, String body) _save;
  final bool _savesValueAtRunTime;
  final AutosaveDelay _delay = AutosaveDelay();

  String _title;
  String _body;
  ScheduledTask? _pending;

  /// 예약된 저장이 있는가.
  bool get hasPending => _pending?.isActive ?? false;

  /// 편집 칸의 값이 [title]·[body] 로 바뀌었다. 실제로 바뀌지 않았으면 아무것도 하지 않는다.
  void onEdited(String title, String body) {
    if (title == _title && body == _body) {
      return;
    }
    _title = title;
    _body = body;
    // 요청마다 간격 계산에 넣는다 (예약 여부와 상관없음, Q1).
    final delay = _delay.next(_clock.now());
    if (hasPending) {
      return;
    }
    final snapshotTitle = title;
    final snapshotBody = body;
    _pending = _scheduler.after(delay, () {
      _pending = null;
      if (_savesValueAtRunTime) {
        _save(_title, _body);
      } else {
        _save(snapshotTitle, snapshotBody);
      }
    });
  }

  /// 칸의 글을 화면이 바꿨다(다른 곳의 값을 받았다): 저장을 예약하지 않고 기억하는 값만 맞춘다. 예약된 저장은 그대로이고
  /// 실행될 때 이 값을 쓴다 (Q210).
  void rebase(String title, String body) {
    _title = title;
    _body = body;
  }

  /// 닫을 때·다른 할 일로 바뀔 때 (spec §5.2 Q108 [추정], 정책 `closeFlushesPendingAutosave`): 예약된 저장이 있으면 기다리지 않고
  /// 바로 실행한다. 예약이 없으면 아무것도 하지 않는다. 저장을 실행했으면 true. [enabled] 가 false 면 실행하지 않고 예약을 그대로 둔다
  /// (이어서 [dispose] 가 취소한다).
  bool flushNow({bool enabled = closeFlushesPendingAutosave}) {
    final pending = _pending;
    if (!enabled || pending == null || !pending.isActive) {
      return false;
    }
    pending.cancel();
    _pending = null;
    _save(_title, _body);
    return true;
  }

  /// 화면을 닫을 때 등: 예약을 취소한다.
  void dispose() => _pending?.cancel();
}
