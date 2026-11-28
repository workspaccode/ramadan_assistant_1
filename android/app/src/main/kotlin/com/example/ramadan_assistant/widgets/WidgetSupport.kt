package com.example.ramadan_assistant.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.appwidget.AppWidgetProviderInfo
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.widget.RemoteViews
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
    /** The widget as it looks right now; identical for every placed copy. */
    abstract fun build(context: Context): RemoteViews

    open fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = build(context)
        for (id in ids) manager.updateAppWidget(id, views)
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        render(context, manager, ids)

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_WIDGETS_REFRESH) {
            redrawAll(context)
            WidgetPreviews.publish(context, this)
        }
    }

    fun redrawAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, javaClass))
        if (ids.isNotEmpty()) render(context, manager, ids)
    }
}

/**
 * Android 15+ widget pickers show a "generated preview": the real widget
 * with the user's own data instead of a static picture. Older pickers and
 * other launchers fall back to previewLayout (Android 12-14) and then to
 * previewImage, both declared in res/xml/widget_*_info.xml.
 *
 * setWidgetPreview is rate limited (about two calls an hour), so a preview
 * is only pushed when what it shows meaningfully changes: the language,
 * the app version, or whether the app has sent data yet.
 */
object WidgetPreviews {
    private const val PREFS = "tawabti_widget_previews"

    fun publish(context: Context, widget: TawabtiWidget) {
        if (Build.VERSION.SDK_INT < 35) return
        val app = context.applicationContext
        val provider = ComponentName(app, widget.javaClass)
        val prefs = app.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val signature = signature(app)
        if (prefs.getString(provider.className, null) == signature) return
        val published = runCatching {
            AppWidgetManager.getInstance(app).setWidgetPreview(
                provider,
                AppWidgetProviderInfo.WIDGET_CATEGORY_HOME_SCREEN,
                widget.build(app),
            )
        }.getOrDefault(false)
        // Rate-limited or refused: try again on a later refresh.
        if (published) prefs.edit().putString(provider.className, signature).apply()
    }

    private fun signature(context: Context): String {
        val language = WidgetData.prefs(context).getString("flutter.language_code", "") ?: ""
        val hasData = WidgetData.prefs(context).contains("flutter.widget_prayers")
        val version = runCatching {
            context.packageManager.getPackageInfo(context.packageName, 0).longVersionCode
        }.getOrDefault(0L)
        return "$language|$version|$hasData"
    }
}
