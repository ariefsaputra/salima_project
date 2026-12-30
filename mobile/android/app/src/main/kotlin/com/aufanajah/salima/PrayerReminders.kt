package com.aufanajah.salima

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray

/**
 * Pengingat sebelum waktu salat, yang tetap berjalan saat aplikasi tertutup.
 *
 * Seluruh jadwal disimpan, tetapi hanya alarm terdekat yang dipasang. Setiap
 * alarm yang berbunyi memasang alarm berikutnya.
 */
class PrayerReminders(private val context: Context) {
    private val prefs = context.getSharedPreferences("prayer_reminders", Context.MODE_PRIVATE)
    private val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    private val notifications =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    /** False juga jika pengguna hanya mematikan kategori pengingat salat. */
    val notificationsAllowed: Boolean
        get() = notifications.areNotificationsEnabled() &&
            (
                Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                    notifications.getNotificationChannel(CHANNEL)?.importance !=
                    NotificationManager.IMPORTANCE_NONE
            )

    /** Tanpa izin ini (Android 12 ke atas), alarm bisa terlambat. */
    val exactAllowed: Boolean
        get() = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()

    /** Mengganti seluruh jadwal. Daftar kosong mematikan pengingat. */
    fun replace(prayers: List<Map<String, Any>>) {
        prefs.edit().putString(KEY_PRAYERS, JSONArray(prayers).toString()).apply()
        if (prayers.isEmpty()) notifications.cancel(NOTIFICATION_ID)
        update()
    }

    /**
     * Menampilkan pengingat yang sudah waktunya, lalu memasang alarm berikutnya.
     * Aman dipanggil kapan saja, berapa kali pun.
     */
    fun update(now: Long = System.currentTimeMillis()) {
        val stored = JSONArray(prefs.getString(KEY_PRAYERS, "[]"))
        val prayers = (0 until stored.length())
            .map { stored.getJSONObject(it) }
            .map { Prayer(it.getLong("at"), it.getString("name"), it.getString("detail")) }
            .sortedBy { it.at }

        // Salat yang waktunya sudah masuk dilewati, misalnya setelah HP mati lama.
        val due = prayers.firstOrNull { now < it.at && now >= it.at - LEAD_MS }
        if (due != null && due.at > prefs.getLong(KEY_SHOWN, 0)) {
            show(due, now)
            prefs.edit().putLong(KEY_SHOWN, due.at).apply()
        }

        val alarm = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, PrayerReminderReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val next = prayers.firstOrNull { it.at - LEAD_MS > now }
        when {
            next == null -> alarms.cancel(alarm)
            exactAllowed -> alarms.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                next.at - LEAD_MS,
                alarm,
            )
            else -> alarms.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                next.at - LEAD_MS,
                alarm,
            )
        }
    }

    private fun show(prayer: Prayer, now: Long) {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    "Pengingat salat",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply { description = "Muncul 10 menit sebelum waktu salat" },
            )
            // Hilang saat waktunya masuk, karena "10 menit lagi" tidak benar lagi.
            Notification.Builder(context, CHANNEL).setTimeoutAfter(prayer.at - now)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        // Dihitung saat tampil: alarm bisa terlambat karena penghemat baterai.
        val minutes = (prayer.at - now + MINUTE_MS - 1) / MINUTE_MS
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
        notifications.notify(
            NOTIFICATION_ID,
            builder
                .setSmallIcon(R.drawable.ic_prayer_reminder)
                .setColor(0xFF174E40.toInt())
                .setContentTitle("$minutes menit lagi waktu ${prayer.name}")
                .setContentText(prayer.detail)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setContentIntent(
                    open?.let {
                        PendingIntent.getActivity(context, 0, it, PendingIntent.FLAG_IMMUTABLE)
                    },
                )
                .build(),
        )
    }

    private class Prayer(val at: Long, val name: String, val detail: String)

    companion object {
        const val CHANNEL = "prayer_reminder"
        const val NOTIFICATION_ID = 1001
        private const val KEY_PRAYERS = "prayers"
        private const val KEY_SHOWN = "shown"
        private const val MINUTE_MS = 60_000L
        private const val LEAD_MS = 10 * MINUTE_MS
    }
}

/**
 * Dipanggil oleh alarm, dan oleh sistem saat alarm perlu dipasang ulang: HP
 * dinyalakan, aplikasi diperbarui, jam diubah, atau izin alarm diberikan.
 */
class PrayerReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = PrayerReminders(context).update()
}
