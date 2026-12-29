import 'package:flutter/foundation.dart';

import '../core/clock/clock.dart';
import '../core/clock/device_time_zones.dart';
import '../core/clock/time_zones.dart';
import '../core/rules/policies/policies.dart';
import '../core/rules/time/wall_clock.dart';

/// 앱이 쓰는 시간대 (00 §8.4, 5A 계약 결정 ④: 설정 화면 전까지 앱 시간대 = 기기 시간대). 로그인한 사용자 묶음에 하나다.
///
/// 읽기([refresh])는 비동기라 첫 화면은 읽기 전에 그려질 수 있다. 그동안과 이름을 모르는 동안 [today] 는 기기 시계의 달력이고
/// [zones] 는 기기의 지금 시차다. 읽은 값이 바뀌면 알린다.
class AppTimeZones extends ChangeNotifier {
  AppTimeZones({required this.clock, Future<String?> Function()? readName})
    : _readName = readName;

  final Clock clock;
  final Future<String?> Function()? _readName;

  String? _name;
  Future<void>? _reading;
  bool _disposed = false;

  /// 기기 시간대를 다시 읽는다. 읽지 못하면 앞에서 읽은 이름을 그대로 둔다.
  Future<void> refresh() => _reading = _read();

  Future<void> _read() async {
    String? name;
    try {
      name = (await _readName?.call())?.trim();
    } on Object {
      name = null;
    }
    if (_disposed || name == null || name.isEmpty || name == _name) {
      return;
    }
    _name = name;
    notifyListeners();
  }

  DeviceTimeZones get _device =>
      deviceTimeZones(_name, offsetNow: clock.now().timeZoneOffset);

  /// 저장할 수 있는 기기 시간대 이름. 모르면 null.
  String? get storableName => _device.storableName;

  /// 규칙과 화면에 넘기는 시간대.
  TimeZones get zones => _device;

  /// 앱 시간대의 오늘 0시 (벽시계 값).
  DateTime get today {
    final now = clock.now();
    final device = _device;
    // 이름을 모르면 시차만 아는 시간대보다 기기 달력이 정확하다 (서머타임).
    return device.storableName == null
        ? DateTime.utc(now.year, now.month, now.day)
        : startOfDay(wallOf(now, device.appZone));
  }

  /// 날짜를 새로 적는 할 일의 `time_zone`. 이미 저장된 값이 있는 할 일에는 쓰지 않는다 (00 §8.4).
  ///
  /// - 기기 이름을 알면 그 이름.
  /// - 읽지 못했으면 [quickAddTimeZoneName] (5A 계약 1장 「임시값은 읽기 실패 때만」).
  /// - 읽었지만 모르는 이름이면 null: 다른 지역 이름을 대신 적지 않는다.
  Future<String?> timeZoneForNewSchedule() async {
    await (_reading ?? refresh());
    return _name == null ? quickAddTimeZoneName : _device.storableName;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
