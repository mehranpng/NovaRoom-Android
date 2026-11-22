package co.novaroom.novaroom_android

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

object NovaNotificationBridge {
    private const val CHANNEL_NAME = "co.novaroom.novaroom_android/notifications"
    const val CHANNEL_ALERTS_ID = "novaroom_alerts"
    const val CHANNEL_SILENT_ID = "novaroom_silent"
    const val CHANNEL_BACKGROUND_ID = "novaroom_background"
    const val EXTRA_PAYLOAD = "nova_notification_payload"
    const val REQUEST_NOTIF_PERMISSION = 4209
    private const val PREFS_NAME = "novaroom_native_prefs"
    private const val KEY_BG_ENABLED = "bg_service_enabled"

    private var appContext: Context? = null
    private var notifChannel: MethodChannel? = null
    private var activityRef: WeakReference<MainActivity>? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var initialPayload: String? = null
    private var dartConsumedInitial = false

    fun register(context: Context, engine: FlutterEngine) {
        val ctx = context.applicationContext
        appContext = ctx
        ensureNotificationChannels(ctx)

        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        notifChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPermissionStatus" -> {
                    result.success(if (isNotificationPermissionGranted(ctx)) "granted" else "denied")
                }

                "promptPermissionOnLaunch" -> {
                    if (isNotificationPermissionGranted(ctx)) {
                        result.success("granted")
                    } else if (Build.VERSION.SDK_INT >= 33) {
                        val activity = activityRef?.get()
                        val hasRuntimeGrant =
                            ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                        if (!hasRuntimeGrant && activity != null) {
                            pendingPermissionResult?.success(
                                if (isNotificationPermissionGranted(ctx)) "granted" else "denied"
                            )
                            pendingPermissionResult = result
                            activity.requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQUEST_NOTIF_PERMISSION
                            )
                        } else {
                            result.success("denied")
                        }
                    } else {
                        result.success(if (isNotificationPermissionGranted(ctx)) "granted" else "denied")
                    }
                }

                "requestPermission" -> {
                    if (isNotificationPermissionGranted(ctx)) {
                        result.success("granted")
                    } else if (Build.VERSION.SDK_INT >= 33) {
                        val activity = activityRef?.get()
                        val hasRuntimeGrant =
                            ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                        if (!hasRuntimeGrant && activity != null) {
                            pendingPermissionResult?.success(
                                if (isNotificationPermissionGranted(ctx)) "granted" else "denied"
                            )
                            pendingPermissionResult = result
                            activity.requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQUEST_NOTIF_PERMISSION
                            )
                        } else {
                            openAppNotificationSettings(ctx)
                            result.success("denied")
                        }
                    } else {
                        openAppNotificationSettings(ctx)
                        result.success(if (isNotificationPermissionGranted(ctx)) "granted" else "denied")
                    }
                }

                "openNotificationSettings" -> {
                    openAppNotificationSettings(ctx)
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
                        context = ctx,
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
                    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancel(tag, id)
                    result.success(true)
                }

                "cancelAll" -> {
                    val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancelAll()
                    result.success(true)
                }

                "consumeInitialPayload" -> {
                    dartConsumedInitial = true
                    val value = initialPayload
                    initialPayload = null
                    result.success(value)
                }

                "setBackgroundServiceEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    setBackgroundServiceEnabled(ctx, enabled)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    fun attachActivity(activity: MainActivity) {
        activityRef = WeakReference(activity)
        appContext = activity.applicationContext
    }

    fun detachActivity(activity: MainActivity) {
        if (activityRef?.get() === activity) {
            activityRef = null
        }
    }

    fun dispatchPayload(payload: String?) {
        if (payload.isNullOrEmpty()) return
        val ch = notifChannel
        if (ch != null && dartConsumedInitial) {
            ch.invokeMethod("onNotificationTap", payload)
        } else {
            initialPayload = payload
        }
    }

    fun onPermissionResult(requestCode: Int) {
        if (requestCode == REQUEST_NOTIF_PERMISSION) {
            val pending = pendingPermissionResult
            pendingPermissionResult = null
            val ctx = appContext
            val granted = ctx != null && isNotificationPermissionGranted(ctx)
            pending?.success(if (granted) "granted" else "denied")
        }
    }

    fun isBackgroundServiceEnabled(context: Context): Boolean {
        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getBoolean(KEY_BG_ENABLED, false)
    }

    private fun setBackgroundServiceEnabled(context: Context, enabled: Boolean) {
        val appCtx = context.applicationContext
        appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_BG_ENABLED, enabled)
            .apply()
        if (enabled && isNotificationPermissionGranted(appCtx)) {
            NovaBackgroundService.start(appCtx)
        } else {
            NovaBackgroundService.stop(appCtx)
        }
    }

    fun isNotificationPermissionGranted(context: Context): Boolean {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 33) {
            val runtimeGranted =
                context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
            if (!runtimeGranted) return false
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            nm.areNotificationsEnabled()
        } else {
            true
        }
    }

    private fun openAppNotificationSettings(context: Context) {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            }
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:${context.packageName}")
            }
        }
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
    }

    fun ensureNotificationChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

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

        val bgChannel = NotificationChannel(
            CHANNEL_BACKGROUND_ID,
            "سرویس دریافت پیام در پس‌زمینه",
            NotificationManager.IMPORTANCE_MIN
        ).apply {
            description = "اتصال پایدار برای دریافت اعلان پیام‌های جدید"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }

        nm.createNotificationChannel(alertsChannel)
        nm.createNotificationChannel(silentChannel)
        nm.createNotificationChannel(bgChannel)
    }

    @Suppress("DEPRECATION")
    private fun showSystemNotification(
        context: Context,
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
        if (!isNotificationPermissionGranted(context)) return
        ensureNotificationChannels(context)

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = if (silent) CHANNEL_SILENT_ID else CHANNEL_ALERTS_ID

        val tapIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NEW_TASK
            putExtra(EXTRA_PAYLOAD, payload)
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            tag.hashCode() + id,
            tapIntent,
            piFlags
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            Notification.Builder(context)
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
