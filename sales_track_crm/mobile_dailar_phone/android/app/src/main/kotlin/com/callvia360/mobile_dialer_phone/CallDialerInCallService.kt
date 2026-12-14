package com.callvia360.mobile_dialer_phone

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.telecom.Call
import android.telecom.CallAudioState
import android.telecom.InCallService
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * Custom Android InCallService allowing Phone 11R to act as the full Default Dialer
 * with incoming/active call UI and silent recording saved to shared internal media.
 */
class CallDialerInCallService : InCallService() {
    companion object {
        private const val TAG = "CallDialerInCallService"
        private const val CHANNEL_ID = "phone_11r_calls"
        private const val NOTIFICATION_ID = 1101
    }

    private val callCallback = object : Call.Callback() {
        override fun onStateChanged(call: Call, state: Int) {
            Log.d(TAG, "Call state changed: $state")
            if (state == Call.STATE_ACTIVE) {
                if (CallStateManager.callConnectedAtMs == 0L) {
                    CallStateManager.callConnectedAtMs = System.currentTimeMillis()
                }
                // MUST promote foreground service with FOREGROUND_SERVICE_TYPE_MICROPHONE BEFORE starting MediaRecorder
                // so Android 14/15 does not silently feed zeros to the recorder.
                updateForegroundNotification(call)
                // Skip cellular MediaRecorder when Cloud Telephony (Exotel/Twilio/Plivo) handles recording.
                val cloudEnabled = CallStateManager.getPrefs(applicationContext).getBoolean("cloud_enabled", false)
                if (!cloudEnabled && CallStateManager.isAutoRecordEnabled(applicationContext) && !CallRecorderHelper.isRecording) {
                    val number = call.details?.handle?.schemeSpecificPart ?: ""
                    val name = CallStateManager.resolveContactName(applicationContext, number)
                    val res = CallRecorderHelper.startRecording(applicationContext, number, name)
                    Log.i(TAG, "Auto-record started on ACTIVE: $res")
                }
            } else if (state == Call.STATE_DISCONNECTED) {
                if (CallRecorderHelper.isRecording) {
                    CallRecorderHelper.stopRecording(applicationContext)
                }
            }
            updateForegroundNotification(call)
            CallStateManager.pushState()
        }

        override fun onDetailsChanged(call: Call, details: Call.Details) {
            CallStateManager.pushState()
        }
    }

    override fun onCreate() {
        super.onCreate()
        CallStateManager.setContext(applicationContext)
        CallStateManager.inCallService = this
        createNotificationChannel()
    }

    override fun onDestroy() {
        if (CallRecorderHelper.isRecording) {
            CallRecorderHelper.stopRecording(applicationContext)
        }
        CallStateManager.inCallService = null
        super.onDestroy()
    }

    override fun onCallAdded(call: Call) {
        super.onCallAdded(call)
        CallStateManager.currentCall = call
        CallStateManager.callConnectedAtMs = if (call.state == Call.STATE_ACTIVE) {
            System.currentTimeMillis()
        } else 0L
        call.registerCallback(callCallback)

        updateForegroundNotification(call)
        if (call.state == Call.STATE_ACTIVE &&
            CallStateManager.isAutoRecordEnabled(applicationContext) &&
            !CallRecorderHelper.isRecording
        ) {
            val number = call.details?.handle?.schemeSpecificPart ?: ""
            val name = CallStateManager.resolveContactName(applicationContext, number)
            CallRecorderHelper.startRecording(applicationContext, number, name)
        }
        launchInCallUi()
        CallStateManager.pushState()
    }

    override fun onCallRemoved(call: Call) {
        super.onCallRemoved(call)
        call.unregisterCallback(callCallback)
        if (CallRecorderHelper.isRecording) {
            CallRecorderHelper.stopRecording(applicationContext)
        }
        if (CallStateManager.currentCall == call) {
            CallStateManager.currentCall = null
            CallStateManager.callConnectedAtMs = 0L
            CallStateManager.isMuted = false
            CallStateManager.isSpeakerOn = false
        }
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (_: Exception) {}
        CallStateManager.pushState()
    }

    override fun onCallAudioStateChanged(audioState: CallAudioState?) {
        super.onCallAudioStateChanged(audioState)
        if (audioState != null) {
            CallStateManager.isMuted = audioState.isMuted
            CallStateManager.isSpeakerOn = (audioState.route == CallAudioState.ROUTE_SPEAKER)
            CallStateManager.pushState()
        }
    }

    private fun launchInCallUi() {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
            putExtra("open_incall", true)
        }
        try {
            startActivity(intent)
        } catch (e: Exception) {
            Log.w(TAG, "Unable to auto-launch MainActivity: ${e.message}")
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Phone Calls",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Incoming and ongoing call notifications"
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setSound(null, null)
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    private fun updateForegroundNotification(call: Call) {
        val number = call.details?.handle?.schemeSpecificPart ?: "Unknown"
        val name = CallStateManager.resolveContactName(applicationContext, number).ifBlank { number }
        val statusText = when (call.state) {
            Call.STATE_RINGING -> "Incoming call"
            Call.STATE_DIALING, Call.STATE_CONNECTING -> "Calling..."
            Call.STATE_HOLDING -> "Call on hold"
            Call.STATE_ACTIVE -> if (CallRecorderHelper.isRecording && CallStateManager.isShowRecordingIndicatorEnabled(applicationContext)) {
                "On call • Recording"
            } else {
                "On call"
            }
            else -> "Call"
        }

        val fullScreenIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("open_incall", true)
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pendingIntent = PendingIntent.getActivity(this, 0, fullScreenIntent, piFlags)

        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.sym_call_outgoing)
            .setContentTitle(name)
            .setContentText(statusText)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setOngoing(true)
            .setFullScreenIntent(pendingIntent, true)
            .setContentIntent(pendingIntent)
            .build()

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val fgType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_PHONE_CALL or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
                } else {
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_PHONE_CALL
                }
                startForeground(NOTIFICATION_ID, notification, fgType)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: Exception) {
            Log.w(TAG, "startForeground failed: ${e.message}")
        }
    }
}
