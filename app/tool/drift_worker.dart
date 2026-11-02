// 웹 drift 워커 소스. 빌드: tool/build_web_db_assets.sh
import 'package:drift/wasm.dart';

void main() => WasmDatabase.workerMainForOpen();
