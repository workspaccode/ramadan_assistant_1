package com.example.ramadan_assistant.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import com.example.ramadan_assistant.MainActivity
import org.json.JSONObject

/** Must match TawabtiWidgetsPlugin.ACTION_REFRESH in packages/tawabti_widgets. */
const val ACTION_WIDGETS_REFRESH = "app.tawabti.WIDGETS_REFRESH"

/**
 * The widgets read what Flutter's shared_preferences wrote: the file is
 * "FlutterSharedPreferences" and every key carries the "flutter." prefix.
 * All text arrives already localized; the widgets only lay it out.
 */
object WidgetData {
    private const val FILE = "FlutterSharedPreferences"
    private const val PREFIX = "flutter."

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    fun json(context: Context, key: String): JSONObject? =
        prefs(context).getString(PREFIX + key, null)?.let {
            runCatching { JSONObject(it) }.getOrNull()
        }

    fun putJson(context: Context, key: String, value: JSONObject) {
        // commit(): the widget redraws right after and must read the new value.
        prefs(context).edit().putString(PREFIX + key, value.toString()).commit()
    }

    /** Opens the app on a feature through the existing shortcut route. */
    fun openApp(context: Context, shortcut: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java)
            .setAction("app.tawabti.OPEN_SHORTCUT")
            .putExtra("tawabti_shortcut", shortcut)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    /** Arabic-Indic digits for Arabic text, matching the app. */
    fun digits(value: Int, arabic: Boolean): String {
        val text = value.toString()
        if (!arabic) return text
        return text.map { if (it in '0'..'9') "٠١٢٣٤٥٦٧٨٩"[it - '0'] else it }.joinToString("")
    }
}

/** Shared plumbing: redraw on the system update and on the app's refresh. */
abstract class TawabtiWidget : AppWidgetProvider() {
    abstract fun render(context: Context, manager: AppWidgetManager, ids: IntArray)

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        render(context, manager, ids)

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_WIDGETS_REFRESH) redrawAll(context)
    }

    fun redrawAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, javaClass))
        if (ids.isNotEmpty()) render(context, manager, ids)
    }
}
