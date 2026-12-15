package com.burwahmng.codeaura.barwah_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity

// local_auth (fingerprint / Face ID / device lock before admin decisions) needs a FragmentActivity.
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createPushChannel()
    }

    // The server sends pushes on "berwah_notifications". Made once, so they pop up with sound
    // even while the app is closed (without it Android puts them in a quiet fallback channel).
    private fun createPushChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(CHANNEL_ID, "إشعارات بروة", NotificationManager.IMPORTANCE_HIGH)
        channel.description = "طلبات ومراجعات وقرارات محتاجة متابعتك"
        manager.createNotificationChannel(channel)
    }

    private companion object {
        const val CHANNEL_ID = "berwah_notifications"
    }
}
