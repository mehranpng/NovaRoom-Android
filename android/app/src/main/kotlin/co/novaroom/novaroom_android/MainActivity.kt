package co.novaroom.novaroom_android

import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun provideFlutterEngine(context: Context): FlutterEngine {
        return NovaApplication.ensureEngine(context)
    }

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        NovaNotificationBridge.attachActivity(this)
        NovaMediaBridge.attachActivity(this)
        NovaNotificationBridge.dispatchPayload(
            intent?.getStringExtra(NovaNotificationBridge.EXTRA_PAYLOAD)
        )
    }

    override fun onDestroy() {
        NovaNotificationBridge.detachActivity(this)
        NovaMediaBridge.detachActivity(this)
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        NovaNotificationBridge.dispatchPayload(
            intent.getStringExtra(NovaNotificationBridge.EXTRA_PAYLOAD)
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        NovaNotificationBridge.onPermissionResult(requestCode)
        NovaMediaBridge.onPermissionResult(requestCode)
    }
}
