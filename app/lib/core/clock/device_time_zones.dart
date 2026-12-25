/// 기기에서 읽은 시간대 이름을 [TimeZones] 로 바꾼다 (00 §8.4, 스프린트 5A 계약 결정 ④: 설정 화면 전까지 앱 시간대 = 기기 시간대).
///
/// 이름을 읽는 일은 `lib/platform/time_zone/` 이 한다. 여기는 순수 변환이라 테스트에서 이름만 넣어 볼 수 있다.
library;

import 'package:timezone/timezone.dart' as tz;

import '../rules/policies/policies.dart';
import 'time_zone_database.dart';
import 'time_zones.dart';

/// 브라우저·안드로이드가 돌려줄 수 있는 옛 IANA 이름 → 지금 이름 (IANA `backward` 의 링크). 앱에 든 시간대 데이터베이스는 옛 이름을 모른다.
const Map<String, String> timeZoneAliases = {
  'UTC': 'Etc/UTC',
  'GMT': 'Etc/GMT',
  // 아래 네 곳은 IANA 가 다른 지역에 합친 이름이라 데이터베이스에는 합친 쪽만 있다.
  'Africa/Asmara': 'Africa/Nairobi',
  'Africa/Asmera': 'Africa/Nairobi',
  'America/Atikokan': 'America/Panama',
  'America/Coral_Harbour': 'America/Panama',
  'Pacific/Chuuk': 'Pacific/Port_Moresby',
  'Pacific/Truk': 'Pacific/Port_Moresby',
  'Pacific/Pohnpei': 'Pacific/Guadalcanal',
  'Pacific/Ponape': 'Pacific/Guadalcanal',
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

/// 읽은 이름 [raw] 를 데이터베이스에 있는 이름으로. 읽지 못했거나(null·빈 글) 모르는 이름이면 [quickAddTimeZoneName] (Q126 의 임시값은 이때만 쓴다).
String resolveTimeZoneName(String? raw) {
  ensureTimeZoneDatabase();
  final name = raw?.trim() ?? '';
  final resolved = timeZoneAliases[name] ?? name;
  return tz.timeZoneDatabase.locations.containsKey(resolved)
      ? resolved
      : quickAddTimeZoneName;
}

/// 기기 시간대 이름 [raw] 로 앱·기기 시간대를 만든다.
TimeZones deviceTimeZones(String? raw) {
  final name = resolveTimeZoneName(raw);
  return NamedTimeZones(appZoneName: name, deviceZoneName: name);
}
