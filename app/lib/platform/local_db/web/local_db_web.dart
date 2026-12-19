import 'package:drift/wasm.dart';

/// 웹: drift 가 저장소를 고른 결과를 받아, 메모리로 내려갔으면 [onInMemory] 를 부른다.
/// 브라우저 기능이 막혀 영속 저장을 못 쓸 때(IndexedDB·OPFS·작업자 없음 등) `inMemory` 가 골라진다.
void Function(Object?)? webStorageResultHandler(void Function() onInMemory) =>
    (result) {
      if (result is WasmDatabaseResult &&
          result.chosenImplementation == WasmStorageImplementation.inMemory) {
        onInMemory();
      }
    };
