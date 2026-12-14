package com.callvia360.mobile_dialer_phone

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.role.RoleManager
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.CallLog
import android.provider.ContactsContract
import android.provider.MediaStore
import android.telecom.PhoneAccountHandle
import android.telecom.TelecomManager
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "com.callvia360.dialer/methods"
        private const val EVENT_CHANNEL = "com.callvia360.dialer/call_events"
        private const val REQ_PERMISSIONS = 2001
        private const val REQ_DEFAULT_DIALER = 2002
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingRoleResult: MethodChannel.Result? = null
    private var mediaPlayer: MediaPlayer? = null
    private var activePlaybackPath: String? = null
    private var isPlayerPrepared = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        CallStateManager.setContext(applicationContext)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    CallStateManager.eventSink = events
                    CallStateManager.pushState()
                }

                override fun onCancel(arguments: Any?) {
                    CallStateManager.eventSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isDefaultDialer" -> result.success(isDefaultDialer())
                    "requestDefaultDialer" -> requestDefaultDialer(result)
                    "checkPermissions" -> result.success(getPermissionStatus())
                    "requestPermissions" -> requestAllPermissions(result)
                    "getSimAccounts" -> result.success(getSimAccounts())
                    "placeCall" -> {
                        val number = call.argument<String>("number") ?: ""
                        val simIndex = call.argument<Int>("simSlot")
                        result.success(placeCall(number, simIndex))
                    }
                    "answerCall" -> {
                        CallStateManager.answerCall()
                        result.success(true)
                    }
                    "declineCall", "hangUpCall" -> {
                        CallStateManager.declineOrHangUp()
                        result.success(true)
                    }
                    "toggleMute" -> {
                        CallStateManager.toggleMute()
                        result.success(CallStateManager.isMuted)
                    }
                    "toggleSpeaker" -> {
                        CallStateManager.toggleSpeaker()
                        result.success(CallStateManager.isSpeakerOn)
                    }
                    "toggleHold" -> {
                        CallStateManager.toggleHold()
                        result.success(true)
                    }
                    "playDtmf" -> {
                        val digit = call.argument<String>("digit")
                        if (!digit.isNullOrEmpty()) CallStateManager.playDtmf(digit[0])
                        result.success(true)
                    }
                    "stopDtmf" -> {
                        CallStateManager.stopDtmf()
                        result.success(true)
                    }
                    "getActiveCall" -> {
                        val map = CallStateManager.buildCallMap(CallStateManager.currentCall)
                            ?: mapOf("hasCall" to false, "state" to "idle", "recording" to CallRecorderHelper.getStatus())
                        result.success(map)
                    }
                    "startRecording" -> {
                        val active = CallStateManager.currentCall
                        val number = call.argument<String>("number")
                            ?: active?.details?.handle?.schemeSpecificPart
                            ?: "Call"
                        val name = call.argument<String>("name")
                            ?: CallStateManager.resolveContactName(applicationContext, number)
                        val res = CallRecorderHelper.startRecording(applicationContext, number, name)
                        CallStateManager.pushState()
                        result.success(res)
                    }
                    "stopRecording" -> {
                        val res = CallRecorderHelper.stopRecording(applicationContext)
                        CallStateManager.pushState()
                        result.success(res)
                    }
                    "getRecordingStatus" -> result.success(CallRecorderHelper.getStatus())
                    "getCallLogs" -> {
                        val limit = call.argument<Int>("limit") ?: 400
                        Thread {
                            val list = queryCallLogs(limit)
                            runOnUiThread { result.success(list) }
                        }.start()
                    }
                    "getContacts" -> {
                        val favoritesOnly = call.argument<Boolean>("favoritesOnly") ?: false
                        Thread {
                            val list = queryContacts(favoritesOnly)
                            runOnUiThread { result.success(list) }
                        }.start()
                    }
                    "getRecordings" -> {
                        Thread {
                            val list = querySharedRecordings()
                            runOnUiThread { result.success(list) }
                        }.start()
                    }
                    "playRecording" -> {
                        val path = call.argument<String>("path") ?: ""
                        playRecording(path, result)
                    }
                    "pauseRecording" -> {
                        try {
                            mediaPlayer?.let { if (it.isPlaying) it.pause() }
                        } catch (_: Exception) {}
                        result.success(true)
                    }
                    "stopPlayback" -> {
                        stopPlayback()
                        result.success(true)
                    }
                    "seekPlayback" -> {
                        val ms = call.argument<Int>("positionMs") ?: 0
                        try {
                            if (isPlayerPrepared) mediaPlayer?.seekTo(ms)
                        } catch (_: Exception) {}
                        result.success(true)
                    }
                    "getPlaybackState" -> result.success(getPlaybackState())
                    "shareRecording" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(shareRecording(path))
                    }
                    "deleteRecording" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(deleteRecording(path))
                    }
                    "getSettings" -> result.success(
                        mapOf(
                            "autoRecord" to CallStateManager.isAutoRecordEnabled(applicationContext),
                            "showRecordingIndicator" to CallStateManager.isShowRecordingIndicatorEnabled(applicationContext),
                            "defaultDialer" to isDefaultDialer(),
                            "recordingFolder" to "/storage/emulated/0/Music/Recordings/Call Recordings/"
                        )
                    )
                    "saveSettings" -> {
                        val autoRecord = call.argument<Boolean>("autoRecord")
                        if (autoRecord != null) {
                            CallStateManager.setAutoRecordEnabled(applicationContext, autoRecord)
                        }
                        val showIndicator = call.argument<Boolean>("showRecordingIndicator")
                        if (showIndicator != null) {
                            CallStateManager.setShowRecordingIndicatorEnabled(applicationContext, showIndicator)
                        }
                        CallStateManager.pushState()
                        result.success(true)
                    }
                    "clearCallHistory" -> {
                        result.success(clearCallHistory())
                    }
                    "getCloudConfig" -> {
                        val prefs = CallStateManager.getPrefs(applicationContext)
                        result.success(
                            mapOf(
                                "enabled" to prefs.getBoolean("cloud_enabled", false),
                                "provider" to (prefs.getString("cloud_provider", "exotel") ?: "exotel"),
                                "accountSid" to (prefs.getString("cloud_account_sid", "makes3601") ?: "makes3601"),
                                "apiKey" to (prefs.getString("cloud_api_key", "") ?: ""),
                                "apiToken" to (prefs.getString("cloud_api_token", "") ?: ""),
                                "callerId" to (prefs.getString("cloud_caller_id", "04045900158") ?: "04045900158"),
                                "agentNumber" to (prefs.getString("cloud_agent_number", "") ?: ""),
                                "customUrl" to (prefs.getString("cloud_custom_url", "") ?: "")
                            )
                        )
                    }
                    "saveCloudConfig" -> {
                        val prefs = CallStateManager.getPrefs(applicationContext).edit()
                        call.argument<Boolean>("enabled")?.let { prefs.putBoolean("cloud_enabled", it) }
                        call.argument<String>("provider")?.let { prefs.putString("cloud_provider", it) }
                        call.argument<String>("accountSid")?.let { prefs.putString("cloud_account_sid", it) }
                        call.argument<String>("apiKey")?.let { prefs.putString("cloud_api_key", it) }
                        call.argument<String>("apiToken")?.let { prefs.putString("cloud_api_token", it) }
                        call.argument<String>("callerId")?.let { prefs.putString("cloud_caller_id", it) }
                        call.argument<String>("agentNumber")?.let { prefs.putString("cloud_agent_number", it) }
                        call.argument<String>("customUrl")?.let { prefs.putString("cloud_custom_url", it) }
                        prefs.apply()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        stopPlayback()
        super.onDestroy()
    }

    private fun isDefaultDialer(): Boolean {
        val tm = getSystemService(Context.TELECOM_SERVICE) as TelecomManager
        return tm.defaultDialerPackage == packageName
    }

    private fun requestDefaultDialer(result: MethodChannel.Result) {
        if (isDefaultDialer()) {
            result.success(true)
            return
        }
        pendingRoleResult = result
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val roleManager = getSystemService(Context.ROLE_SERVICE) as RoleManager
                if (roleManager.isRoleAvailable(RoleManager.ROLE_DIALER)) {
                    val intent = roleManager.createRequestRoleIntent(RoleManager.ROLE_DIALER)
                    startActivityForResult(intent, REQ_DEFAULT_DIALER)
                    return
                }
            }
            @Suppress("DEPRECATION")
            val intent = Intent(TelecomManager.ACTION_CHANGE_DEFAULT_DIALER).apply {
                putExtra(TelecomManager.EXTRA_CHANGE_DEFAULT_DIALER_PACKAGE_NAME, packageName)
            }
            startActivityForResult(intent, REQ_DEFAULT_DIALER)
        } catch (e: Exception) {
            pendingRoleResult = null
            result.success(false)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_DEFAULT_DIALER) {
            pendingRoleResult?.success(isDefaultDialer())
            pendingRoleResult = null
        }
    }

    private fun requiredPermissions(): List<String> {
        val perms = mutableListOf(
            Manifest.permission.CALL_PHONE,
            Manifest.permission.READ_PHONE_STATE,
            Manifest.permission.READ_CALL_LOG,
            Manifest.permission.READ_CONTACTS,
            Manifest.permission.RECORD_AUDIO
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            perms.add(Manifest.permission.ANSWER_PHONE_CALLS)
            perms.add(Manifest.permission.READ_PHONE_NUMBERS)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            perms.add(Manifest.permission.READ_MEDIA_AUDIO)
            perms.add(Manifest.permission.POST_NOTIFICATIONS)
        } else {
            perms.add(Manifest.permission.READ_EXTERNAL_STORAGE)
            if (Build.VERSION.SDK_INT <= Build.VERSION_CODES.P) {
                perms.add(Manifest.permission.WRITE_EXTERNAL_STORAGE)
            }
        }
        return perms
    }

    private fun getPermissionStatus(): Map<String, Boolean> = mapOf(
        "callPhone" to hasPerm(Manifest.permission.CALL_PHONE),
        "callLog" to hasPerm(Manifest.permission.READ_CALL_LOG),
        "contacts" to hasPerm(Manifest.permission.READ_CONTACTS),
        "recordAudio" to hasPerm(Manifest.permission.RECORD_AUDIO),
        "mediaAudio" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            hasPerm(Manifest.permission.READ_MEDIA_AUDIO)
        } else {
            hasPerm(Manifest.permission.READ_EXTERNAL_STORAGE)
        },
        "phoneState" to hasPerm(Manifest.permission.READ_PHONE_STATE),
        "defaultDialer" to isDefaultDialer()
    )

    private fun hasPerm(permission: String): Boolean =
        ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED

    private fun requestAllPermissions(result: MethodChannel.Result) {
        val missing = requiredPermissions().filter { !hasPerm(it) }
        if (missing.isEmpty()) {
            result.success(getPermissionStatus())
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(this, missing.toTypedArray(), REQ_PERMISSIONS)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_PERMISSIONS) {
            pendingPermissionResult?.success(getPermissionStatus())
            pendingPermissionResult = null
        }
    }

    @SuppressLint("MissingPermission")
    private fun getSimAccounts(): List<Map<String, Any>> {
        val result = mutableListOf<Map<String, Any>>()
        if (!hasPerm(Manifest.permission.READ_PHONE_STATE)) return result
        try {
            val tm = getSystemService(Context.TELECOM_SERVICE) as TelecomManager
            val handles: List<PhoneAccountHandle> = tm.callCapablePhoneAccounts
            handles.forEachIndexed { idx, handle ->
                val account = tm.getPhoneAccount(handle)
                result.add(
                    mapOf(
                        "index" to idx,
                        "label" to (account?.label?.toString() ?: "SIM ${idx + 1}"),
                        "id" to handle.id
                    )
                )
            }
        } catch (_: Exception) {}
        return result
    }

    @SuppressLint("MissingPermission")
    private fun placeCall(number: String, simIndex: Int?): Boolean {
        val cleaned = number.trim()
        if (cleaned.isEmpty()) return false
        val uri = Uri.fromParts("tel", cleaned, null)
        return try {
            if (hasPerm(Manifest.permission.CALL_PHONE)) {
                val tm = getSystemService(Context.TELECOM_SERVICE) as TelecomManager
                val extras = Bundle()
                if (simIndex != null && hasPerm(Manifest.permission.READ_PHONE_STATE)) {
                    val handles = tm.callCapablePhoneAccounts
                    if (simIndex in handles.indices) {
                        extras.putParcelable(TelecomManager.EXTRA_PHONE_ACCOUNT_HANDLE, handles[simIndex])
                    }
                }
                tm.placeCall(uri, extras)
                true
            } else {
                val intent = Intent(Intent.ACTION_DIAL, uri)
                startActivity(intent)
                true
            }
        } catch (_: Exception) {
            try {
                startActivity(Intent(Intent.ACTION_DIAL, uri))
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun queryCallLogs(limit: Int): List<Map<String, Any>> {
        val list = mutableListOf<Map<String, Any>>()
        if (!hasPerm(Manifest.permission.READ_CALL_LOG)) return list
        try {
            val projection = arrayOf(
                CallLog.Calls._ID,
                CallLog.Calls.NUMBER,
                CallLog.Calls.CACHED_NAME,
                CallLog.Calls.TYPE,
                CallLog.Calls.DATE,
                CallLog.Calls.DURATION,
                CallLog.Calls.PHONE_ACCOUNT_ID
            )
            contentResolver.query(
                CallLog.Calls.CONTENT_URI,
                projection,
                null,
                null,
                "${CallLog.Calls.DATE} DESC"
            )?.use { c ->
                val idIdx = c.getColumnIndexOrThrow(CallLog.Calls._ID)
                val numIdx = c.getColumnIndexOrThrow(CallLog.Calls.NUMBER)
                val nameIdx = c.getColumnIndexOrThrow(CallLog.Calls.CACHED_NAME)
                val typeIdx = c.getColumnIndexOrThrow(CallLog.Calls.TYPE)
                val dateIdx = c.getColumnIndexOrThrow(CallLog.Calls.DATE)
                val durIdx = c.getColumnIndexOrThrow(CallLog.Calls.DURATION)
                val accIdx = c.getColumnIndex(CallLog.Calls.PHONE_ACCOUNT_ID)

                var count = 0
                while (c.moveToNext() && count < limit) {
                    val typeInt = c.getInt(typeIdx)
                    val typeStr = when (typeInt) {
                        CallLog.Calls.INCOMING_TYPE -> "incoming"
                        CallLog.Calls.OUTGOING_TYPE -> "outgoing"
                        CallLog.Calls.MISSED_TYPE -> "missed"
                        CallLog.Calls.REJECTED_TYPE -> "rejected"
                        CallLog.Calls.BLOCKED_TYPE -> "blocked"
                        else -> "unknown"
                    }
                    list.add(
                        mapOf(
                            "id" to c.getLong(idIdx).toString(),
                            "number" to (c.getString(numIdx) ?: ""),
                            "name" to (c.getString(nameIdx) ?: ""),
                            "type" to typeStr,
                            "timestamp" to c.getLong(dateIdx),
                            "durationSec" to c.getLong(durIdx),
                            "accountId" to (if (accIdx >= 0) c.getString(accIdx) ?: "" else "")
                        )
                    )
                    count++
                }
            }
        } catch (_: Exception) {}
        return list
    }

    private fun queryContacts(favoritesOnly: Boolean): List<Map<String, Any>> {
        val list = mutableListOf<Map<String, Any>>()
        if (!hasPerm(Manifest.permission.READ_CONTACTS)) return list
        val seenNumbers = HashSet<String>()
        try {
            val projection = arrayOf(
                ContactsContract.CommonDataKinds.Phone.CONTACT_ID,
                ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                ContactsContract.CommonDataKinds.Phone.NUMBER,
                ContactsContract.CommonDataKinds.Phone.STARRED
            )
            val selection = if (favoritesOnly) {
                "${ContactsContract.CommonDataKinds.Phone.STARRED} = 1"
            } else null

            contentResolver.query(
                ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                projection,
                selection,
                null,
                "${ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME} COLLATE NOCASE ASC"
            )?.use { c ->
                val idIdx = c.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.CONTACT_ID)
                val nameIdx = c.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
                val numIdx = c.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.NUMBER)
                val starIdx = c.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.STARRED)

                while (c.moveToNext()) {
                    val number = (c.getString(numIdx) ?: "").trim()
                    if (number.isEmpty()) continue
                    val norm = number.replace(Regex("[^0-9+]"), "")
                    val key = "${c.getLong(idIdx)}|$norm"
                    if (!seenNumbers.add(key)) continue
                    list.add(
                        mapOf(
                            "id" to c.getLong(idIdx).toString(),
                            "name" to (c.getString(nameIdx) ?: number),
                            "number" to number,
                            "starred" to (c.getInt(starIdx) == 1)
                        )
                    )
                }
            }
        } catch (_: Exception) {}
        return list
    }

    private fun querySharedRecordings(): List<Map<String, Any>> {
        val list = mutableListOf<Map<String, Any>>()
        val seen = HashSet<String>()

        // 1. MediaStore query targeting shared Call Recordings folders
        try {
            val projection = arrayOf(
                MediaStore.Audio.Media._ID,
                MediaStore.Audio.Media.DATA,
                MediaStore.Audio.Media.DISPLAY_NAME,
                MediaStore.Audio.Media.SIZE,
                MediaStore.Audio.Media.DATE_MODIFIED,
                MediaStore.Audio.Media.DURATION
            )
            val selection =
                "(${MediaStore.Audio.Media.DATA} LIKE '%Call Recordings%' OR ${MediaStore.Audio.Media.DATA} LIKE '%Recordings/Call%' OR ${MediaStore.Audio.Media.DATA} LIKE '%CallRecord%') " +
                    "AND ${MediaStore.Audio.Media.DATA} NOT LIKE '%Standard Recordings%' " +
                    "AND ${MediaStore.Audio.Media.DATA} NOT LIKE '%Voice Recorder%'"

            contentResolver.query(
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                projection,
                selection,
                null,
                "${MediaStore.Audio.Media.DATE_MODIFIED} DESC"
            )?.use { c ->
                val dataIdx = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
                val nameIdx = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                val sizeIdx = c.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
                val dateIdx = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_MODIFIED)
                val durIdx = c.getColumnIndex(MediaStore.Audio.Media.DURATION)

                while (c.moveToNext()) {
                    val path = c.getString(dataIdx) ?: continue
                    val size = c.getLong(sizeIdx)
                    if (size <= 0L || !seen.add(path)) continue
                    list.add(
                        mapOf(
                            "fileName" to (c.getString(nameIdx) ?: File(path).name),
                            "filePath" to path,
                            "sizeBytes" to size,
                            "lastModified" to (c.getLong(dateIdx) * 1000L),
                            "durationMs" to (if (durIdx >= 0) c.getLong(durIdx) else 0L)
                        )
                    )
                }
            }
        } catch (_: Exception) {}

        // 2. Direct directory fallback for OnePlus/ODialer & Samsung folders
        val dirs = mutableListOf(
            File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC), "Recordings/Call Recordings"),
            File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC), "Recordings/Call"),
            File(Environment.getExternalStorageDirectory(), "Recordings/Call Recordings"),
            File(Environment.getExternalStorageDirectory(), "Recordings/Call"),
            File(Environment.getExternalStorageDirectory(), "CallRecordings")
        )
        for (dir in dirs) {
            try {
                if (dir.exists() && dir.isDirectory) {
                    dir.listFiles()?.forEach { f ->
                        if (f.isFile && f.length() > 0L && seen.add(f.absolutePath)) {
                            list.add(
                                mapOf(
                                    "fileName" to f.name,
                                    "filePath" to f.absolutePath,
                                    "sizeBytes" to f.length(),
                                    "lastModified" to f.lastModified(),
                                    "durationMs" to 0L
                                )
                            )
                        }
                    }
                }
            } catch (_: Exception) {}
        }

        list.sortByDescending { (it["lastModified"] as? Long) ?: 0L }
        return list
    }

    private fun playRecording(path: String, result: MethodChannel.Result) {
        if (path.isBlank()) {
            result.success(mapOf("success" to false, "error" to "Empty path"))
            return
        }
        if (activePlaybackPath == path && isPlayerPrepared && mediaPlayer != null) {
            mediaPlayer?.start()
            result.success(mapOf("success" to true, "durationMs" to (mediaPlayer?.duration ?: 0)))
            return
        }
        stopPlayback()
        try {
            val mp = MediaPlayer()
            var sourceSet = false
            try {
                mp.setDataSource(path)
                sourceSet = true
            } catch (_: Exception) {
                val contentUri = findMediaStoreUri(path)
                if (contentUri != null) {
                    contentResolver.openFileDescriptor(contentUri, "r")?.use { pfd ->
                        mp.setDataSource(pfd.fileDescriptor)
                        sourceSet = true
                    }
                }
            }
            if (!sourceSet) {
                mp.release()
                result.success(mapOf("success" to false, "error" to "File not accessible"))
                return
            }
            mp.setOnPreparedListener { player ->
                isPlayerPrepared = true
                activePlaybackPath = path
                player.start()
                result.success(mapOf("success" to true, "durationMs" to player.duration))
            }
            mp.setOnCompletionListener {
                stopPlayback()
            }
            mp.setOnErrorListener { _, _, _ ->
                stopPlayback()
                true
            }
            mediaPlayer = mp
            mp.prepareAsync()
        } catch (e: Exception) {
            stopPlayback()
            result.success(mapOf("success" to false, "error" to (e.message ?: "Playback error")))
        }
    }

    private fun stopPlayback() {
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {}
        try {
            mediaPlayer?.reset()
            mediaPlayer?.release()
        } catch (_: Exception) {}
        mediaPlayer = null
        activePlaybackPath = null
        isPlayerPrepared = false
    }

    private fun getPlaybackState(): Map<String, Any> = try {
        val mp = mediaPlayer
        mapOf(
            "isPlaying" to (mp?.isPlaying == true),
            "path" to (activePlaybackPath ?: ""),
            "positionMs" to (if (isPlayerPrepared && mp != null) mp.currentPosition else 0),
            "durationMs" to (if (isPlayerPrepared && mp != null) mp.duration else 0)
        )
    } catch (_: Exception) {
        mapOf("isPlaying" to false, "path" to "", "positionMs" to 0, "durationMs" to 0)
    }

    private fun shareRecording(path: String): Boolean {
        if (path.isBlank()) return false
        return try {
            val file = File(path)
            val uri: Uri = findMediaStoreUri(path) ?: FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )
            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "audio/mp4"
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(shareIntent, "Share call recording"))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun deleteRecording(path: String): Boolean {
        if (path.isBlank()) return false
        if (activePlaybackPath == path) stopPlayback()
        return try {
            val uri = findMediaStoreUri(path)
            if (uri != null) {
                contentResolver.delete(uri, null, null) > 0
            } else {
                val f = File(path)
                f.exists() && f.delete()
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun clearCallHistory(): Boolean {
        if (!hasPerm(Manifest.permission.WRITE_CALL_LOG)) return false
        return try {
            contentResolver.delete(CallLog.Calls.CONTENT_URI, null, null) >= 0
        } catch (_: Exception) {
            false
        }
    }

    private fun findMediaStoreUri(path: String): Uri? = try {
        contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            arrayOf(MediaStore.Audio.Media._ID),
            "${MediaStore.Audio.Media.DATA} = ?",
            arrayOf(path),
            null
        )?.use { c ->
            if (c.moveToFirst()) {
                ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, c.getLong(0))
            } else null
        }
    } catch (_: Exception) {
        null
    }
}
