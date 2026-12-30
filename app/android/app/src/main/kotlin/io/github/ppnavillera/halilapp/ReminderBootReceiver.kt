package io.github.ppnavillera.halilapp

import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import java.time.LocalDateTime
import java.time.ZoneId
import org.json.JSONArray

/**
 * 「놓친 할일」 (spec §5.10.5 뒤, ITEM-524). 켜진 뒤 플러그인이 예약을 다시 걸기 전에 저장된 목록을 고친다.
 * flutter_local_notifications 22.3.3 의 저장 모양에 기댄다(pubspec 에서 판 고정).
 * 지난 항목의 본문과, 정확한 알람 권한이 없을 때의 방식만 바꾼다. 읽지 못하면 아무것도 쓰지 않는다.
 */
class ReminderBootReceiver : ScheduledNotificationBootReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action in BOOT_ACTIONS) {
            try {
                rewrite(context)
            } catch (e: Exception) {
                Log.e(TAG, "rewrite failed: ${e.javaClass.simpleName}")
            }
        }
        super.onReceive(context, intent)
    }

    private fun rewrite(context: Context) {
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        val json = prefs.getString(STORE, null) ?: return
        val list = JSONArray(json)
        val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
        val now = System.currentTimeMillis()
        var missed = 0
        var downgraded = 0
        for (i in 0 until list.length()) {
            val item = list.getJSONObject(i)
            if (isPast(item.optString("scheduledDateTime"), item.optString("timeZoneName"), now)) {
                item.put("body", MISSED_BODY)
                missed++
            }
            if (!canExact && item.optString("scheduleMode").let { it == "exact" || it == "exactAllowWhileIdle" || it == "alarmClock" }) {
                item.put("scheduleMode", "inexactAllowWhileIdle")
                downgraded++
            }
        }
        if (missed > 0 || downgraded > 0) {
            prefs.edit().putString(STORE, list.toString()).apply()
        }
        Log.i(TAG, "items=${list.length()} missed=$missed downgraded=$downgraded")
    }

    private fun isPast(dateTime: String, zone: String, now: Long): Boolean = try {
        LocalDateTime.parse(dateTime).atZone(ZoneId.of(zone)).toInstant().toEpochMilli() <= now
    } catch (_: Exception) {
        false
    }

    private companion object {
        const val TAG = "ReminderBoot"
        const val STORE = "scheduled_notifications"
        const val MISSED_BODY = "놓친 할일"
        val BOOT_ACTIONS = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
        )
    }
}
