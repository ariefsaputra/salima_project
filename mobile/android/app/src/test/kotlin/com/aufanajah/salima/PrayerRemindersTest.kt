package com.aufanajah.salima

import android.app.AlarmManager
import android.app.Application
import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowAlarmManager

private const val MINUTE = 60_000L
private const val HOUR = 60 * MINUTE

/** Android 7, 11, dan 14, yang berbeda aturan notifikasi dan alarmnya. */
@RunWith(RobolectricTestRunner::class)
@Config(application = Application::class, sdk = [24, 30, 34])
class PrayerRemindersTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val manager = context.getSystemService(NotificationManager::class.java)
    private val alarms = shadowOf(context.getSystemService(AlarmManager::class.java))
    private val reminders = PrayerReminders(context)

    // Jam robolectric tidak dipakai: jadwal dibuat jauh di depan jam HP.
    private val ashar = System.currentTimeMillis() + 24 * HOUR
    private val maghrib = ashar + 3 * HOUR

    @Before
    fun install() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        reminders.replace(listOf(prayer(maghrib, "Maghrib"), prayer(ashar, "Ashar")))
    }

    private fun prayer(at: Long, name: String) =
        mapOf("at" to at, "name" to name, "detail" to "Pukul 15:05 WIB di Kota Kediri")

    private fun alarmAt() = alarms.scheduledAlarms.map { it.triggerAtMs }

    private fun title() = shadowOf(manager).allNotifications.singleOrNull()
        ?.extras?.getString(Notification.EXTRA_TITLE)

    @Test
    fun alarmTenMinutesBeforeNextPrayer() {
        assertNull(title())
        assertEquals(listOf(ashar - 10 * MINUTE), alarmAt())
    }

    @Test
    fun showsReminderAndArmsNext() {
        reminders.update(ashar - 10 * MINUTE + 300)
        assertEquals("10 menit lagi waktu Ashar", title())
        assertEquals(listOf(ashar), alarmAt())

        reminders.update(ashar)
        assertEquals("Waktu Ashar sudah masuk", title())
        assertEquals(listOf(maghrib - 10 * MINUTE), alarmAt())

        reminders.update(maghrib - 10 * MINUTE)
        assertEquals("10 menit lagi waktu Maghrib", title())
        reminders.update(maghrib)
        assertEquals("Waktu Maghrib sudah masuk", title())
        assertEquals(emptyList<Long>(), alarmAt())
    }

    @Test
    fun lateAlarmTellsRemainingMinutes() {
        reminders.update(ashar - 4 * MINUTE)
        assertEquals("4 menit lagi waktu Ashar", title())
    }

    @Test
    fun missedPrayerIsSkipped() {
        reminders.update(ashar)
        assertNull(title())
        assertEquals(listOf(maghrib - 10 * MINUTE), alarmAt())
    }

    @Test
    fun dismissedReminderDoesNotReturn() {
        reminders.update(ashar - 9 * MINUTE)
        manager.cancelAll()
        reminders.update(ashar - 5 * MINUTE)
        assertNull(title())
        reminders.update(ashar)
        assertNull(title())
    }

    @Test
    fun turningOffRemovesAlarmAndNotification() {
        reminders.update(ashar - 9 * MINUTE)
        reminders.replace(emptyList())
        assertNull(title())
        assertEquals(emptyList<Long>(), alarmAt())
    }

    @Test
    fun stillArmedWithoutExactAlarmPermission() {
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        reminders.update()
        assertEquals(listOf(ashar - 10 * MINUTE), alarmAt())
    }

    @Test
    fun onlyFirstNotificationAlerts() {
        fun alertsOnce() = shadowOf(manager).allNotifications.single().flags and
            Notification.FLAG_ONLY_ALERT_ONCE != 0
        reminders.update(ashar - 10 * MINUTE)
        assertEquals(false, alertsOnce())
        reminders.update(ashar)
        assertEquals(true, alertsOnce())
    }

    @Test
    @Config(sdk = [30, 34])
    fun channelVibratesAndHasSound() {
        val channel = manager.getNotificationChannel(PrayerReminders.CHANNEL)
        assertEquals(true, channel.shouldVibrate())
        assertEquals(NotificationManager.IMPORTANCE_HIGH, channel.importance)
        assertNotNull(channel.sound)
    }

    @Test
    fun autostartIsUnknownOutsideXiaomi() {
        assertNull(reminders.autostartAllowed)
    }
}
