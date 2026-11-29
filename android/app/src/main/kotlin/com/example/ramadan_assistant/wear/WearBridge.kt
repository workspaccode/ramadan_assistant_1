package com.example.ramadan_assistant.wear

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.example.ramadan_assistant.widgets.ACTION_WIDGETS_REFRESH
import com.example.ramadan_assistant.widgets.TasbihMilestone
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
    const val TASBIH_ADD = "/tawabti/tasbih/add"
    const val PRAYER_DONE = "/tawabti/prayer/done"
    const val WIRD_DONE = "/tawabti/wird/done"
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
            .put("wird", WidgetData.json(app, "widget_wird") ?: JSONObject())
            .put("day", WidgetData.json(app, "widget_wear_day") ?: JSONObject())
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
            WearPaths.TASBIH_ADD -> addTasbih(event.data)
            WearPaths.PRAYER_DONE -> {
                val body = runCatching { JSONObject(String(event.data)) }.getOrNull() ?: return
                val prayer = body.optString("prayer")
                val day = body.optString("day")
                if (prayer.matches(Regex("[a-z]+")) && day.matches(DAY)) {
                    runDart("prayer.done|$prayer|$day")
                }
            }
            WearPaths.WIRD_DONE -> {
                val day = runCatching { JSONObject(String(event.data)).optString("day") }.getOrNull() ?: return
                if (day.matches(DAY)) runDart("wird.done|$day")
            }
            WearPaths.UMRAH_ROUND -> runDart("umrah.round")
            WearPaths.UMRAH_UNDO -> runDart("umrah.undo")
            WearPaths.SYNC -> WearSync.push(this)
        }
    }

    /**
     * The watch sends what it counted ("+3", "-1"), not its total, so counts
     * made on the phone and on the watch at the same time add up instead of
     * one overwriting the other. A count for a dhikr the phone has since
     * changed away from is dropped.
     */
    private fun addTasbih(data: ByteArray) {
        val body = runCatching { JSONObject(String(data)) }.getOrNull() ?: return
        val delta = body.optInt("delta", 0)
        val dhikr = body.optString("dhikr")
        if (delta == 0 || dhikr.isEmpty()) return
        synchronized(WearBridgeService::class.java) {
            val current = WidgetData.json(this, "tasbih_current")
                ?: JSONObject().put("dhikr", dhikr).put("target", body.optInt("target", 33)).put("count", 0)
            if (current.optString("dhikr") != dhikr) return
            current.put("count", (current.optInt("count") + delta).coerceAtLeast(0))
            WidgetData.putJson(this, "tasbih_current", current)
            TasbihMilestone.check(this, current)
        }
        refresh()
    }

    private companion object {
        /** A local day as the app writes it: yyyy-MM-dd. */
        val DAY = Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}")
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
