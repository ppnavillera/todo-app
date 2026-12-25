import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/local/local_store.dart';

/// Pro 사용 중인가 (spec §1·§4.1). 로컬 `entitlements` 를 지켜본다: 이 기기에서 바꾼 것도, 당겨온 것도 여기로 온다.
/// 읽기 전에는 무료다.
class AppPro extends ValueNotifier<bool> {
  AppPro(this._store) : super(false);

  final LocalStore _store;
  StreamSubscription<Object?>? _rows;

  void watch() {
    _rows ??= _store.watchRows('entitlements').listen((rows) {
      value = rows.any((row) => row['plan'] == 'pro');
    });
  }

  @override
  void dispose() {
    unawaited(_rows?.cancel());
    super.dispose();
  }
}
