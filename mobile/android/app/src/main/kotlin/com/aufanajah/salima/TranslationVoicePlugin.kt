package com.aufanajah.salima

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

/**
 * Membacakan terjemahan dengan suara bahasa Indonesia milik HP, ke berkas yang
 * lalu diputar bergantian dengan murottal. Dipakai `TranslationVoice` di Dart.
 */
class TranslationVoicePlugin(private val activity: Activity) :
    FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var methods: MethodChannel
    private val main = Handler(Looper.getMainLooper())

    /** Hanya terisi jika suara bahasa Indonesia tersedia. */
    private var speech: TextToSpeech? = null

    /** Terisi selama mesin suara sedang disiapkan. */
    private var waiting: MutableList<(TextToSpeech?) -> Unit>? = null
    private val pending = mutableMapOf<String, Pair<File, MethodChannel.Result>>()
    private var count = 0

    private val folder get() = File(activity.cacheDir, "terjemahan")

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods = MethodChannel(binding.binaryMessenger, "salima/translation_voice")
        methods.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        pending.clear()
        speech?.shutdown()
        speech = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> withSpeech { result.success(it != null) }
            "synthesize" -> withSpeech { synthesize(it, call.arguments(), result) }
            "discard" -> {
                call.arguments<String>()?.let { uri -> Uri.parse(uri).path?.let { File(it).delete() } }
                result.success(null)
            }
            "clear" -> {
                speech?.stop()
                folder.deleteRecursively()
                // Permintaan yang masih antre tidak selalu dikabari oleh mesin suara.
                pending.keys.toList().forEach { finish(it, ok = false) }
                result.success(null)
            }
            "openSettings" -> {
                try {
                    activity.startActivity(Intent("com.android.settings.TTS_SETTINGS"))
                } catch (_: ActivityNotFoundException) {
                    activity.startActivity(Intent(Settings.ACTION_SETTINGS))
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun withSpeech(use: (TextToSpeech?) -> Unit) {
        speech?.let { return use(it) }
        waiting?.let {
            it.add(use)
            return
        }
        waiting = mutableListOf(use)
        // Suara laki-laki yang dikenal hanya ada di mesin Google. Mesin bawaan
        // HP dipakai jika Google tidak punya bahasa Indonesia.
        open(listOf("com.google.android.tts", null))
    }

    private fun open(engines: List<String?>) {
        if (engines.isEmpty()) return ready(null)

        var candidate: TextToSpeech? = null
        candidate = TextToSpeech(activity.applicationContext, { status ->
            // Bisa dipanggil sebelum konstruktornya selesai.
            main.post {
                val speech = candidate
                if (status == TextToSpeech.SUCCESS && speech != null &&
                    speech.setLanguage(Locale("id", "ID")) >= TextToSpeech.LANG_AVAILABLE
                ) {
                    useMaleVoice(speech)
                    speech.setOnUtteranceProgressListener(Progress())
                    ready(speech)
                } else {
                    speech?.shutdown()
                    open(engines.drop(1))
                }
            }
        }, engines.first())
    }

    /**
     * Tanpa ini mesin Google memakai suara perempuan. Suara yang tersimpan di
     * HP saja, supaya tetap terdengar tanpa internet. Jika tidak ada, suara
     * bawaan mesin tetap dipakai.
     */
    private fun useMaleVoice(speech: TextToSpeech) {
        val installed = speech.voices.orEmpty().filterNot {
            TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED in it.features.orEmpty()
        }.associateBy { it.name }
        val voice = MALE_VOICES.firstNotNullOfOrNull { installed[it] } ?: return
        if (speech.setVoice(voice) != TextToSpeech.SUCCESS) return

        // Sedikit lebih berat dan tenang.
        speech.setPitch(0.9f)
        speech.setSpeechRate(0.9f)
    }

    private fun ready(result: TextToSpeech?) {
        speech = result
        val callers = waiting.orEmpty()
        waiting = null
        callers.forEach { it(result) }
    }

    private fun synthesize(speech: TextToSpeech?, text: String?, result: MethodChannel.Result) {
        if (speech == null) return result.error("no_voice", null, null)

        folder.mkdirs()
        val id = "${count++}"
        val file = File(folder, "$id.wav")
        pending[id] = file to result
        if (speech.synthesizeToFile(text, Bundle(), file, id) != TextToSpeech.SUCCESS) {
            // Mesinnya bisa mati atau diganti, jadi disiapkan ulang nanti.
            speech.shutdown()
            this.speech = null
            finish(id, ok = false)
        }
    }

    private fun finish(id: String, ok: Boolean) {
        val (file, result) = pending.remove(id) ?: return
        if (ok && file.length() > 0) {
            result.success(Uri.fromFile(file).toString())
        } else {
            file.delete()
            result.error("failed", null, null)
        }
    }

    /** Dipanggil dari thread mesin suara. */
    private inner class Progress : UtteranceProgressListener() {
        override fun onStart(id: String) = Unit

        override fun onDone(id: String) {
            main.post { finish(id, ok = true) }
        }

        @Deprecated("Deprecated in Java")
        override fun onError(id: String) {
            main.post { finish(id, ok = false) }
        }

        override fun onStop(id: String, interrupted: Boolean) {
            main.post { finish(id, ok = false) }
        }
    }

    private companion object {
        /**
         * Android tidak memberi tahu jenis suara. Kedua suara ini diukur di HP:
         * nadanya 125 dan 135 Hz, sedangkan `idc` dan `dfz` di atas 200 Hz.
         */
        val MALE_VOICES = listOf("id-id-x-ide-local", "id-id-x-idd-local")
    }
}
