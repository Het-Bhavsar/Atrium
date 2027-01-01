// Copyright (c) 2026 Het Bhavsar
// SPDX-License-Identifier: Apache-2.0

package open.atrium

import android.app.Activity
import android.content.Intent
import android.media.AudioFormat
import android.os.Build
import android.os.Bundle
import android.os.ParcelFileDescriptor
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import java.io.DataInputStream
import java.io.File
import kotlin.coroutines.resume
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext

/**
 * Speech to text on the phone itself (pigeons/pod.dart, SpeechHostApi). Only Android's on-device recogniser is used
 * (Android 12+), never the online one, so no sound leaves the phone. The microphone permission is asked from Dart.
 */
class SpeechHost(private val activity: Activity, private val events: SpeechFlutterApi) : SpeechHostApi {
  private var live: SpeechRecognizer? = null
  private var words = ""

  private fun available() =
    Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)

  private fun intent(partial: Boolean) = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
    .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
    .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, partial)

  private fun best(b: Bundle?) = b?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull().orEmpty()

  private fun send(done: Boolean) {
    val said = words
    CoroutineScope(Dispatchers.Main).launch { runCatching { events.onWords(said, done) } }
  }

  override suspend fun listen(): String? = withContext(Dispatchers.Main) {
    if (!available() || Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return@withContext "unavailable"
    live?.destroy()
    words = ""
    val r = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
    live = r
    r.setRecognitionListener(object : Heard() {
      override fun onPartialResults(partial: Bundle?) {
        best(partial).takeIf { it.isNotEmpty() }?.let { words = it; send(false) }
      }

      override fun onResults(results: Bundle?) {
        best(results).takeIf { it.isNotEmpty() }?.let { words = it }
        end()
      }

      override fun onError(error: Int) = end()

      private fun end() {
        if (live !== r) return
        live = null
        r.destroy()
        send(true)
      }
    })
    r.startListening(intent(partial = true))
    null
  }

  override fun stop() {
    live?.stopListening()
  }

  override suspend fun recognizeFile(path: String): String = withContext(Dispatchers.Main) {
    // Reading sound from a file came with Android 13.
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || !available()) {
      throw FlutterError("unavailable", "This phone has no offline speech recogniser for files")
    }
    // The recogniser reads raw samples: skip the WAV header (44 bytes, written by the app) and take its rate.
    val header = ByteArray(44)
    withContext(Dispatchers.IO) { DataInputStream(File(path).inputStream()).use { it.readFully(header) } }
    val rate = (0..3).sumOf { (header[24 + it].toInt() and 0xFF) shl (8 * it) }
    val pipe = ParcelFileDescriptor.createPipe()
    val feed = Thread {
      runCatching {
        ParcelFileDescriptor.AutoCloseOutputStream(pipe[1]).use { out ->
          File(path).inputStream().use { it.skip(44); it.copyTo(out) }
        }
      }
    }
    val r = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
    try {
      suspendCancellableCoroutine { k ->
        r.setRecognitionListener(object : Heard() {
          override fun onResults(results: Bundle?) { if (k.isActive) k.resume(best(results)) }
          override fun onError(error: Int) { if (k.isActive) k.resume("") }
        })
        r.startListening(
          intent(partial = false)
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE, pipe[0])
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_SAMPLING_RATE, rate)
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
            .putExtra(RecognizerIntent.EXTRA_AUDIO_SOURCE_CHANNEL_COUNT, 1),
        )
        feed.start()
      }
    } finally {
      r.destroy()
      pipe[0].close()
    }
  }

  private abstract class Heard : RecognitionListener {
    override fun onReadyForSpeech(params: Bundle?) {}
    override fun onBeginningOfSpeech() {}
    override fun onRmsChanged(rmsdB: Float) {}
    override fun onBufferReceived(buffer: ByteArray?) {}
    override fun onEndOfSpeech() {}
    override fun onPartialResults(partial: Bundle?) {}
    override fun onEvent(eventType: Int, params: Bundle?) {}
  }
}
