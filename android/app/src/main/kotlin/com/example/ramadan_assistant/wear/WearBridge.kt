package com.example.ramadan_assistant.wear

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.example.ramadan_assistant.widgets.ACTION_WIDGETS_REFRESH
import com.example.ramadan_assistant.widgets.WidgetData
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/** Paths shared with the watch app (android/wear/.../WatchStore.kt). */
object WearPaths {
    const val STATE = "/tawabti/state"
    const val TASBIH_SET = "/tawabti/tasbih/set"
    const val UMRAH_ROUND = "/tawabti/umrah/round"
    const val UMRAH_UNDO = "/tawabti/umrah/undo"
    const val SYNC = "/tawabti/sync"
}

/**
 * Phone → watch: one DataItem with everything the watch shows. Built from
 * the same data the home-screen widgets read, and pushed whenever they are
 * asked to redraw — from the app, a lock-screen action or the watch itself.
 */
object WearSync {
    fun push(context: Context) {
        val app = context.applicationContext
        val labels = WidgetData.json(app, "widget_wear_labels")
        val state = JSONObject()
            .put("lang", labels?.optString("lang") ?: "ar")
            .put("labels", labels?.optJSONObject("labels") ?: JSONObject())
            .put("tasbih", WidgetData.json(app, "tasbih_current") ?: JSONObject())
            .put(
                "tasbihNames",
                WidgetData.json(app, "widget_tasbih_labels")?.optJSONObject("names") ?: JSONObject(),
            )
            .put("umrah", WidgetData.json(app, "widget_umrah") ?: JSONObject())
            .put("prayers", WidgetData.json(app, "widget_prayers") ?: JSONObject())
        val request = PutDataMapRequest.create(WearPaths.STATE).apply {
            dataMap.putString("json", state.toString())
            // A changed timestamp makes every push a change the watch hears.
            dataMap.putLong("ts", System.currentTimeMillis())
        }.asPutDataRequest().setUrgent()
        Wearable.getDataClient(app).putDataItem(request)
            .addOnFailureListener { Log.d(TAG, "No watch reachable: ${it.message}") }
    }

    private const val TAG = "TawabtiWear"
}

/** Mirrors every widget refresh to the watch. */
class WearSyncReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_WIDGETS_REFRESH) WearSync.push(context)
    }
}

/**
 * Watch → phone. The tasbih count is plain data and is stored directly
 * (exactly where the app and the widget keep it). An Umrah step needs the
 * app's Dart repository, so it goes to the open app or, when the app is
 * closed, to a short-lived background Flutter engine.
 */
class WearBridgeService : WearableListenerService() {
    override fun onMessageReceived(event: MessageEvent) {
        when (event.path) {
            WearPaths.TASBIH_SET -> {
                val incoming = runCatching { JSONObject(String(event.data)) }.getOrNull() ?: return
                val count = incoming.optInt("count", -1)
                if (count < 0 || incoming.optString("dhikr").isEmpty()) return
                WidgetData.putJson(this, "tasbih_current", incoming)
                refresh()
            }
            WearPaths.UMRAH_ROUND -> runDart("umrah.round")
            WearPaths.UMRAH_UNDO -> runDart("umrah.undo")
            WearPaths.SYNC -> WearSync.push(this)
        }
    }

    private fun refresh() {
        sendBroadcast(Intent(ACTION_WIDGETS_REFRESH).setPackage(packageName))
    }

    private fun runDart(action: String) {
        val context = applicationContext
        Handler(Looper.getMainLooper()).post {
            val ui = WearDart.uiChannel
            if (ui != null) {
                ui.invokeMethod("action", action)
            } else {
                WearDart.runHeadless(context, action)
            }
        }
    }
}

/** Where watch steps meet Dart (lib/features/wear/wear_actions.dart). */
object WearDart {
    /** Set by MainActivity while the app's UI engine is alive. */
    @Volatile var uiChannel: MethodChannel? = null

    /** Runs `wearActionMain(action)` in a fresh engine, then destroys it. */
    fun runHeadless(context: Context, action: String) {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context)
        loader.ensureInitializationComplete(context, null)
        val engine = FlutterEngine(context)
        MethodChannel(engine.dartExecutor.binaryMessenger, "app.tawabti/wear_headless")
            .setMethodCallHandler { call, result ->
                result.success(null)
                if (call.method == "done") {
                    Handler(Looper.getMainLooper()).post { engine.destroy() }
                }
            }
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(
                loader.findAppBundlePath(),
                "package:ramadan_assistant/features/wear/wear_actions.dart",
                "wearActionMain",
            ),
            listOf(action),
        )
    }
}
