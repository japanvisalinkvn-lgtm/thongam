package com.thongam.thongam_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioPlaybackCaptureConfiguration
import android.media.AudioRecord
import android.media.MediaRecorder
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.sqrt

/**
 * Foreground Service thu âm thanh từ YouTube / X Spaces / Livestream (AudioPlaybackCapture)
 * hoặc từ Micro loa ngoài (WhatsApp, Zoom, Meet, Teams, Zalo), tự cắt đoạn theo khoảng lặng
 * và gửi gói WAV 16kHz mono PCM lên Flutter qua callback [onWavChunk].
 */
class AudioCaptureService : Service() {
    companion object {
        const val ACTION_START_MIC = "com.thongam.app.START_MIC"
        const val ACTION_START_PLAYBACK = "com.thongam.app.START_PLAYBACK"
        const val ACTION_STOP = "com.thongam.app.STOP"
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_DATA = "data"
        private const val CHANNEL_ID = "thongam_live_capture"
        private const val NOTIF_ID = 7021

        @Volatile
        var onWavChunk: ((ByteArray) -> Unit)? = null
    }

    private val running = AtomicBoolean(false)
    private var workerThread: Thread? = null
    private var projection: MediaProjection? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopCapture()
                stopSelf()
            }
            ACTION_START_PLAYBACK -> {
                val code = intent.getIntExtra(EXTRA_RESULT_CODE, -1)
                @Suppress("DEPRECATION")
                val data = intent.getParcelableExtra<Intent>(EXTRA_DATA)
                startForegroundWithNotification(isPlayback = true)
                if (code != -1 && data != null) {
                    val mgr = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                    projection = mgr.getMediaProjection(code, data)
                    startRecorderLoop(usePlayback = true)
                }
            }
            ACTION_START_MIC -> {
                startForegroundWithNotification(isPlayback = false)
                startRecorderLoop(usePlayback = false)
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        stopCapture()
        super.onDestroy()
    }

    private fun startForegroundWithNotification(isPlayback: Boolean) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Thông Âm — Nghe phiên dịch trực tiếp",
            NotificationManager.IMPORTANCE_LOW,
        )
        manager.createNotificationChannel(channel)

        val notif = Notification.Builder(this, CHANNEL_ID)
            .setContentTitle("Thông Âm đang lắng nghe")
            .setContentText(
                if (isPlayback) "Đang thu âm thanh ứng dụng / livestream để dịch Tiếng Việt"
                else "Đang thu âm micro chế độ cuộc gọi loa ngoài / đối thoại",
            )
            .setSmallIcon(android.R.drawable.ic_btn_speak_now)
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val type = if (isPlayback) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            } else {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            }
            startForeground(NOTIF_ID, notif, type)
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    private fun startRecorderLoop(usePlayback: Boolean) {
        stopCapture()
        running.set(true)
        workerThread = Thread {
            val sampleRate = 16000
            val channelMask = AudioFormat.CHANNEL_IN_MONO
            val encoding = AudioFormat.ENCODING_PCM_16BIT
            val minBuf = AudioRecord.getMinBufferSize(sampleRate, channelMask, encoding).coerceAtLeast(3200)

            val recorder = try {
                if (usePlayback && projection != null) {
                    val config = AudioPlaybackCaptureConfiguration.Builder(projection!!)
                        .addMatchingUsage(AudioAttributes.USAGE_MEDIA)
                        .addMatchingUsage(AudioAttributes.USAGE_GAME)
                        .addMatchingUsage(AudioAttributes.USAGE_UNKNOWN)
                        .build()
                    val format = AudioFormat.Builder()
                        .setEncoding(encoding)
                        .setSampleRate(sampleRate)
                        .setChannelMask(channelMask)
                        .build()
                    AudioRecord.Builder()
                        .setAudioFormat(format)
                        .setBufferSizeInBytes(minBuf * 2)
                        .setAudioPlaybackCaptureConfig(config)
                        .build()
                } else {
                    AudioRecord(
                        MediaRecorder.AudioSource.MIC,
                        sampleRate,
                        channelMask,
                        encoding,
                        minBuf * 2,
                    )
                }
            } catch (_: SecurityException) {
                null
            } catch (_: IllegalArgumentException) {
                null
            }

            if (recorder == null || recorder.state != AudioRecord.STATE_INITIALIZED) {
                running.set(false)
                return@Thread
            }

            val pcmChunk = ByteArray(3200) // ~100ms at 16kHz 16-bit mono
            val utterance = ByteArrayOutputStream()
            var silentFrames = 0
            var voicedFrames = 0

            recorder.startRecording()
            try {
                while (running.get()) {
                    val read = recorder.read(pcmChunk, 0, pcmChunk.size)
                    if (read <= 0) continue

                    val rms = computeRms(pcmChunk, read)
                    val isSpeech = rms > 280.0
                    if (isSpeech) {
                        voicedFrames++
                        silentFrames = 0
                        utterance.write(pcmChunk, 0, read)
                    } else if (voicedFrames > 0) {
                        silentFrames++
                        utterance.write(pcmChunk, 0, read)
                    }

                    val reachedSilenceBreak = voicedFrames >= 3 && silentFrames >= 6 // >= 0.6s pause
                    val reachedMaxLen = utterance.size() >= sampleRate * 2 * 8 // 8 seconds max
                    if (reachedSilenceBreak || reachedMaxLen) {
                        val pcmBytes = utterance.toByteArray()
                        utterance.reset()
                        voicedFrames = 0
                        silentFrames = 0
                        if (pcmBytes.size >= sampleRate / 2) {
                            val wav = wrapPcmAsWav(pcmBytes, sampleRate)
                            mainHandler.post { onWavChunk?.invoke(wav) }
                        }
                    }
                }
            } finally {
                try {
                    recorder.stop()
                } catch (_: Exception) {
                }
                recorder.release()
            }
        }.apply {
            name = "ThongAmAudioCapture"
            start()
        }
    }

    private fun stopCapture() {
        running.set(false)
        workerThread?.interrupt()
        workerThread = null
        projection?.stop()
        projection = null
    }

    private fun computeRms(bytes: ByteArray, length: Int): Double {
        var sum = 0.0
        var count = 0
        var i = 0
        while (i + 1 < length) {
            val sample = ((bytes[i + 1].toInt() shl 8) or (bytes[i].toInt() and 0xFF)).toShort().toDouble()
            sum += sample * sample
            count++
            i += 2
        }
        return if (count == 0) 0.0 else sqrt(sum / count)
    }

    private fun wrapPcmAsWav(pcm: ByteArray, sampleRate: Int): ByteArray {
        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        val byteRate = sampleRate * 2
        header.put("RIFF".toByteArray(Charsets.US_ASCII))
        header.putInt(36 + pcm.size)
        header.put("WAVE".toByteArray(Charsets.US_ASCII))
        header.put("fmt ".toByteArray(Charsets.US_ASCII))
        header.putInt(16)
        header.putShort(1) // PCM
        header.putShort(1) // Mono
        header.putInt(sampleRate)
        header.putInt(byteRate)
        header.putShort(2) // Block align
        header.putShort(16) // Bits per sample
        header.put("data".toByteArray(Charsets.US_ASCII))
        header.putInt(pcm.size)
        return header.array() + pcm
    }
}
