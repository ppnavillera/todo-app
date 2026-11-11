import 'dart:math';

/// 클라이언트가 만드는 ID (UUID v4, spec §7.1 ID·00 §2.1 `id`). 규칙 코드가 아니라 데이터 층에서 만든다.
typedef IdGenerator = String Function();

/// 안전한 난수로 UUID v4 를 만드는 생성기. `uuid` 패키지를 쓰지 않는다 (CLAUDE.md §8).
IdGenerator secureUuidGenerator([Random? random]) {
  final rng = random ?? Random.secure();
  return () => uuidV4(rng);
}

/// 8-4-4-4-12 모양, 3번째 묶음이 `4`, 4번째 묶음이 `8`·`9`·`a`·`b` 로 시작한다.
String uuidV4(Random random) {
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int from, int to) => bytes.sublist(from, to).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}
