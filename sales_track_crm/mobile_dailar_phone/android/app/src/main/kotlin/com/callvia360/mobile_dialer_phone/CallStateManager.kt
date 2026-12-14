package com.callvia360.mobile_dialer_phone

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.ContactsContract
import android.telecom.Call
import android.telecom.CallAudioState
import android.telecom.InCallService
import android.telecom.VideoProfile
import io.flutter.plugin.common.EventChannel

/**
 * Holds the live Android Telecom call state and broadcasts updates to Flutter.
 */
object CallStateManager {
    private val mainHandler = Handler(Looper.getMainLooper())
    var inCallService: InCallService? = null
    var currentCall: Call? = null
    var eventSink: EventChannel.EventSink? = null
    var isMuted: Boolean = false
    var isSpeakerOn: Boolean = false
    var callConnectedAtMs: Long = 0L
    private var appContext: Context? = null

    fun setContext(context: Context) {
        appContext = context.applicationContext
    }

    fun getPrefs(context: Context) =
        context.getSharedPreferences("dialer_11r_prefs", Context.MODE_PRIVATE)

    fun isAutoRecordEnabled(context: Context): Boolean =
        getPrefs(context).getBoolean("auto_record_v2", true)

    fun setAutoRecordEnabled(context: Context, enabled: Boolean) {
        getPrefs(context).edit().putBoolean("auto_record_v2", enabled).apply()
    }

    fun isShowRecordingIndicatorEnabled(context: Context): Boolean =
        getPrefs(context).getBoolean("show_recording_indicator", true)

    fun setShowRecordingIndicatorEnabled(context: Context, enabled: Boolean) {
        getPrefs(context).edit().putBoolean("show_recording_indicator", enabled).apply()
    }

    fun buildCallMap(call: Call?): Map<String, Any?>? {
        if (call == null) return null
        val stateCode = call.state
        val stateStr = when (stateCode) {
            Call.STATE_NEW -> "new"
            Call.STATE_DIALING -> "dialing"
            Call.STATE_RINGING -> "ringing"
            Call.STATE_HOLDING -> "holding"
            Call.STATE_ACTIVE -> "active"
            Call.STATE_DISCONNECTED -> "disconnected"
            Call.STATE_CONNECTING -> "connecting"
            Call.STATE_DISCONNECTING -> "disconnecting"
            Call.STATE_PULLING_CALL -> "connecting"
            Call.STATE_SELECT_PHONE_ACCOUNT -> "connecting"
            else -> "unknown"
        }
        val handle = call.details?.handle
        val number = handle?.schemeSpecificPart ?: ""
        val callerDisplay = call.details?.callerDisplayName ?: ""
        val contactName = if (callerDisplay.isNotBlank()) {
            callerDisplay
        } else {
            resolveContactName(appContext, number)
        }
        val direction = if (call.details?.callDirection == Call.Details.DIRECTION_INCOMING ||
            stateCode == Call.STATE_RINGING
        ) "incoming" else "outgoing"

        return mapOf(
            "hasCall" to true,
            "state" to stateStr,
            "number" to number,
            "name" to contactName,
            "direction" to direction,
            "isMuted" to isMuted,
            "isSpeakerOn" to isSpeakerOn,
            "isOnHold" to (stateCode == Call.STATE_HOLDING),
            "connectedAtMs" to callConnectedAtMs,
            "recording" to CallRecorderHelper.getStatus()
        )
    }

    fun pushState() {
        val payload = buildCallMap(currentCall) ?: mapOf(
            "hasCall" to false,
            "state" to "idle",
            "recording" to CallRecorderHelper.getStatus()
        )
        mainHandler.post {
            try {
                eventSink?.success(payload)
            } catch (_: Exception) {}
        }
    }

    fun answerCall() {
        currentCall?.answer(VideoProfile.STATE_AUDIO_ONLY)
    }

    fun declineOrHangUp() {
        val call = currentCall ?: return
        if (call.state == Call.STATE_RINGING) {
            call.reject(false, null)
        } else {
            call.disconnect()
        }
    }

    fun toggleMute() {
        val service = inCallService ?: return
        isMuted = !isMuted
        service.setMuted(isMuted)
        pushState()
    }

    fun toggleSpeaker() {
        val service = inCallService ?: return
        isSpeakerOn = !isSpeakerOn
        val route = if (isSpeakerOn) CallAudioState.ROUTE_SPEAKER else CallAudioState.ROUTE_EARPIECE
        service.setAudioRoute(route)
        pushState()
    }

    fun toggleHold() {
        val call = currentCall ?: return
        if (call.state == Call.STATE_HOLDING) {
            call.unhold()
        } else if (call.state == Call.STATE_ACTIVE) {
            call.hold()
        }
    }

    fun playDtmf(digit: Char) {
        try {
            currentCall?.playDtmfTone(digit)
        } catch (_: Exception) {}
    }

    fun stopDtmf() {
        try {
            currentCall?.stopDtmfTone()
        } catch (_: Exception) {}
    }

    fun resolveContactName(context: Context?, number: String): String {
        if (context == null || number.isBlank()) return ""
        return try {
            val uri = Uri.withAppendedPath(
                ContactsContract.PhoneLookup.CONTENT_FILTER_URI,
                Uri.encode(number)
            )
            context.contentResolver.query(
                uri,
                arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getString(0) ?: "" else ""
            } ?: ""
        } catch (_: Exception) {
            ""
        }
    }
}
