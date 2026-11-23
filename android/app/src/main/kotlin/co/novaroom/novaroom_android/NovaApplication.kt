package co.novaroom.novaroom_android

import android.app.Application
import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

class NovaApplication : Application() {
    companion object {
        const val ENGINE_ID = "novaroom_main_engine"

        @Synchronized
        fun ensureEngine(context: Context): FlutterEngine {
            val cache = FlutterEngineCache.getInstance()
            val existing = cache.get(ENGINE_ID)
            if (existing != null) {
                return existing
            }
            val appCtx = context.applicationContext
            val engine = FlutterEngine(appCtx)
            NovaNotificationBridge.register(appCtx, engine)
            NovaMediaBridge.register(appCtx, engine)
            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint.createDefault()
            )
            cache.put(ENGINE_ID, engine)
            return engine
        }
    }
}
