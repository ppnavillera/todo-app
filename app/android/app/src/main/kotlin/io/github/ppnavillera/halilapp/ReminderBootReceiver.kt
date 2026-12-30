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
 *
 * 지난 것이 [MISSED_SEPARATE_MAX] 를 넘으면 안드로이드의 앱당 상한에 걸려 말없이 버려지고 저장 목록에서도 없어진다.
 * 그래서 이른 것은 플러그인이 다시 거는 동안에만 목록에서 빼고 곧바로 되돌려 놓는다. 앱이나 주기 작업이 묶어서 띄운다.
 */
class ReminderBootReceiver : ScheduledNotificationBootReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        var full: String? = null
        if (intent.action in BOOT_ACTIONS) {
            try {
                rewrite(context)
                full = holdBack(context)
            } catch (e: Exception) {
                Log.e(TAG, "rewrite failed: ${e.javaClass.simpleName}")
            }
        }
        try {
            super.onReceive(context, intent)
        } finally {
            // 알람이 울려 목록을 고치는 것은 이 함수가 돌아간 뒤(같은 주 스레드)라, 그 전에 되돌려 놓는다.
            if (full != null) {
                context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit().putString(STORE, full).commit()
            }
        }
    }

    /**
     * 지난 항목이 많으면 늦은 [MISSED_SEPARATE_MAX] 건만 남기고 이른 것을 뺀 목록을 적는다. 되돌릴 원래 목록을 돌려주고,
     * 뺄 것이 없으면 null. 앞으로 울릴 항목과 시각을 읽지 못한 항목은 빼지 않는다.
     */
    private fun holdBack(context: Context): String? {
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        val json = prefs.getString(STORE, null) ?: return null
        val list = JSONArray(json)
        val now = System.currentTimeMillis()
        val past = ArrayList<Pair<Int, Long>>()
        for (i in 0 until list.length()) {
            val item = list.getJSONObject(i)
            val at = instantOf(item.optString("scheduledDateTime"), item.optString("timeZoneName"))
            if (at != null && at <= now) {
                past.add(Pair(i, at))
            }
        }
        if (past.size <= MISSED_SEPARATE_MAX) {
            return null
        }
        val held = past.sortedByDescending { it.second }.drop(MISSED_SEPARATE_MAX).map { it.first }.toHashSet()
        val rest = JSONArray()
        for (i in 0 until list.length()) {
            if (i !in held) {
                rest.put(list.getJSONObject(i))
            }
        }
        if (!prefs.edit().putString(STORE, rest.toString()).commit()) {
            prefs.edit().putString(STORE, json).commit()
            return null
        }
        Log.i(TAG, "held=${held.size}")
        return json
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

    private fun isPast(dateTime: String, zone: String, now: Long): Boolean {
        val at = instantOf(dateTime, zone)
        return at != null && at <= now
    }

    private fun instantOf(dateTime: String, zone: String): Long? = try {
        LocalDateTime.parse(dateTime).atZone(ZoneId.of(zone)).toInstant().toEpochMilli()
    } catch (_: Exception) {
        null
    }

    private companion object {
        const val TAG = "ReminderBoot"
        const val STORE = "scheduled_notifications"
        const val MISSED_BODY = "놓친 할일"

        // policies.dart 의 reminderMissedSeparateMax 와 같은 값 [추정].
        const val MISSED_SEPARATE_MAX = 40
        val BOOT_ACTIONS = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
        )
    }
}
