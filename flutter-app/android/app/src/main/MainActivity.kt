package com.yashstudyhub.app

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Bundle
import android.print.PrintAttributes
import android.print.PrintManager
import android.speech.tts.TextToSpeech
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.Random
import kotlin.math.PI
import kotlin.math.sin

class MainActivity : FlutterActivity(), TextToSpeech.OnInitListener {
    private val PRINT_CHANNEL = "com.yashstudyhub.app/print"
    private val TTS_CHANNEL = "com.yashstudyhub.app/tts"
    private val MIXER_CHANNEL = "com.yashstudyhub.app/mixer"
    private var printWebView: WebView? = null
    private var tts: TextToSpeech? = null
    private var ttsReady: Boolean = false

    @Volatile private var mixerRunning: Boolean = false
    @Volatile private var rainVol: Float = 0.45f
    @Volatile private var brownVol: Float = 0.25f
    @Volatile private var humVol: Float = 0.20f
    private var mixerThread: Thread? = null
    private var audioTrack: AudioTrack? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        tts = TextToSpeech(this, this)
    }

    override fun onInit(status: Int) {
        if (status == TextToSpeech.SUCCESS) {
            ttsReady = true
            tts?.language = Locale("en", "IN")
        }
    }

    private fun startMixer(): Boolean {
        stopMixer()
        return try {
            val sampleRate = 22050
            val minBuf = AudioTrack.getMinBufferSize(
                sampleRate,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            val bufBytes = if (minBuf > 0) minBuf * 2 else 4096
            val track = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                )
                .setBufferSizeInBytes(bufBytes)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()

            audioTrack = track
            mixerRunning = true
            track.play()

            val t = Thread {
                val rng = Random()
                val chunk = ShortArray(1024)
                var brownState = 0.0
                var rainLow = 0.0
                var rainHigh = 0.0
                var phase = 0.0
                val phaseInc = 2.0 * PI * 174.0 / sampleRate
                while (mixerRunning) {
                    val rv = rainVol
                    val bv = brownVol
                    val hv = humVol
                    for (i in chunk.indices) {
                        val w = rng.nextDouble() * 2.0 - 1.0
                        // Soft rain (band-limited noise)
                        rainLow += 0.22 * (w - rainLow)
                        rainHigh += 0.04 * (rainLow - rainHigh)
                        val rainSample = (rainLow - rainHigh) * 0.55 * rv

                        // Deep brown noise (library ambience)
                        brownState = (brownState + 0.02 * w) / 1.02
                        val brownSample = brownState * 1.45 * bv

                        // Calm 174 Hz Lo-Fi sine hum
                        val humSample = sin(phase) * 0.14 * hv
                        phase += phaseInc
                        if (phase > 2.0 * PI) phase -= 2.0 * PI

                        var mix = rainSample + brownSample + humSample
                        if (mix > 0.95) mix = 0.95
                        if (mix < -0.95) mix = -0.95
                        chunk[i] = (mix * 32767.0).toInt().toShort()
                    }
                    try {
                        track.write(chunk, 0, chunk.size)
                    } catch (_: Exception) {
                        break
                    }
                }
            }
            t.isDaemon = true
            mixerThread = t
            t.start()
            true
        } catch (_: Exception) {
            stopMixer()
            false
        }
    }

    private fun stopMixer() {
        mixerRunning = false
        try {
            mixerThread?.interrupt()
        } catch (_: Exception) {}
        mixerThread = null
        try {
            audioTrack?.stop()
        } catch (_: Exception) {}
        try {
            audioTrack?.release()
        } catch (_: Exception) {}
        audioTrack = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PRINT_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "printHtml") {
                    val html = call.argument<String>("html") ?: ""
                    val jobName = call.argument<String>("title") ?: call.argument<String>("jobName") ?: "Yash Study Hub"
                    runOnUiThread {
                        val wv = WebView(this)
                        wv.webViewClient = object : WebViewClient() {
                            override fun onPageFinished(view: WebView, url: String) {
                                val pm = getSystemService(Context.PRINT_SERVICE) as PrintManager
                                val adapter = view.createPrintDocumentAdapter(jobName)
                                pm.print(jobName, adapter, PrintAttributes.Builder().build())
                                printWebView = null
                            }
                        }
                        wv.loadDataWithBaseURL(null, html, "text/html", "UTF-8", null)
                        printWebView = wv
                    }
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TTS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val text = call.argument<String>("text") ?: ""
                        val rate = (call.argument<Double>("rate") ?: 0.95).toFloat()
                        if (ttsReady && text.isNotEmpty()) {
                            tts?.setSpeechRate(rate)
                            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "ysh_tts")
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "stop" -> {
                        tts?.stop()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MIXER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        rainVol = (call.argument<Double>("rain") ?: 0.45).toFloat().coerceIn(0f, 1f)
                        brownVol = (call.argument<Double>("brown") ?: 0.25).toFloat().coerceIn(0f, 1f)
                        humVol = (call.argument<Double>("hum") ?: 0.20).toFloat().coerceIn(0f, 1f)
                        result.success(startMixer())
                    }
                    "setVolumes" -> {
                        rainVol = (call.argument<Double>("rain") ?: rainVol.toDouble()).toFloat().coerceIn(0f, 1f)
                        brownVol = (call.argument<Double>("brown") ?: brownVol.toDouble()).toFloat().coerceIn(0f, 1f)
                        humVol = (call.argument<Double>("hum") ?: humVol.toDouble()).toFloat().coerceIn(0f, 1f)
                        result.success(true)
                    }
                    "stop" -> {
                        stopMixer()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        stopMixer()
        tts?.stop()
        tts?.shutdown()
        super.onDestroy()
    }
}
