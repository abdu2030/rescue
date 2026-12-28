package org.rescuemesh.transport

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

private const val CHANNEL_ID = "rescuemesh.search"
private const val NOTICE_ID = 7302
private const val TITLE = "title"
private const val TEXT = "text"

/**
 * Tells Android that the app works while nobody looks at it, and shows that to
 * the person. The work itself stays in the app.
 */
internal class SearchService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val notice = notice(intent?.getStringExtra(TITLE), intent?.getStringExtra(TEXT))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTICE_ID, notice, ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
        } else {
            startForeground(NOTICE_ID, notice)
        }
        running = this
        if (!isWanted) stopSelf()
        // Without the app there is nothing to continue.
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        running = null
    }

    private fun notice(title: String?, text: String?) = Notification.Builder(this, CHANNEL_ID)
        .setSmallIcon(R.drawable.rescuemesh_search)
        .setContentTitle(title)
        .setContentText(text)
        .setStyle(Notification.BigTextStyle().bigText(text))
        .setOngoing(true)
        .setContentIntent(
            PendingIntent.getActivity(
                this,
                0,
                packageManager.getLaunchIntentForPackage(packageName),
                PendingIntent.FLAG_IMMUTABLE,
            ),
        )
        .build()

    companion object {
        private var running: SearchService? = null
        private var isWanted = false

        /** Returns false when Android does not allow it now. */
        fun start(context: Context, channel: String, title: String, text: String): Boolean {
            // Quiet, because somebody may hide.
            context.getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL_ID, channel, NotificationManager.IMPORTANCE_LOW),
            )
            val intent = Intent(context, SearchService::class.java)
                .putExtra(TITLE, title)
                .putExtra(TEXT, text)
            return try {
                isWanted = true
                context.startForegroundService(intent) != null
            } catch (_: IllegalStateException) {
                // Android 12 and newer: only while the app is visible.
                false
            } catch (_: SecurityException) {
                false
            }
        }

        /**
         * Android ends the app when a service stops before it showed its notice, so
         * one that just begins stops itself.
         */
        fun stop() {
            isWanted = false
            running?.stopSelf()
        }
    }
}
