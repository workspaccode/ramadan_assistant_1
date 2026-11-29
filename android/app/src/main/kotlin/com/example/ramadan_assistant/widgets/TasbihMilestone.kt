package com.example.ramadan_assistant.widgets

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.example.ramadan_assistant.R
import org.json.JSONObject

/**
 * "Target reached" alert for counts made outside the app (home-screen
 * widget, Wear OS watch). Mirrors TasbihLiveNotification in Dart: same
 * channel, notification id and "already announced" key, so a completion is
 * announced once whichever device reached it. Only while the lock-screen
 * counter is switched on.
 */
object TasbihMilestone {
    private const val CHANNEL = "tasbih_done"
    private const val NOTIFICATION_ID = 7709
    private const val KEY = "flutter.tasbih_milestone"

    fun check(context: Context, snapshot: JSONObject) {
        val prefs = WidgetData.prefs(context)
        if (!prefs.getBoolean("flutter.tasbih_live_enabled", false)) return
        val dhikr = snapshot.optString("dhikr")
        val count = snapshot.optInt("count")
        val target = snapshot.optInt("target", 33)
        if (count <= 0 || target <= 0 || count % target != 0) return
        val marker = "$dhikr|$count"
        if (prefs.getString(KEY, null) == marker) return
        prefs.edit().putString(KEY, marker).apply()

        val labels = WidgetData.json(context, "widget_tasbih_labels")
        val arabic = prefs.getString("flutter.language_code", "ar") == "ar"
        val name = labels?.optJSONObject("names")?.optString(dhikr)?.takeIf { it.isNotEmpty() } ?: dhikr
        val targetText = WidgetData.digits(target, arabic)
        val body = labels?.optString("done")?.takeIf { it.isNotEmpty() }
            ?.replace("{target}", targetText) ?: "✓ $targetText"
        show(context, "✓ $name · ${WidgetData.digits(count, arabic)}", body)
    }

    private fun show(context: Context, title: String, body: String) {
        val manager = NotificationManagerCompat.from(context)
        if (!manager.areNotificationsEnabled()) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            manager.getNotificationChannel(CHANNEL) == null
        ) {
            // Normally created by the app at start-up; this covers a widget
            // used before the app was ever opened.
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Tasbih completed", NotificationManager.IMPORTANCE_HIGH),
            )
        }
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.mipmap.launcher_icon)
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(WidgetData.openApp(context, "tasbih", 202))
            .build()
        try {
            manager.notify(NOTIFICATION_ID, notification)
        } catch (_: SecurityException) {
            /* Notification permission revoked meanwhile. */
        }
    }
}
