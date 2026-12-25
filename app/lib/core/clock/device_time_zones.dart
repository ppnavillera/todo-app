/// 기기에서 읽은 시간대 이름을 [TimeZones] 로 바꾼다 (00 §8.4, 스프린트 5A 계약 결정 ④: 설정 화면 전까지 앱 시간대 = 기기 시간대).
///
/// 이름을 읽는 일은 `lib/platform/time_zone/` 이 한다. 여기는 순수 변환이라 테스트에서 이름만 넣어 볼 수 있다.
library;

import 'package:timezone/timezone.dart' as tz;

import 'time_zone_database.dart';
import 'time_zones.dart';

/// 옛 IANA 이름 → 지금 이름 (IANA `backward` 의 링크). 데이터베이스는 옛 이름도 알지만, 새로 저장하는 값은 지금 이름으로 맞춘다.
/// 다른 지역에 합쳐진 이름(`Africa/Asmara` 등)은 바꾸지 않는다.
const Map<String, String> timeZoneAliases = {
  'UTC': 'Etc/UTC',
  'GMT': 'Etc/GMT',
  'America/Buenos_Aires': 'America/Argentina/Buenos_Aires',
  'America/Catamarca': 'America/Argentina/Catamarca',
  'America/Cordoba': 'America/Argentina/Cordoba',
  'America/Jujuy': 'America/Argentina/Jujuy',
  'America/Mendoza': 'America/Argentina/Mendoza',
  'America/Godthab': 'America/Nuuk',
  'America/Indianapolis': 'America/Indiana/Indianapolis',
  'America/Louisville': 'America/Kentucky/Louisville',
  'Asia/Calcutta': 'Asia/Kolkata',
  'Asia/Katmandu': 'Asia/Kathmandu',
  'Asia/Rangoon': 'Asia/Yangon',
  'Asia/Saigon': 'Asia/Ho_Chi_Minh',
  'Atlantic/Faeroe': 'Atlantic/Faroe',
  'Europe/Kiev': 'Europe/Kyiv',
  'Pacific/Enderbury': 'Pacific/Kanton',
};

/// 읽은 이름 [raw] 를 데이터베이스에 있는 이름으로. 읽지 못했거나(null·빈 글) 모르는 이름이면 null.
String? knownTimeZoneName(String? raw) {
  ensureTimeZoneDatabase();
  final name = raw?.trim() ?? '';
  final resolved = timeZoneAliases[name] ?? name;
  return tz.timeZoneDatabase.locations.containsKey(resolved) ? resolved : null;
}

/// 이름 없이 시차 [offset] 만 아는 시간대 (서머타임을 모른다). 이 이름은 저장하지 않는다.
tz.Location fixedOffsetZone(Duration offset) {
  final minutes = offset.inMinutes;
  final sign = minutes < 0 ? '-' : '+';
  String two(int v) => v.toString().padLeft(2, '0');
  final label = '$sign${two(minutes.abs() ~/ 60)}:${two(minutes.abs() % 60)}';
  return tz.Location(label, const [], const [], [
    tz.TimeZone(offset, isDst: false, abbreviation: label),
  ]);
}

/// 기기에서 읽은 시간대. 앱 시간대와 기기 시간대가 같다 (결정 ④).
class DeviceTimeZones implements TimeZones {
  const DeviceTimeZones(this.appZone, {required this.storableName});

  @override
  final tz.Location appZone;

  @override
  tz.Location get deviceZone => appZone;

  /// 새 할 일의 `time_zone` 에 적어도 되는 이름. 기기 이름을 모르면 null 이고, 그때는 적지 않는다
  /// (`time_zone` 이 없으면 기기 시간대를 따른다). 이미 저장된 `time_zone` 은 어느 경우에도 바꾸지 않는다.
  final String? storableName;
}

/// 기기 시간대 이름 [raw] 로 앱·기기 시간대를 만든다. 이름을 모르면 서울이 아니라 기기의 지금 시차 [offsetNow] 를 쓴다.
/// [offsetNow] 는 부르는 쪽이 기기 시계에서 읽어 넘긴다.
DeviceTimeZones deviceTimeZones(String? raw, {required Duration offsetNow}) {
  final name = knownTimeZoneName(raw);
  return DeviceTimeZones(
    name == null ? fixedOffsetZone(offsetNow) : tz.getLocation(name),
    storableName: name,
  );
}
