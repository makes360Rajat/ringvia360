package com.callvia360.mobile_dialer_phone

import android.content.ContentValues
import android.content.Context
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import android.util.Log
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Records call audio WITHOUT any spoken announcement and saves directly into
 * shared internal media: Music/Recordings/Call Recordings/ (indexed by MediaStore)
 * so external apps (e.g. CallVia360 CRM, Files, Music) can read and share them.
 *
 * Note on Android 10-15:
 * Non-system apps do not hold CAPTURE_AUDIO_OUTPUT, so MediaRecorder tries
 * VOICE_COMMUNICATION -> VOICE_RECOGNITION -> MIC in order.
 */
object CallRecorderHelper {
    private const val TAG = "CallRecorderHelper"
    private const val RELATIVE_DIR = "Music/Recordings/Call Recordings"

    private var recorder: MediaRecorder? = null
    private var currentPfd: ParcelFileDescriptor? = null
    private var currentMediaUri: Uri? = null
    private var currentFilePath: String? = null
    private var currentFileName: String? = null
    private var currentSourceName: String = ""
    private var recordingStartMs: Long = 0L

    @Volatile
    var isRecording: Boolean = false
        private set

    fun getStatus(): Map<String, Any?> = mapOf(
        "isRecording" to isRecording,
        "fileName" to (currentFileName ?: ""),
        "filePath" to (currentFilePath ?: ""),
        "audioSource" to currentSourceName,
        "startedAtMs" to recordingStartMs
    )

    @Synchronized
    fun startRecording(context: Context, phoneNumber: String, contactName: String): Map<String, Any?> {
        if (isRecording) {
            return mapOf("success" to true) + getStatus()
        }

        val timestamp = SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())
        val safeLabel = (if (contactName.isNotBlank()) contactName else phoneNumber)
            .replace(Regex("[^a-zA-Z0-9+_-]"), "_")
            .take(32)
            .ifBlank { "Unknown" }
        val fileName = "Call_${safeLabel}_$timestamp.m4a"

        // Ordered public AudioSource candidates (no system-only CAPTURE_AUDIO_OUTPUT).
        val candidateSources = buildList {
            add(MediaRecorder.AudioSource.MIC to "MIC")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                add(MediaRecorder.AudioSource.UNPROCESSED to "UNPROCESSED")
            }
            add(MediaRecorder.AudioSource.VOICE_RECOGNITION to "VOICE_RECOGNITION")
            add(MediaRecorder.AudioSource.VOICE_COMMUNICATION to "VOICE_COMMUNICATION")
        }

        return startWithSourceList(context, fileName, candidateSources, 0)
    }

    private fun startWithSourceList(
        context: Context,
        fileName: String,
        candidateSources: List<Pair<Int, String>>,
        startIndex: Int
    ): Map<String, Any?> {
        var lastError: String? = null
        for (idx in startIndex until candidateSources.size) {
            val (source, sourceName) = candidateSources[idx]
            try {
                val (pfd, uri, path) = createOutputTarget(context, fileName)
                val mr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    MediaRecorder(context)
                } else {
                    @Suppress("DEPRECATION")
                    MediaRecorder()
                }
                mr.setAudioSource(source)
                mr.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                mr.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                mr.setAudioEncodingBitRate(128000)
                mr.setAudioSamplingRate(44100)
                if (pfd != null) {
                    mr.setOutputFile(pfd.fileDescriptor)
                } else {
                    mr.setOutputFile(path)
                }
                mr.prepare()
                mr.start()

                recorder = mr
                currentPfd = pfd
                currentMediaUri = uri
                currentFilePath = path
                currentFileName = fileName
                currentSourceName = sourceName
                recordingStartMs = System.currentTimeMillis()
                isRecording = true

                Log.i(TAG, "Recording started: $fileName via $sourceName -> $path")
                // Verify non-zero audio amplitude; if OS silences this source to 0, switch to next candidate.
                val attemptFile = fileName
                Thread {
                    var maxSeen = 0
                    for (i in 1..3) {
                        try {
                            Thread.sleep(600)
                            if (!isRecording || currentFileName != attemptFile || currentSourceName != sourceName) return@Thread
                            val amp = try { recorder?.maxAmplitude ?: 0 } catch (_: Exception) { 0 }
                            if (amp > maxSeen) maxSeen = amp
                            Log.d(TAG, "Amplitude sample #$i ($sourceName): $amp (max=$maxSeen)")
                        } catch (_: Exception) {
                            return@Thread
                        }
                    }
                    if (isRecording && currentFileName == attemptFile && currentSourceName == sourceName) {
                        if (maxSeen == 0 && idx + 1 < candidateSources.size) {
                            Log.w(TAG, "$sourceName returned pure silence (max=0); switching to ${candidateSources[idx + 1].second}")
                            synchronized(this@CallRecorderHelper) {
                                if (isRecording && currentSourceName == sourceName) {
                                    cleanupFailedAttempt(context)
                                    startWithSourceList(context, fileName, candidateSources, idx + 1)
                                }
                            }
                        } else if (maxSeen == 0) {
                            Log.w(TAG, "All public audio sources returned silence (maxAmplitude=0) during cellular call on this OS firmware")
                        } else {
                            Log.i(TAG, "Captured audible signal via $sourceName (maxAmplitude=$maxSeen)")
                        }
                    }
                }.start()
                return mapOf("success" to true) + getStatus()
            } catch (e: Exception) {
                lastError = "$sourceName: ${e.message}"
                Log.w(TAG, "Failed audio source $sourceName: ${e.message}")
                cleanupFailedAttempt(context)
            }
        }

        return mapOf(
            "success" to false,
            "error" to (lastError ?: "Could not start MediaRecorder on this device")
        )
    }

    @Synchronized
    fun stopRecording(context: Context): Map<String, Any?> {
        if (!isRecording) {
            return mapOf("success" to true, "isRecording" to false)
        }

        val savedPath = currentFilePath ?: ""
        val savedName = currentFileName ?: ""
        val savedSource = currentSourceName
        val savedUri = currentMediaUri
        val durationMs = if (recordingStartMs > 0L) System.currentTimeMillis() - recordingStartMs else 0L

        try {
            recorder?.stop()
        } catch (e: Exception) {
            Log.w(TAG, "MediaRecorder.stop warning: ${e.message}")
        }
        try {
            recorder?.reset()
            recorder?.release()
        } catch (_: Exception) {}
        try {
            currentPfd?.close()
        } catch (_: Exception) {}

        // Mark MediaStore entry as finished so other apps immediately see it
        var finalPath = savedPath
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && savedUri != null) {
            try {
                val values = ContentValues().apply {
                    put(MediaStore.Audio.Media.IS_PENDING, 0)
                }
                context.contentResolver.update(savedUri, values, null, null)
                // Re-query DATA after IS_PENDING=0 so we return the real final path (without .pending- prefix)
                context.contentResolver.query(
                    savedUri,
                    arrayOf(MediaStore.Audio.Media.DATA),
                    null,
                    null,
                    null
                )?.use { c ->
                    if (c.moveToFirst()) {
                        val real = c.getString(0)
                        if (!real.isNullOrBlank()) finalPath = real
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Failed clearing IS_PENDING: ${e.message}")
            }
        }

        recorder = null
        currentPfd = null
        currentMediaUri = null
        currentFilePath = null
        currentFileName = null
        currentSourceName = ""
        recordingStartMs = 0L
        isRecording = false

        Log.i(TAG, "Recording stopped & saved to shared media: $finalPath (${durationMs}ms)")
        return mapOf(
            "success" to true,
            "isRecording" to false,
            "filePath" to finalPath,
            "fileName" to savedName,
            "audioSource" to savedSource,
            "durationMs" to durationMs
        )
    }

    private fun createOutputTarget(context: Context, fileName: String): Triple<ParcelFileDescriptor?, Uri?, String> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Audio.Media.DISPLAY_NAME, fileName)
                put(MediaStore.Audio.Media.MIME_TYPE, "audio/mp4")
                put(MediaStore.Audio.Media.RELATIVE_PATH, "$RELATIVE_DIR/")
                put(MediaStore.Audio.Media.IS_PENDING, 1)
            }
            val resolver = context.contentResolver
            val uri = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("MediaStore insert returned null")
            val pfd = resolver.openFileDescriptor(uri, "rw")
                ?: throw IllegalStateException("openFileDescriptor returned null")

            // Resolve real filesystem path for display/fallback
            var realPath = "/storage/emulated/0/$RELATIVE_DIR/$fileName"
            resolver.query(uri, arrayOf(MediaStore.Audio.Media.DATA), null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val data = c.getString(0)
                    if (!data.isNullOrBlank()) realPath = data
                }
            }
            return Triple(pfd, uri, realPath)
        } else {
            val dir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC),
                "Recordings/Call Recordings"
            )
            if (!dir.exists()) dir.mkdirs()
            val file = File(dir, fileName)
            return Triple(null, null, file.absolutePath)
        }
    }

    private fun cleanupFailedAttempt(context: Context) {
        try { recorder?.release() } catch (_: Exception) {}
        try { currentPfd?.close() } catch (_: Exception) {}
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && currentMediaUri != null) {
            try { context.contentResolver.delete(currentMediaUri!!, null, null) } catch (_: Exception) {}
        }
        recorder = null
        currentPfd = null
        currentMediaUri = null
        currentFilePath = null
        currentFileName = null
        currentSourceName = ""
        recordingStartMs = 0L
        isRecording = false
    }
}
