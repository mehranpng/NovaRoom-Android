package co.novaroom.novaroom_android

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "co.novaroom.novaroom_android/notifications"
        private const val CHANNEL_ALERTS_ID = "novaroom_alerts"
        private const val CHANNEL_SILENT_ID = "novaroom_silent"
        private const val EXTRA_PAYLOAD = "nova_notification_payload"
        private const val REQUEST_NOTIF_PERMISSION = 4209
    }

    private var notifChannel: MethodChannel? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var initialPayload: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        capturePayload(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = intent.getStringExtra(EXTRA_PAYLOAD)
        if (!payload.isNullOrEmpty()) {
            val ch = notifChannel
            if (ch != null) {
                ch.invokeMethod("onNotificationTap", payload)
            } else {
                initialPayload = payload
            }
        }
    }

    private fun capturePayload(intent: Intent?) {
        val payload = intent?.getStringExtra(EXTRA_PAYLOAD)
        if (!payload.isNullOrEmpty()) {
            initialPayload = payload
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureNotificationChannels()

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        notifChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPermissionStatus" -> {
                    result.success(if (isNotificationPermissionGranted()) "granted" else "denied")
                }

                "promptPermissionOnLaunch" -> {
                    if (isNotificationPermissionGranted()) {
                        result.success("granted")
                    } else if (Build.VERSION.SDK_INT >= 33) {
                        val hasRuntimeGrant =
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                        if (!hasRuntimeGrant) {
                            pendingPermissionResult?.success(
                                if (isNotificationPermissionGranted()) "granted" else "denied"
                            )
                            pendingPermissionResult = result
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQUEST_NOTIF_PERMISSION
                            )
                        } else {
                            result.success("denied")
                        }
                    } else {
                        result.success(if (isNotificationPermissionGranted()) "granted" else "denied")
                    }
                }

                "requestPermission" -> {
                    if (isNotificationPermissionGranted()) {
                        result.success("granted")
                    } else if (Build.VERSION.SDK_INT >= 33) {
                        val hasRuntimeGrant =
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                        if (!hasRuntimeGrant) {
                            pendingPermissionResult?.success(
                                if (isNotificationPermissionGranted()) "granted" else "denied"
                            )
                            pendingPermissionResult = result
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQUEST_NOTIF_PERMISSION
                            )
                        } else {
                            openAppNotificationSettings()
                            result.success("denied")
                        }
                    } else {
                        openAppNotificationSettings()
                        result.success(if (isNotificationPermissionGranted()) "granted" else "denied")
                    }
                }

                "openNotificationSettings" -> {
                    openAppNotificationSettings()
                    result.success(true)
                }

                "showNotification" -> {
                    val tag = call.argument<String>("tag") ?: "novaroom"
                    val id = call.argument<Int>("id") ?: 1001
                    val title = call.argument<String>("title") ?: "NovaRoom"
                    val body = call.argument<String>("body") ?: ""
                    val lines = call.argument<List<String>>("lines")
                    val summaryText = call.argument<String>("summaryText")
                    val payload = call.argument<String>("payload") ?: ""
                    val silent = call.argument<Boolean>("silent") ?: false
                    val number = call.argument<Int>("number") ?: 1
                    showSystemNotification(
                        tag = tag,
                        id = id,
                        title = title,
                        body = body,
                        lines = lines,
                        summaryText = summaryText,
                        payload = payload,
                        silent = silent,
                        number = number
                    )
                    result.success(true)
                }

                "cancelNotification" -> {
                    val tag = call.argument<String>("tag") ?: "novaroom"
                    val id = call.argument<Int>("id") ?: 1001
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancel(tag, id)
                    result.success(true)
                }

                "cancelAll" -> {
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancelAll()
                    result.success(true)
                }

                "consumeInitialPayload" -> {
                    val value = initialPayload
                    initialPayload = null
                    result.success(value)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_NOTIF_PERMISSION) {
            val pending = pendingPermissionResult
            pendingPermissionResult = null
            pending?.success(if (isNotificationPermissionGranted()) "granted" else "denied")
        }
    }

    private fun isNotificationPermissionGranted(): Boolean {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 33) {
            val runtimeGranted =
                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
            if (!runtimeGranted) return false
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            nm.areNotificationsEnabled()
        } else {
            true
        }
    }

    private fun openAppNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            }
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = android.net.Uri.parse("package:$packageName")
            }
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }

    private fun ensureNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val alertsChannel = NotificationChannel(
            CHANNEL_ALERTS_ID,
            "اعلان‌های نواروم",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "اعلان پیام‌ها و بازی‌های شطرنج نواروم"
            enableVibration(true)
            setShowBadge(true)
        }

        val silentChannel = NotificationChannel(
            CHANNEL_SILENT_ID,
            "اعلان‌های بی‌صدا",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "به‌روزرسانی بی‌صدای اعلان‌های متوالی"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(true)
        }

        nm.createNotificationChannel(alertsChannel)
        nm.createNotificationChannel(silentChannel)
    }

    @Suppress("DEPRECATION")
    private fun showSystemNotification(
        tag: String,
        id: Int,
        title: String,
        body: String,
        lines: List<String>?,
        summaryText: String?,
        payload: String,
        silent: Boolean,
        number: Int
    ) {
        if (!isNotificationPermissionGranted()) return
        ensureNotificationChannels()

        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = if (silent) CHANNEL_SILENT_ID else CHANNEL_ALERTS_ID

        val tapIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_PAYLOAD, payload)
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            tag.hashCode() + id,
            tapIntent,
            piFlags
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, channelId)
        } else {
            Notification.Builder(this)
        }

        builder
            .setSmallIcon(R.drawable.ic_stat_badge)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setOnlyAlertOnce(silent)
            .setContentIntent(pendingIntent)
            .setNumber(number.coerceAtLeast(1))

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            if (silent) {
                builder.setPriority(Notification.PRIORITY_LOW)
            } else {
                builder.setPriority(Notification.PRIORITY_HIGH)
                builder.setDefaults(Notification.DEFAULT_ALL)
            }
        }

        if (!lines.isNullOrEmpty() && lines.size > 1) {
            val inbox = Notification.InboxStyle()
            for (line in lines.takeLast(5)) {
                inbox.addLine(line)
            }
            if (!summaryText.isNullOrEmpty()) {
                inbox.setSummaryText(summaryText)
            }
            builder.setStyle(inbox)
        } else if (body.length > 42) {
            builder.setStyle(Notification.BigTextStyle().bigText(body))
        }

        nm.notify(tag, id, builder.build())
    }
}
