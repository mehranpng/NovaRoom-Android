package co.novaroom.novaroom_android

import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

class NovaBackgroundService : Service() {
    companion object {
        private const val FOREGROUND_NOTIF_ID = 9001

        fun start(context: Context) {
            val appCtx = context.applicationContext
            val intent = Intent(appCtx, NovaBackgroundService::class.java)
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    appCtx.startForegroundService(intent)
                } else {
                    appCtx.startService(intent)
                }
            } catch (_: Throwable) {}
        }

        fun stop(context: Context) {
            val appCtx = context.applicationContext
            val intent = Intent(appCtx, NovaBackgroundService::class.java)
            try {
                appCtx.stopService(intent)
            } catch (_: Throwable) {}
        }
    }

    override fun onCreate() {
        super.onCreate()
        startInForeground()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startInForeground()
        if (!NovaNotificationBridge.isBackgroundServiceEnabled(applicationContext)) {
            stopSelf()
            return START_NOT_STICKY
        }
        NovaApplication.ensureEngine(applicationContext)
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    @Suppress("DEPRECATION")
    private fun startInForeground() {
        NovaNotificationBridge.ensureNotificationChannels(applicationContext)

        val launchIntent = Intent(applicationContext, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NEW_TASK
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(applicationContext, 9001, launchIntent, piFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(applicationContext, NovaNotificationBridge.CHANNEL_BACKGROUND_ID)
        } else {
            Notification.Builder(applicationContext).setPriority(Notification.PRIORITY_MIN)
        }

        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_badge)
            .setContentTitle("نواروم")
            .setContentText("آماده دریافت اعلان‌های جدید")
            .setOngoing(true)
            .setContentIntent(pendingIntent)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                FOREGROUND_NOTIF_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_REMOTE_MESSAGING
            )
        } else {
            startForeground(FOREGROUND_NOTIF_ID, notification)
        }
    }
}
