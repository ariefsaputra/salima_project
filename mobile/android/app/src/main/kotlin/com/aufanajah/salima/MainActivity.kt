package com.aufanajah.salima

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.plugins.add(CompassPlugin())
        flutterEngine.plugins.add(PrayerReminderPlugin(this))
        flutterEngine.plugins.add(TranslationVoicePlugin(this))
    }
}
