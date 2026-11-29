package com.example.ramadan_assistant.widgets

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.view.View
import android.widget.RemoteViews
import com.example.ramadan_assistant.R
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Next prayer with a live countdown and today's five prayers (✓ for those
 * marked «صلّيت» in the app). Redraws itself at the next prayer time, so it
 * stays right without the app running until the stored day runs out.
 */
class PrayerWidget : TawabtiWidget() {
    override fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
        super.render(context, manager, ids)
        nextPrayer(context)?.optLong("at")?.let { scheduleRedraw(context, it + 15_000) }
    }

    private fun nextPrayer(context: Context): JSONObject? {
        val data = WidgetData.json(context, "widget_prayers") ?: return null
        val now = System.currentTimeMillis()
        val items = data.optJSONArray("items")
        if (items != null) {
            for (i in 0 until items.length()) {
                val item = items.getJSONObject(i)
                if (item.optLong("at") > now) return item
            }
        }
        return data.optJSONObject("tomorrow")?.takeIf { it.optLong("at") > now }
    }

    override fun build(context: Context): RemoteViews {
        val data = WidgetData.json(context, "widget_prayers")
        val now = System.currentTimeMillis()
        val items = data?.optJSONArray("items")
        val labels = data?.optJSONObject("labels")
        var next: JSONObject? = null
        if (items != null) {
            for (i in 0 until items.length()) {
                val item = items.getJSONObject(i)
                if (item.optLong("at") > now) { next = item; break }
            }
        }
        if (next == null) {
            next = data?.optJSONObject("tomorrow")?.takeIf { it.optLong("at") > now }
        }
        val dayIds = intArrayOf(R.id.prayer_d0, R.id.prayer_d1, R.id.prayer_d2, R.id.prayer_d3, R.id.prayer_d4)
        run {
            val views = RemoteViews(context.packageName, R.layout.widget_prayer)
            views.setOnClickPendingIntent(R.id.widget_root, WidgetData.openApp(context, "prayers", 100))
            if (data == null || next == null) {
                views.setTextViewText(R.id.prayer_label, "")
                views.setTextViewText(
                    R.id.prayer_name,
                    labels?.optString("stale")?.takeIf { it.isNotEmpty() }
                        ?: context.getString(R.string.widget_open_app),
                )
                views.setTextViewText(R.id.prayer_time, "")
                views.setViewVisibility(R.id.prayer_countdown, View.GONE)
            } else {
                views.setTextViewText(R.id.prayer_label, labels?.optString("next") ?: "")
                views.setTextViewText(R.id.prayer_name, next.optString("name"))
                views.setTextViewText(R.id.prayer_time, next.optString("time"))
                views.setViewVisibility(R.id.prayer_countdown, View.VISIBLE)
                val base = SystemClock.elapsedRealtime() + (next.optLong("at") - now)
                views.setChronometer(
                    R.id.prayer_countdown,
                    base,
                    "${labels?.optString("in") ?: ""} %s",
                    true,
                )
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    views.setChronometerCountDown(R.id.prayer_countdown, true)
                }
            }
            for ((index, viewId) in dayIds.withIndex()) {
                val item = items?.optJSONObject(index)
                if (item == null) {
                    views.setViewVisibility(viewId, View.GONE)
                    continue
                }
                views.setViewVisibility(viewId, View.VISIBLE)
                val done = item.optBoolean("done")
                val isNext = item.optLong("at") == next?.optLong("at")
                val mark = if (done) "✓" else item.optString("time")
                views.setTextViewText(viewId, item.optString("name") + "\n" + mark)
                views.setTextColor(
                    viewId,
                    context.getColor(
                        when {
                            done -> R.color.widget_done
                            isNext -> R.color.widget_gold
                            else -> R.color.widget_text_dim
                        },
                    ),
                )
            }
            return views
        }
    }

    /** Inexact, so it needs no exact-alarm permission; a minute late is fine. */
    private fun scheduleRedraw(context: Context, at: Long) {
        val alarms = context.getSystemService(AlarmManager::class.java) ?: return
        val intent = Intent(context, PrayerWidget::class.java).setAction(ACTION_WIDGETS_REFRESH)
        val pending = PendingIntent.getBroadcast(
            context, 101, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        alarms.set(AlarmManager.RTC, at, pending)
    }
}

/**
 * The current dhikr with «+١». Counting happens right here, on the home
 * screen: the count is the app's own saved value ("tasbih_current"), which
 * the app reads back when it opens or returns to the foreground.
 */
class TasbihWidget : TawabtiWidget() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_PLUS) {
            increment(context)
            vibrate(context)
            redrawAll(context)
            return
        }
        super.onReceive(context, intent)
    }

    private fun current(context: Context): JSONObject =
        WidgetData.json(context, "tasbih_current")
            ?: JSONObject().put("dhikr", "SubhanAllah").put("target", 33).put("count", 0)

    private fun increment(context: Context) {
        val snapshot = current(context)
        snapshot.put("count", snapshot.optInt("count") + 1)
        WidgetData.putJson(context, "tasbih_current", snapshot)
        TasbihMilestone.check(context, snapshot)
    }

    private fun vibrate(context: Context) {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Vibrator::class.java)
        }
        if (vibrator?.hasVibrator() == true && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createOneShot(30, VibrationEffect.DEFAULT_AMPLITUDE))
        }
    }

    override fun build(context: Context): RemoteViews {
        val snapshot = current(context)
        val labels = WidgetData.json(context, "widget_tasbih_labels")
        val arabic = WidgetData.prefs(context).getString("flutter.language_code", "ar") == "ar"
        val key = snapshot.optString("dhikr")
        val name = labels?.optJSONObject("names")?.optString(key)?.takeIf { it.isNotEmpty() } ?: key
        val count = snapshot.optInt("count")
        val target = snapshot.optInt("target", 33).coerceAtLeast(1)
        run {
            val views = RemoteViews(context.packageName, R.layout.widget_tasbih)
            views.setTextViewText(R.id.tasbih_name, name)
            views.setTextViewText(
                R.id.tasbih_count,
                "${WidgetData.digits(count, arabic)} / ${WidgetData.digits(target, arabic)}",
            )
            views.setProgressBar(R.id.tasbih_progress, target, count.coerceAtMost(target), false)
            views.setTextViewText(R.id.tasbih_plus, labels?.optString("plus")?.takeIf { it.isNotEmpty() } ?: "+1")
            val plus = PendingIntent.getBroadcast(
                context, 200,
                Intent(context, TasbihWidget::class.java).setAction(ACTION_PLUS),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            views.setOnClickPendingIntent(R.id.tasbih_plus, plus)
            views.setOnClickPendingIntent(R.id.widget_root, WidgetData.openApp(context, "tasbih", 201))
            return views
        }
    }

    companion object {
        const val ACTION_PLUS = "app.tawabti.TASBIH_PLUS"
    }
}

/** The Umrah step (stage and round) with progress; tap opens the guide. */
class UmrahWidget : TawabtiWidget() {
    override fun build(context: Context): RemoteViews {
        val data = WidgetData.json(context, "widget_umrah")
        val active = data?.optBoolean("active") == true
        run {
            val views = RemoteViews(context.packageName, R.layout.widget_umrah)
            views.setOnClickPendingIntent(R.id.widget_root, WidgetData.openApp(context, "umrah", 300))
            if (active) {
                views.setTextViewText(R.id.umrah_title, data!!.optString("title"))
                views.setTextViewText(R.id.umrah_body, data.optString("body"))
                views.setViewVisibility(R.id.umrah_body, View.VISIBLE)
                views.setViewVisibility(R.id.umrah_progress, View.VISIBLE)
                views.setProgressBar(R.id.umrah_progress, 100, data.optInt("progress"), false)
            } else {
                views.setTextViewText(
                    R.id.umrah_title,
                    data?.optString("idle")?.takeIf { it.isNotEmpty() }
                        ?: context.getString(R.string.widget_umrah_idle),
                )
                views.setViewVisibility(R.id.umrah_body, View.GONE)
                views.setViewVisibility(R.id.umrah_progress, View.GONE)
            }
            return views
        }
    }
}

/** Today's wird pages and whether they were confirmed today. */
class WirdWidget : TawabtiWidget() {
    override fun build(context: Context): RemoteViews {
        val data = WidgetData.json(context, "widget_wird")
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        // A status from another day is not today's: show the pages as pending.
        val done = data?.optBoolean("done") == true && data.optString("day") == today
        run {
            val views = RemoteViews(context.packageName, R.layout.widget_wird)
            views.setOnClickPendingIntent(R.id.widget_root, WidgetData.openApp(context, "worship", 400))
            if (data == null) {
                views.setTextViewText(R.id.wird_title, context.getString(R.string.widget_wird_name))
                // The hint goes in the small line; the big one is too narrow for it.
                views.setTextViewText(R.id.wird_range, "—")
                views.setTextViewText(R.id.wird_status, context.getString(R.string.widget_open_app))
            } else {
                views.setTextViewText(R.id.wird_title, data.optString("title"))
                views.setTextViewText(R.id.wird_range, data.optString("range"))
                views.setTextViewText(
                    R.id.wird_status,
                    if (done) "✓ ${data.optString("status")}" else data.optString("pending"),
                )
                views.setTextColor(
                    R.id.wird_status,
                    context.getColor(if (done) R.color.widget_done else R.color.widget_gold),
                )
            }
            return views
        }
    }
}
