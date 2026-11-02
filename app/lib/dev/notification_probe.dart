import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// 0단계 위험 확인: 안드로이드 정확한 알람·알림 권한 흐름 (B-flutter.md §6, §4.1).
///
/// - 알림 권한(안드로이드 13+)을 묻고, 거부됐을 때의 상태를 본다.
/// - 정확한 알람 권한(안드로이드 12+ 설정 화면)을 열고, 돌아왔을 때 상태가 바뀌는지 본다.
/// - 정확한 알람이 없으면 부정확 알람으로 내려가 예약하고 안내한다 (B-flutter §4.1).
/// 웹 알림은 5단계에서 만든다.
class NotificationProbePage extends StatefulWidget {
  const NotificationProbePage({super.key});

  @override
  State<NotificationProbePage> createState() => _NotificationProbePageState();
}

class _NotificationProbePageState extends State<NotificationProbePage> {
  static const AndroidNotificationDetails _details = AndroidNotificationDetails(
    'probe_reminder',
    '할 일 알림 (확인용)',
    channelDescription: '0단계 알림 확인',
    importance: Importance.high,
    priority: Priority.high,
  );

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  late final AppLifecycleListener _lifecycle;

  bool _ready = false;
  bool? _notificationsEnabled;
  bool? _canExact;
  int _pending = 0;
  int _nextId = 1;
  final List<String> _log = [];

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  void initState() {
    super.initState();
    // 권한 설정 화면에서 돌아오면 상태를 다시 읽는다.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    if (!kIsWeb) {
      _init();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _addLog('알림을 눌러 앱으로 돌아옴 (id ${response.id})'),
    );
    if (!mounted) {
      return;
    }
    setState(() => _ready = true);
    await _refresh();
  }

  Future<void> _refresh() async {
    if (!_ready) {
      return;
    }
    final android = _android;
    final enabled = await android?.areNotificationsEnabled();
    final canExact = await android?.canScheduleExactNotifications();
    final pending = await _plugin.pendingNotificationRequests();
    if (!mounted) {
      return;
    }
    setState(() {
      _notificationsEnabled = enabled;
      _canExact = canExact;
      _pending = pending.length;
    });
  }

  void _addLog(String line) {
    if (!mounted) {
      return;
    }
    setState(() => _log.insert(0, '${_clock(DateTime.now())}  $line'));
  }

  static String _clock(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  Future<void> _requestNotifications() async {
    final granted = await _android?.requestNotificationsPermission();
    _addLog('알림 권한 요청 결과: ${granted ?? '알 수 없음'}');
    await _refresh();
  }

  Future<void> _requestExact() async {
    final granted = await _android?.requestExactAlarmsPermission();
    _addLog('정확한 알람 권한 요청 결과: ${granted ?? '알 수 없음'}');
    await _refresh();
  }

  Future<void> _showNow() async {
    await _plugin.show(
      id: _nextId++,
      title: '할일앱 알림 확인',
      body: '바로 보낸 알림 ${_clock(DateTime.now())}',
      notificationDetails: const NotificationDetails(android: _details),
    );
    _addLog('바로 알림 보냄');
  }

  Future<void> _schedule(Duration after) async {
    final canExact = await _android?.canScheduleExactNotifications() ?? false;
    final mode =
        canExact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    final at = DateTime.now().add(after);
    await _plugin.zonedSchedule(
      id: _nextId++,
      scheduledDate: tz.TZDateTime.now(tz.UTC).add(after),
      notificationDetails: const NotificationDetails(android: _details),
      androidScheduleMode: mode,
      title: '할일앱 예약 알림 (${canExact ? '정확' : '부정확'})',
      body: '예약한 시각 ${_clock(at)} — 실제로 울린 시각과 비교',
    );
    _addLog(
      '${after.inSeconds}초 뒤(${_clock(at)}) 예약 — '
      '${canExact ? '정확한 알람' : '정확한 알람 권한이 없어 부정확 알람으로 예약. 늦게 울릴 수 있음'}',
    );
    await _refresh();
  }

  Future<void> _cancelAll() async {
    await _plugin.cancelAll();
    _addLog('예약·표시 알림 모두 취소');
    await _refresh();
  }

  static String _yesNo(bool? v) => v == null ? '알 수 없음' : (v ? '예' : '아니오');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (kIsWeb) {
      return Scaffold(
        appBar: AppBar(title: const Text('0단계 · 알림·정확한 알람')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('안드로이드 전용 확인입니다. 웹 알림은 5단계에서 만듭니다 (B-flutter §4.1).'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('0단계 · 알림·정확한 알람'),
        actions: [IconButton(tooltip: '상태 다시 읽기', icon: const Icon(Icons.refresh), onPressed: _refresh)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('지금 상태', style: theme.textTheme.titleMedium),
          Text('알림 허용: ${_yesNo(_notificationsEnabled)}'),
          Text('정확한 알람 가능: ${_yesNo(_canExact)}'),
          Text('예약된 알림: $_pending개'),
          if (_canExact == false)
            Text(
              '정확한 알람 권한이 없어 예약 알림이 늦게 울릴 수 있습니다.',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: _ready ? _requestNotifications : null,
                child: const Text('1. 알림 권한 요청'),
              ),
              FilledButton(
                onPressed: _ready ? _requestExact : null,
                child: const Text('2. 정확한 알람 권한 설정 열기'),
              ),
              OutlinedButton(onPressed: _ready ? _showNow : null, child: const Text('바로 알림')),
              OutlinedButton(
                onPressed: _ready ? () => _schedule(const Duration(seconds: 10)) : null,
                child: const Text('10초 뒤 예약'),
              ),
              OutlinedButton(
                onPressed: _ready ? () => _schedule(const Duration(minutes: 1)) : null,
                child: const Text('1분 뒤 예약'),
              ),
              OutlinedButton(onPressed: _ready ? _cancelAll : null, child: const Text('모두 취소')),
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
