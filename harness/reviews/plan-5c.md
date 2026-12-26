# 5C 구현 계획: 알림이 실제로 울리기 (ITEM-180~184)

- 작성 2026-12-26 (읽기만. 빌드·시험·기기 실행 없음). 근거: 승인된 `harness/contracts/sprint-5C.md`, `sprint-5b-wire` 의 `0bf2ba2`, 플러그인 소스 `flutter_local_notifications 22.3.3`(이하 FLN), `workmanager_android 0.10.9`, 안드로이드 공식 문서.
- 앱 파일의 줄 번호는 `0bf2ba2` 기준이다. **main 과 합친 뒤 다시 찾는다.**
- 표시: **[확인]** = 코드·문서에서 읽음(동작은 돌려 보지 않음) / **[짐작]** = 근거가 약함 / **[확인 필요]** = 기기에서 봐야 앎.
- 계약과 부딪히거나 계약에 없는 것은 7장에 모았다. 이 문서는 계약을 바꾸지 않는다.

줄임말: `FLN.java` = `android/src/main/java/com/dexterous/flutterlocalnotifications/FlutterLocalNotificationsPlugin.java`, 「대기 목록」 = 플러그인이 `SharedPreferences` 에 적어 두는 예약 목록(`pendingNotificationRequests` 가 돌려주는 것), 「맞추기」 = 계획과 대기 목록을 견줘 예약·취소하는 일.

## 1. 먼저 알아야 할 사실 다섯

1. **대기 목록은 시스템 알람이 아니다.** `FLN.java:1629` 는 저장해 둔 목록만 읽는다. 강제 종료나 정확한 알람 권한 회수로 시스템 알람이 사라져도 목록에는 남는다. 「목록에 있으니 넘어간다」로 만들면 영영 안 울린다. [확인]
2. **대기 목록의 항목은 울린 뒤에 지워진다.** 받는 쪽은 알림을 띄우고(`ScheduledNotificationReceiver.java`) 반복이 아니면 지운다(`FLN.java:261~263`). 그래서 「목록에 있는데 시각이 지남」 = 아직 안 울림이다. 놓친 알림을 가리는 기록으로 쓸 수 있다. 예외는 3장. [확인]
3. **켤 때 플러그인은 지난 예약도 다시 건다.** `rescheduleNotifications`(`FLN.java:233~250`)에 지난 시각을 거르는 코드가 없다. 지난 시각의 알람은 바로 울린다(AlarmManager 문서 `set`: 「trigger time is in the past, the alarm will be triggered immediately」). 즉 아무것도 안 하면 **본문 없는 보통 알림**이 켠 직후 뜬다. [확인. `setExactAndAllowWhileIdle` 도 같은지는 확인 필요]
4. **대기 목록이 돌려주는 값은 id·제목·본문·payload 뿐이다**(`FLN.java:1636~1640`). 시각과 정확/부정확은 알 수 없으니 payload 에 넣는다.
5. **주기 작업은 네트워크가 있어야 돌고**(`periodic_registration.dart:57`), 세션이 없거나 오류면 당겨오기 전에 끝난다(`background_pull.dart:98~103`).

## 2. 안 울리거나 두 번 울릴 길

「시험」의 U 번호는 4장, 「기기」의 D 번호는 5장이다.

