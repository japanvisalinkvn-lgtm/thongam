package com.thongam.thongam_app

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.projection.MediaProjectionManager
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.thongam.app/audio"
        private const val EVENT_CHANNEL = "com.thongam.app/audio_chunks"
        private const val REQ_MEDIA_PROJECTION = 9101
        private const val REQ_RECORD_AUDIO = 9102
    }

    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var speechRecognizer: SpeechRecognizer? = null
    private var eventSink: EventChannel.EventSink? = null
    private var pendingCaptureResult: MethodChannel.Result? = null
    private var pendingCaptureMode: String? = null
    private var pendingSpeechLocale: String? = null
    private var pendingSpeechResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        tts = TextToSpeech(this) { status ->
            ttsReady = status == TextToSpeech.SUCCESS
        }
        AudioCaptureService.onWavChunk = { wavBytes ->
            eventSink?.success(wavBytes)
        }
    }

    override fun onDestroy() {
        AudioCaptureService.onWavChunk = null
        speechRecognizer?.destroy()
        speechRecognizer = null
        tts?.stop()
        tts?.shutdown()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPlatformCapabilities" -> {
                        result.success(
                            mapOf(
                                "platformName" to "Android",
                                "supportsSystemLoopback" to false,
                                "supportsAppPlaybackCapture" to true,
                                "supportsVirtualMicOutput" to false,
                                "supportsCaptureExclusion" to true,
                                "hasVirtualCableInstalled" to false,
                                "speakerphoneCallAdvisory" to
                                    "Android cho phép nghe nội bộ trực tiếp YouTube, X Spaces, Livestream. Khi gọi WhatsApp, Zoom, Meet, Teams hoặc Zalo trên điện thoại, hãy bật Loa ngoài để dịch 2 chiều.",
                            ),
                        )
                    }
                    "setExcludeFromCapture" -> {
                        val exclude = call.argument<Boolean>("exclude") ?: true
                        if (exclude) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(true)
                    }
                    "setAlwaysOnTop" -> result.success(false)
                    "startCapture" -> {
                        val source = call.argument<String>("source") ?: "speakerphoneCall"
                        beginCapture(source, result)
                    }
                    "stopCapture" -> {
                        val stopIntent = Intent(this, AudioCaptureService::class.java).apply {
                            action = AudioCaptureService.ACTION_STOP
                        }
                        startService(stopIntent)
                        result.success(true)
                    }
                    "speakNativeTts" -> {
                        val text = call.argument<String>("text") ?: ""
                        val localeTag = call.argument<String>("locale") ?: "en-US"
                        if (!ttsReady || text.isBlank()) {
                            result.success(false)
                        } else {
                            val audioMgr = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                            @Suppress("DEPRECATION")
                            audioMgr.isSpeakerphoneOn = true
                            tts?.language = Locale.forLanguageTag(localeTag)
                            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "thongam_tts_${System.currentTimeMillis()}")
                            result.success(true)
                        }
                    }
                    "listAudioDevices" -> result.success(emptyList<Map<String, Any>>())
                    "listenSpeechOnce" -> {
                        val localeTag = call.argument<String>("locale") ?: "vi-VN"
                        startSpeechOnce(localeTag, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun beginCapture(source: String, result: MethodChannel.Result) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            pendingCaptureResult = result
            pendingCaptureMode = source
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_RECORD_AUDIO)
            return
        }
        if (source == "appPlayback") {
            pendingCaptureResult = result
            pendingCaptureMode = source
            val mgr = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            @Suppress("DEPRECATION")
            startActivityForResult(mgr.createScreenCaptureIntent(), REQ_MEDIA_PROJECTION)
        } else {
            val audioMgr = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            @Suppress("DEPRECATION")
            audioMgr.isSpeakerphoneOn = true
            val intent = Intent(this, AudioCaptureService::class.java).apply {
                action = AudioCaptureService.ACTION_START_MIC
            }
            startForegroundService(intent)
            result.success(true)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_RECORD_AUDIO) {
            val cb = pendingCaptureResult
            val mode = pendingCaptureMode
            pendingCaptureResult = null
            pendingCaptureMode = null
            if (cb != null && mode != null) {
                if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                    beginCapture(mode, cb)
                } else {
                    cb.success(false)
                }
            }
            val spCb = pendingSpeechResult
            val spLoc = pendingSpeechLocale
            pendingSpeechResult = null
            pendingSpeechLocale = null
            if (spCb != null && spLoc != null) {
                if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                    startSpeechOnce(spLoc, spCb)
                } else {
                    spCb.success("")
                }
            }
        }
    }

    private fun startSpeechOnce(localeTag: String, result: MethodChannel.Result) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            pendingSpeechResult = result
            pendingSpeechLocale = localeTag
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_RECORD_AUDIO)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            result.success("")
            return
        }
        speechRecognizer?.destroy()
        val recognizer = SpeechRecognizer.createSpeechRecognizer(this)
        speechRecognizer = recognizer
        var finished = false
        fun finishWith(text: String) {
            if (!finished) {
                finished = true
                result.success(text)
            }
        }
        recognizer.setRecognitionListener(object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {}
            override fun onBeginningOfSpeech() {}
            override fun onRmsChanged(rmsdB: Float) {}
            override fun onBufferReceived(buffer: ByteArray?) {}
            override fun onEndOfSpeech() {}
            override fun onError(error: Int) = finishWith("")
            override fun onResults(results: Bundle?) {
                val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                finishWith(matches?.firstOrNull() ?: "")
            }
            override fun onPartialResults(partialResults: Bundle?) {}
            override fun onEvent(eventType: Int, params: Bundle?) {}
        })
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_LANGUAGE, localeTag)
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
        }
        recognizer.startListening(intent)
    }

    @Deprecated("Deprecated in Android API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_MEDIA_PROJECTION) {
            val cb = pendingCaptureResult
            pendingCaptureResult = null
            pendingCaptureMode = null
            if (resultCode == Activity.RESULT_OK && data != null) {
                val intent = Intent(this, AudioCaptureService::class.java).apply {
                    action = AudioCaptureService.ACTION_START_PLAYBACK
                    putExtra(AudioCaptureService.EXTRA_RESULT_CODE, resultCode)
                    putExtra(AudioCaptureService.EXTRA_DATA, data)
                }
                startForegroundService(intent)
                cb?.success(true)
            } else {
                cb?.success(false)
            }
        }
    }
}
