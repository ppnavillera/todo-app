/// 0단계 위험 확인: 포그라운드 서비스 1초 갱신 진행 알림 (B-flutter.md §6, §4.2).
///
/// - 상태는 시각 기록으로만 둔다(§4.2): 시작 시각, 쌓인 집중 시간, 지금 구간 시작 시각.
///   경과는 매 틱 "지금 − 기록"으로 계산하므로 틱이 밀려도 값은 맞다.
/// - 알림에는 경과 시간과 "틱 수 / 경과 초"를 같이 적어 1초 갱신이 밀리는지 본다.
/// - 알림 버튼: 일시정지·재개·끝내기.
/// 집중 타이머 규칙(§5.14)은 2단계 core/rules/focus 에서 만든다.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

const int _serviceId = 300;
const NotificationButton _pauseButton = NotificationButton(id: 'pause', text: '일시정지');
const NotificationButton _resumeButton = NotificationButton(id: 'resume', text: '재개');
const NotificationButton _stopButton = NotificationButton(id: 'stop', text: '끝내기');

/// 앱 시작 때 한 번 부른다 (main).
void initForegroundServiceProbe() {
  if (kIsWeb) {
    return;
  }
  FlutterForegroundTask.initCommunicationPort();
}

@pragma('vm:entry-point')
void startFocusProbeTask() {
  FlutterForegroundTask.setTaskHandler(FocusProbeTaskHandler());
}

/// 서비스 쪽 isolate 에서 돈다.
class FocusProbeTaskHandler extends TaskHandler {
  DateTime? _segmentStart;
  Duration _accumulated = Duration.zero;
  int _ticks = 0;
  DateTime _startedAt = DateTime.now();

  bool get _paused => _segmentStart == null;

  Duration _elapsed(DateTime now) =>
      _accumulated + (_segmentStart == null ? Duration.zero : now.difference(_segmentStart!));

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    _startedAt = timestamp;
    _segmentStart = timestamp;
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _ticks++;
    _publish(timestamp);
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    FlutterForegroundTask.sendDataToMain({'stopped': true, 'timeout': isTimeout});
  }

  @override
  void onNotificationButtonPressed(String id) {
    final now = DateTime.now();
    switch (id) {
      case 'pause' when !_paused:
        _accumulated = _elapsed(now);
        _segmentStart = null;
      case 'resume' when _paused:
        _segmentStart = now;
      case 'stop':
        FlutterForegroundTask.stopService();
        return;
    }
    _publish(now);
  }

  @override
  void onReceiveData(Object data) {
    if (data is String) {
      onNotificationButtonPressed(data);
    }
  }

  void _publish(DateTime now) {
    final elapsed = _elapsed(now);
    final wallSeconds = now.difference(_startedAt).inSeconds;
    final text = '${formatElapsed(elapsed)} · 틱 $_ticks / 지난 $wallSeconds초';
    FlutterForegroundTask.updateService(
      notificationTitle: _paused ? '일시정지 (확인용)' : '집중 중 (확인용)',
      notificationText: text,
      notificationButtons: [_paused ? _resumeButton : _pauseButton, _stopButton],
    );
    FlutterForegroundTask.sendDataToMain({
      'elapsedMs': elapsed.inMilliseconds,
      'ticks': _ticks,
      'wallSeconds': wallSeconds,
      'paused': _paused,
    });
  }
}

/// mm:ss (1시간 이상이면 h:mm:ss).
String formatElapsed(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

class ForegroundServiceProbePage extends StatefulWidget {
  const ForegroundServiceProbePage({super.key});

  @override
  State<ForegroundServiceProbePage> createState() => _ForegroundServiceProbePageState();
}

class _ForegroundServiceProbePageState extends State<ForegroundServiceProbePage> {
  bool _running = false;
  String _permission = '확인 전';
  Map<Object?, Object?> _last = const {};
  final List<String> _log = [];

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      return;
    }
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'probe_focus',
        channelName: '집중 타이머 (확인용)',
        channelDescription: '0단계 포그라운드 서비스 확인',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(1000),
        allowWakeLock: true,
      ),
    );
    FlutterForegroundTask.addTaskDataCallback(_onTaskData);
    _refresh();
  }

  @override
  void dispose() {
    if (!kIsWeb) {
      FlutterForegroundTask.removeTaskDataCallback(_onTaskData);
    }
    super.dispose();
  }

  void _onTaskData(Object data) {
    if (data is! Map || !mounted) {
      return;
    }
    if (data['stopped'] == true) {
      _addLog('서비스 끝남${data['timeout'] == true ? ' (시간 초과로 시스템이 멈춤)' : ''}');
      setState(() => _running = false);
      return;
    }
    setState(() {
      _running = true;
      _last = data;
    });
  }

  Future<void> _refresh() async {
    final running = await FlutterForegroundTask.isRunningService;
    final permission = await FlutterForegroundTask.checkNotificationPermission();
    if (!mounted) {
      return;
    }
    setState(() {
      _running = running;
      _permission = permission.name;
    });
  }

  void _addLog(String line) {
    if (!mounted) {
      return;
    }
    final t = DateTime.now();
    setState(() => _log.insert(0, '${t.hour}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}  $line'));
  }

  Future<void> _requestPermission() async {
    final result = await FlutterForegroundTask.requestNotificationPermission();
    _addLog('알림 권한 요청 결과: ${result.name}');
    await _refresh();
  }

  Future<void> _start() async {
    final result = await FlutterForegroundTask.startService(
      serviceId: _serviceId,
      serviceTypes: const [ForegroundServiceTypes.specialUse],
      notificationTitle: '집중 중 (확인용)',
      notificationText: '00:00',
      notificationButtons: const [_pauseButton, _stopButton],
      callback: startFocusProbeTask,
    );
    _addLog(switch (result) {
      ServiceRequestSuccess() => '서비스 시작',
      ServiceRequestFailure(:final error) => '서비스 시작 실패: $error',
    });
    await _refresh();
  }

  Future<void> _stop() async {
    final result = await FlutterForegroundTask.stopService();
    _addLog(switch (result) {
      ServiceRequestSuccess() => '서비스 멈춤',
      ServiceRequestFailure(:final error) => '서비스 멈춤 실패: $error',
    });
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (kIsWeb) {
      return Scaffold(
        appBar: AppBar(title: const Text('0단계 · 포그라운드 서비스')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('안드로이드 전용 확인입니다. 웹은 탭 안 타이머를 씁니다 (B-flutter §4.2).'),
        ),
      );
    }
    final elapsedMs = _last['elapsedMs'];
    final elapsed = elapsedMs is int ? formatElapsed(Duration(milliseconds: elapsedMs)) : '—';
    return Scaffold(
      appBar: AppBar(title: const Text('0단계 · 포그라운드 서비스')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('지금 상태', style: theme.textTheme.titleMedium),
          Text('서비스: ${_running ? '돌아가는 중' : '멈춤'} · 알림 권한: $_permission'),
          Text(
            '경과 $elapsed · 틱 ${_last['ticks'] ?? '—'} / 지난 ${_last['wallSeconds'] ?? '—'}초'
            '${_last['paused'] == true ? ' · 일시정지' : ''}',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(onPressed: _requestPermission, child: const Text('1. 알림 권한 요청')),
              FilledButton(onPressed: _running ? null : _start, child: const Text('2. 시작')),
              OutlinedButton(
                onPressed: _running ? () => FlutterForegroundTask.sendDataToTask('pause') : null,
                child: const Text('일시정지'),
              ),
              OutlinedButton(
                onPressed: _running ? () => FlutterForegroundTask.sendDataToTask('resume') : null,
                child: const Text('재개'),
              ),
              OutlinedButton(onPressed: _running ? _stop : null, child: const Text('끝내기')),
            ],
          ),
          const SizedBox(height: 16),
          Text('기록 (새 것이 위)', style: theme.textTheme.titleMedium),
          SelectableText(_log.isEmpty ? '아직 없음' : _log.join('\n')),
        ],
      ),
    );
  }
}
