package io.github.ppnavillera.halilapp

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 기기 IANA 시간대 이름 (lib/platform/time_zone/android/time_zone_android.dart, 00 §8.4).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "io.github.ppnavillera.halilapp/time_zone",
        ).setMethodCallHandler { call, result ->
            if (call.method == "getTimeZone") {
                result.success(TimeZone.getDefault().id)
            } else {
                result.notImplemented()
            }
        }
    }
}
