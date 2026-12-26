package com.appguilherme.orva.reminders

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.os.Build
import com.appguilherme.orva.MainActivity
import com.appguilherme.orva.R
import java.util.Calendar
import java.util.Locale

const val REMINDER_ACTION = "com.appguilherme.orva.action.REMINDER"
private const val REMINDER_REQUEST_CODE = 4201
private const val CHANNEL_ID = "orva_reminders"
private const val PREFS_NAME = "orva_reminders"
private const val KEY_ENABLED = "enabled"
private const val KEY_TRIGGER = "trigger_at_millis"
private const val KEY_MINUTE = "minute"
private const val KEY_WEEKDAYS = "active_weekdays"
private const val KEY_PAUSED_UNTIL = "paused_until"
private const val DEFAULT_MINUTE = 9 * 60
private val DATE_PATTERN = Regex("^\\d{4}-\\d{2}-\\d{2}$")

/**
 * Opt-in local reminder. Inexact alarm (no exact-alarm permission) that opens
 * nothing but a generic notification: no task, mood or health data is included.
 *
 * The schedule policy (local time, active weekdays and pause end) is stored in
 * native SharedPreferences so [ReminderBootReceiver] can rebuild the alarm after
 * a reboot without loading Flutter or opening the database.
 */
object OrvaReminderScheduler {
    fun schedule(
        context: Context,
        triggerAtMillis: Long,
        minute: Int = DEFAULT_MINUTE,
        activeWeekdays: List<Int>? = null,
        pausedUntil: String? = null,
    ) {
        val safeMinute = minute.coerceIn(0, 1439)
        val days = activeWeekdays
            ?.filter { it in 1..7 }
            ?.distinct()
            ?.sorted()
            ?.takeIf { it.isNotEmpty() }
            ?: (1..7).toList()
        val cleanPause = pausedUntil?.takeIf { DATE_PATTERN.matches(it) }.orEmpty()
        prefs(context).edit()
            .putBoolean(KEY_ENABLED, true)
            .putLong(KEY_TRIGGER, triggerAtMillis)
            .putInt(KEY_MINUTE, safeMinute)
            .putString(KEY_WEEKDAYS, days.joinToString(","))
            .putString(KEY_PAUSED_UNTIL, cleanPause)
            .apply()
        setAlarm(context, triggerAtMillis)
    }

    fun cancel(context: Context) {
        prefs(context).edit().clear().apply()
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        manager.cancel(pendingIntent(context))
    }

    /** Re-arms the stored reminder after BOOT_COMPLETED. */
    fun rescheduleOnBoot(context: Context) {
        val p = prefs(context)
        if (!p.getBoolean(KEY_ENABLED, false)) return
        if (!hasNotificationPermission(context)) return
        val now = System.currentTimeMillis()
        val saved = p.getLong(KEY_TRIGGER, 0L)
        val trigger = if (saved > now) {
            saved
        } else {
            nextTrigger(
                nowMillis = now,
                minute = p.getInt(KEY_MINUTE, DEFAULT_MINUTE),
                weekdays = parseDays(p.getString(KEY_WEEKDAYS, null)),
                pausedUntil = p.getString(KEY_PAUSED_UNTIL, null),
                startDayOffset = 0,
            )
        } ?: return
        p.edit().putLong(KEY_TRIGGER, trigger).apply()
        setAlarm(context, trigger)
    }

    /** Keeps the opt-in reminder alive after a notification is delivered. */
    fun rescheduleAfterDelivery(context: Context) {
        val p = prefs(context)
        if (!p.getBoolean(KEY_ENABLED, false)) return
        if (!hasNotificationPermission(context)) return
        val now = System.currentTimeMillis()
        val trigger = nextTrigger(
            nowMillis = now,
            minute = p.getInt(KEY_MINUTE, DEFAULT_MINUTE),
            weekdays = parseDays(p.getString(KEY_WEEKDAYS, null)),
            pausedUntil = p.getString(KEY_PAUSED_UNTIL, null),
            startDayOffset = 1,
        ) ?: return
        p.edit().putLong(KEY_TRIGGER, trigger).apply()
        setAlarm(context, trigger)
    }

    fun hasNotificationPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < 33) return true
        return context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun setAlarm(context: Context, triggerAtMillis: Long) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = pendingIntent(context)
        manager.cancel(pending)
        try {
            manager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pending,
            )
        } catch (_: SecurityException) {
            manager.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pending)
        }
    }

    private fun pendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            action = REMINDER_ACTION
        }
        return PendingIntent.getBroadcast(
            context,
            REMINDER_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun parseDays(raw: String?): Set<Int> {
        val parsed = raw
            ?.split(",")
            ?.mapNotNull { it.trim().toIntOrNull() }
            ?.filter { it in 1..7 }
            ?.toSet()
            .orEmpty()
        return parsed.ifEmpty { (1..7).toSet() }
    }

    /**
     * Next local occurrence at [minute] on an active weekday, after
     * [nowMillis], skipping days up to [pausedUntil] (inclusive). Matches the
     * Dart policy in `lib/core/domain/reminder_schedule.dart`.
     */
    private fun nextTrigger(
        nowMillis: Long,
        minute: Int,
        weekdays: Set<Int>,
        pausedUntil: String?,
        startDayOffset: Int,
    ): Long? {
        val safeMinute = minute.coerceIn(0, 1439)
        val cal = Calendar.getInstance()
        cal.timeInMillis = nowMillis
        cal.add(Calendar.DAY_OF_YEAR, startDayOffset)
        cal.set(Calendar.HOUR_OF_DAY, safeMinute / 60)
        cal.set(Calendar.MINUTE, safeMinute % 60)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        if (cal.timeInMillis <= nowMillis) {
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }
        val pause = parseDate(pausedUntil)
        if (pause != null) {
            val afterPause = (pause.clone() as Calendar).apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, safeMinute / 60)
                set(Calendar.MINUTE, safeMinute % 60)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (pausedUntil != null && formatDate(cal) <= pausedUntil) {
                cal.timeInMillis = afterPause.timeInMillis
            }
        }
        for (offset in 0 until 14) {
            val date = formatDate(cal)
            val day = dartWeekday(cal)
            if ((pausedUntil == null || date > pausedUntil) &&
                day in weekdays &&
                cal.timeInMillis > nowMillis
            ) {
                return cal.timeInMillis
            }
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }
        return null
    }

    private fun parseDate(key: String?): Calendar? {
        if (key == null || !DATE_PATTERN.matches(key)) return null
        val parts = key.split("-")
        val year = parts[0].toIntOrNull() ?: return null
        val month = parts[1].toIntOrNull() ?: return null
        val day = parts[2].toIntOrNull() ?: return null
        if (month !in 1..12 || day !in 1..31) return null
        return try {
            Calendar.getInstance().apply {
                isLenient = false
                clear()
                set(year, month - 1, day)
                timeInMillis
            }
        } catch (_: IllegalArgumentException) {
            null
        }
    }

    private fun formatDate(cal: Calendar): String =
        String.format(
            Locale.US,
            "%04d-%02d-%02d",
            cal.get(Calendar.YEAR),
            cal.get(Calendar.MONTH) + 1,
            cal.get(Calendar.DAY_OF_MONTH),
        )

    /** Dart weekday convention: Monday = 1 ... Sunday = 7. */
    private fun dartWeekday(cal: Calendar): Int {
        val day = cal.get(Calendar.DAY_OF_WEEK)
        return if (day == Calendar.SUNDAY) 7 else day - 1
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != REMINDER_ACTION) return
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Orva",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply { description = "Lembretes opcionais do Orva." }
            manager.createNotificationChannel(channel)
        }
        if (!OrvaReminderScheduler.hasNotificationPermission(context)) return
        val open = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            REMINDER_REQUEST_CODE,
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_orva)
            .setContentTitle("Orva")
            .setContentText("Um passo real, quando fizer sentido.")
            .setContentIntent(contentIntent)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .build()
        manager.notify(REMINDER_REQUEST_CODE, notification)
        OrvaReminderScheduler.rescheduleAfterDelivery(context)
    }
}

class ReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            OrvaReminderScheduler.rescheduleOnBoot(context)
        }
    }
}
