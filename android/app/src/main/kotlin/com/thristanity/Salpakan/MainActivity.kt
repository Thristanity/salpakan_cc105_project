package com.thristanity.Salpakan

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

/**
 * Creates the native "salpakan_matches" notification channel on launch.
 *
 * Firebase Cloud Messaging shows every Salpakan! push through Android's system
 * notifier, and Android 8.0+ refuses to show a notification without a channel.
 * Flutter cannot create a channel, so it is created here instead of pulling in
 * flutter_local_notifications for one channel.
 */
class MainActivity : FlutterActivity() {
    /**
     * Runs before the first Flutter frame, so the channel already exists when
     * the first push arrives.
     */
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 1. Build the channel immediately, then let Flutter draw the app.
        createMatchChannel()
    }

    /** Registers the high importance channel the Edge Functions push into. */
    private fun createMatchChannel() {
        // 1. Channels only exist from Android 8.0 (API 26) onwards.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }

        // 2. Match updates must be loud: turn, RPS, draw and result pushes.
        val channel = NotificationChannel(
            MATCH_CHANNEL_ID,
            "Match Updates",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Your turn, RPS picks, draw offers and match results."
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 250, 250, 250)
            setShowBadge(true)
        }

        // 3. Creating the same channel twice keeps the first settings intact.
        val manager =
            getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(channel)
    }

    /** Channel id shared with DEFAULT_CHANNEL_ID in _shared/fcm.ts. */
    private companion object {
        const val MATCH_CHANNEL_ID = "salpakan_matches"
    }
}
