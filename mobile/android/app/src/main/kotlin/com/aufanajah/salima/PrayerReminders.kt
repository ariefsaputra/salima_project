package com.aufanajah.salima

import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.Process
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

    /**
     * Izin "Mulai otomatis" di HP Xiaomi. Tanpa izin ini, MIUI membuang siaran
     * BOOT_COMPLETED dan MY_PACKAGE_REPLACED, jadi alarm tidak dipasang ulang
     * sampai aplikasi dibuka. Null jika HP tidak punya izin ini.
     */
    val autostartAllowed: Boolean?
        get() {
            if (!Build.MANUFACTURER.equals("Xiaomi", ignoreCase = true)) return null
            // MIUI tidak menyediakan API resmi untuk izin nomor 10008 ini.
            return runCatching {
                val mode = AppOpsManager::class.java
                    .getMethod(
                        "checkOpNoThrow",
                        Int::class.javaPrimitiveType,
                        Int::class.javaPrimitiveType,
                        String::class.java,
                    )
                    .invoke(
                        context.getSystemService(Context.APP_OPS_SERVICE),
                        MIUI_AUTOSTART,
                        Process.myUid(),
                        context.packageName,
                    )
                mode == AppOpsManager.MODE_ALLOWED
            }.getOrNull()
        }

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
        createChannel()
        val stored = JSONArray(prefs.getString(KEY_PRAYERS, "[]"))
        val prayers = (0 until stored.length())
            .map { stored.getJSONObject(it) }
            .map { Prayer(it.getLong("at"), it.getString("name"), it.getString("detail")) }
            .sortedBy { it.at }

        // Salat yang waktunya sudah masuk dilewati, misalnya setelah HP mati lama.
        val due = prayers.firstOrNull { now < it.at && now >= it.at - LEAD_MS }
        val shown = prefs.getLong(KEY_SHOWN, 0)
        if (due != null && due.at > shown) {
            show(due, now)
            prefs.edit().putLong(KEY_SHOWN, due.at).apply()
        }
        prayers.firstOrNull { it.at == shown && now in it.at until it.at + KEEP_MS }
            ?.let { showArrived(it, now) }

        val alarm = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, PrayerReminderReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        // Saat waktunya masuk, alarm juga berbunyi untuk mengganti tulisannya.
        val next = prayers.flatMap { listOf(it.at - LEAD_MS, it.at) }.filter { it > now }.minOrNull()
        when {
            next == null -> alarms.cancel(alarm)
            exactAllowed -> alarms.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                next,
                alarm,
            )
            else -> alarms.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                next,
                alarm,
            )
        }
    }

    /**
     * Dibuat sebelum pengingat pertama, supaya suara dan getarnya sudah bisa
     * diatur di pengaturan HP.
     */
    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        // Getar kategori lama mati, dan Android tidak mengizinkan aplikasi
        // mengubah kategori yang sudah dibuat.
        notifications.deleteNotificationChannel("prayer_reminder")
        notifications.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                "Pengingat salat",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Muncul 10 menit sebelum waktu salat"
                enableVibration(true)
                vibrationPattern = VIBRATION
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setSound(
                    RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
            },
        )
    }

    private fun show(prayer: Prayer, now: Long) {
        // Dihitung saat tampil: alarm bisa terlambat karena penghemat baterai.
        val minutes = (prayer.at - now + MINUTE_MS - 1) / MINUTE_MS
        notify(prayer, "$minutes menit lagi waktu ${prayer.name}", now)
    }

    /** Mengganti tulisan pengingat yang belum ditutup, tanpa berbunyi lagi. */
    private fun showArrived(prayer: Prayer, now: Long) {
        if (notifications.activeNotifications.none { it.id == NOTIFICATION_ID }) return
        notify(prayer, "Waktu ${prayer.name} sudah masuk", now)
    }

    private fun notify(prayer: Prayer, title: String, now: Long) {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Tetap di panel sampai beberapa saat setelah waktunya masuk, supaya
            // masih terlihat oleh yang sedang jauh dari HP.
            Notification.Builder(context, CHANNEL).setTimeoutAfter(prayer.at + KEEP_MS - now)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
        notifications.notify(
            NOTIFICATION_ID,
            builder
                .setSmallIcon(R.drawable.ic_prayer_reminder)
                .setColor(0xFF174E40.toInt())
                .setContentTitle(title)
                .setContentText(prayer.detail)
                .setCategory(Notification.CATEGORY_REMINDER)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setOnlyAlertOnce(now >= prayer.at)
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
        const val CHANNEL = "prayer_reminder_2"
        const val NOTIFICATION_ID = 1001
        private const val KEY_PRAYERS = "prayers"
        private const val KEY_SHOWN = "shown"
        private const val MINUTE_MS = 60_000L
        private const val LEAD_MS = 10 * MINUTE_MS
        private const val KEEP_MS = 30 * MINUTE_MS
        private const val MIUI_AUTOSTART = 10008
        private val VIBRATION = longArrayOf(0, 400, 200, 400)
    }
}

/**
 * Dipanggil oleh alarm, dan oleh sistem saat alarm perlu dipasang ulang: HP
 * dinyalakan, aplikasi diperbarui, jam diubah, atau izin alarm diberikan.
 */
class PrayerReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = PrayerReminders(context).update()
}
