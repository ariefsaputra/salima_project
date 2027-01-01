package com.aufanajah.salima

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Penghubung [PrayerReminders] dengan `ReminderDevice` di Dart. */
class PrayerReminderPlugin(private val activity: Activity) :
    FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var methods: MethodChannel
    private lateinit var reminders: PrayerReminders

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        reminders = PrayerReminders(binding.applicationContext)
        methods = MethodChannel(binding.binaryMessenger, "salima/prayer_reminder")
        methods.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) =
        methods.setMethodCallHandler(null)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> return result.success(
                mapOf(
                    "notifications" to reminders.notificationsAllowed,
                    "exact" to reminders.exactAllowed,
                    "autostart" to reminders.autostartAllowed,
                ),
            )
            "replace" -> reminders.replace(call.arguments<List<Map<String, Any>>>()!!)
            // Dialognya hanya ada di Android 13 ke atas. Hasilnya dibaca lewat
            // "status" saat aplikasi kembali aktif.
            "askNotifications" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 0)
            }
            "openNotificationSettings" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                activity.startActivity(
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName),
                )
            } else {
                open(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            }
            "openAlarmSettings" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                open(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM)
            }
            "openAutostartSettings" -> openAutostartSettings()
            "openAppSettings" -> open(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    private fun openAutostartSettings() = try {
        activity.startActivity(
            Intent().setClassName(
                "com.miui.securitycenter",
                "com.miui.permcenter.autostart.AutoStartManagementActivity",
            ),
        )
    } catch (_: Exception) {
        // Layar ini bukan API resmi dan bisa tidak ada di versi MIUI lain.
        open(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
    }

    private fun open(action: String) =
        activity.startActivity(Intent(action, Uri.fromParts("package", activity.packageName, null)))
}
