package app.tawabti.wear

import android.content.Context
import android.net.Uri
import com.google.android.gms.wearable.DataClient
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.Wearable
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Paths shared with the phone bridge (android/app/.../wear/WearBridge.kt). */
object WearPaths {
    const val STATE = "/tawabti/state"
    const val TASBIH_ADD = "/tawabti/tasbih/add"
    const val PRAYER_DONE = "/tawabti/prayer/done"
    const val WIRD_DONE = "/tawabti/wird/done"
    const val UMRAH_ROUND = "/tawabti/umrah/round"
    const val UMRAH_UNDO = "/tawabti/umrah/undo"
    const val SYNC = "/tawabti/sync"
}

data class Tasbih(val key: String, val label: String, val count: Int, val target: Int)

data class Umrah(
    val active: Boolean,
    val title: String,
    val body: String,
    val progress: Int,
    val idle: String,
)

/** [key] is fajr…isha; [name] and [time] are already localized. */
data class Prayer(val key: String, val name: String, val at: Long, val time: String, val done: Boolean)

data class Wird(
    val known: Boolean = false,
    val title: String = "",
    val range: String = "",
    val done: Boolean = false,
    val status: String = "",
    val pending: String = "",
)

/** The rest of today, from the phone. */
data class Day(
    val qada: String? = null,
    val tasbihSaved: Int = 0,
    val eventTitle: String? = null,
    val eventTime: String? = null,
)

data class WatchState(
    val connected: Boolean = false,
    val arabic: Boolean = true,
    val rtl: Boolean = true,
    val labels: Map<String, String> = emptyMap(),
    /** [Tasbih.count] already includes what the watch counted but the phone has not confirmed. */
    val tasbih: Tasbih = Tasbih("SubhanAllah", "سبحان الله", 0, 33),
    val umrah: Umrah = Umrah(false, "", "", 0, ""),
    val prayers: List<Prayer> = emptyList(),
    val tomorrow: Prayer? = null,
    val wird: Wird = Wird(),
    val day: Day = Day(),
    val umrahPending: Boolean = false,
    val prayersPending: Set<String> = emptySet(),
    val wirdPending: Boolean = false,
) {
    fun label(key: String, fallback: String) = labels[key]?.takeIf { it.isNotEmpty() } ?: fallback
}

/**
 * Phone state arrives as one JSON DataItem; the watch sends small messages
 * back, and the phone applies them with the same code its own buttons use,
 * so a step taken on the watch or on the phone ends in the same result.
 *
 * Tasbih: the watch sends what it counted ("+3"), never its total, so counts
 * made on both devices at once add up. What could not be delivered yet
 * (phone out of reach) is kept and sent on the next contact.
 */
class WatchStore(private val context: Context) : DataClient.OnDataChangedListener {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val prefs = context.getSharedPreferences("watch", Context.MODE_PRIVATE)

    /** The phone's own count, as last heard. */
    private var base = prefs.getInt("tasbih_base", prefs.getInt("tasbih_count", 0))

    /** Counted here, not delivered yet. */
    private var unsent: Int
        get() = prefs.getInt("tasbih_unsent", 0)
        set(value) { prefs.edit().putInt("tasbih_unsent", value).apply() }

    /** Delivered, waiting for the phone's next state to include it. */
    private var inflight = 0

    private val _state = MutableStateFlow(
        WatchState(
            tasbih = Tasbih(
                prefs.getString("tasbih_key", "SubhanAllah")!!,
                prefs.getString("tasbih_label", "سبحان الله")!!,
                base + prefs.getInt("tasbih_unsent", 0),
                prefs.getInt("tasbih_target", 33),
            ),
        ),
    )
    val state: StateFlow<WatchState> = _state

    fun start() {
        Wearable.getDataClient(context).addListener(this)
        scope.launch {
            runCatching {
                val items = Wearable.getDataClient(context)
                    .getDataItems(Uri.parse("wear://*${WearPaths.STATE}")).await()
                items.forEach { apply(DataMapItem.fromDataItem(it).dataMap.getString("json")) }
                items.release()
            }
            send(WearPaths.SYNC, ByteArray(0))
            flushTasbih()
        }
    }

    fun stop() = Wearable.getDataClient(context).removeListener(this)

    override fun onDataChanged(events: DataEventBuffer) {
        events.forEach { event ->
            if (event.type == DataEvent.TYPE_CHANGED && event.dataItem.uri.path == WearPaths.STATE) {
                apply(DataMapItem.fromDataItem(event.dataItem).dataMap.getString("json"))
            }
        }
    }

    private fun apply(raw: String?) {
        val json = raw?.let { runCatching { JSONObject(it) }.getOrNull() } ?: return
        val lang = json.optString("lang", "ar")
        val labels = json.optJSONObject("labels")?.let { o ->
            o.keys().asSequence().associateWith { o.optString(it) }
        } ?: emptyMap()

        // Tasbih: the phone's count now includes everything delivered.
        val names = json.optJSONObject("tasbihNames")
        var tasbih = _state.value.tasbih
        json.optJSONObject("tasbih")?.let {
            val key = it.optString("dhikr", "SubhanAllah")
            if (key != tasbih.key) {
                // The phone switched dhikr: counts for the old one no longer apply.
                unsent = 0
            }
            inflight = 0
            base = it.optInt("count")
            tasbih = Tasbih(
                key,
                names?.optString(key)?.takeIf { n -> n.isNotEmpty() } ?: key,
                base + unsent,
                it.optInt("target", 33).coerceAtLeast(1),
            )
        }
        saveTasbih(tasbih)

        val umrah = json.optJSONObject("umrah")?.let {
            Umrah(it.optBoolean("active"), it.optString("title"), it.optString("body"), it.optInt("progress"), it.optString("idle"))
        } ?: _state.value.umrah
        val prayersJson = json.optJSONObject("prayers")
        val prayers = prayersJson?.optJSONArray("items")?.let { arr ->
            (0 until arr.length()).map { i ->
                val p = arr.getJSONObject(i)
                Prayer(p.optString("key"), p.optString("name"), p.optLong("at"), p.optString("time"), p.optBoolean("done"))
            }
        } ?: _state.value.prayers
        val tomorrow = prayersJson?.optJSONObject("tomorrow")?.let {
            Prayer("fajr", it.optString("name"), it.optLong("at"), it.optString("time"), false)
        } ?: _state.value.tomorrow
        val wird = json.optJSONObject("wird")?.takeIf { it.length() > 0 }?.let {
            // A status from another day is not today's.
            val today = it.optString("day") == today()
            Wird(true, it.optString("title"), it.optString("range"), it.optBoolean("done") && today, it.optString("status"), it.optString("pending"))
        } ?: _state.value.wird
        val day = json.optJSONObject("day")?.let {
            val event = it.optJSONObject("event")
            Day(
                qada = it.optString("qada").takeIf { q -> q.isNotEmpty() && q != "null" },
                tasbihSaved = it.optInt("tasbihSaved"),
                eventTitle = event?.optString("title"),
                eventTime = event?.optString("time"),
            )
        } ?: _state.value.day

        _state.value = _state.value.copy(
            connected = true,
            arabic = lang == "ar",
            rtl = lang == "ar" || lang == "ur",
            labels = labels,
            tasbih = tasbih,
            umrah = umrah,
            prayers = prayers,
            tomorrow = tomorrow,
            wird = wird,
            day = day,
            // The phone answered: what was waiting is now in its state.
            umrahPending = false,
            prayersPending = emptySet(),
            wirdPending = false,
        )
        if (unsent != 0) flushTasbih()
    }

    fun tasbihPlus() = count(+1)

    fun tasbihUndo() {
        if (_state.value.tasbih.count > 0) count(-1)
    }

    private fun count(delta: Int) {
        unsent += delta
        val next = _state.value.tasbih.copy(count = base + inflight + unsent)
        saveTasbih(next)
        _state.value = _state.value.copy(tasbih = next)
        flushTasbih()
    }

    private fun flushTasbih() {
        val delta = unsent
        if (delta == 0) return
        unsent = 0
        inflight += delta
        val t = _state.value.tasbih
        val body = JSONObject().put("dhikr", t.key).put("target", t.target).put("delta", delta)
        scope.launch {
            if (!send(WearPaths.TASBIH_ADD, body.toString().toByteArray())) {
                // Not delivered: keep it for the next contact.
                inflight -= delta
                unsent += delta
            }
        }
    }

    private fun saveTasbih(t: Tasbih) {
        prefs.edit()
            .putString("tasbih_key", t.key)
            .putString("tasbih_label", t.label)
            .putInt("tasbih_base", base)
            .putInt("tasbih_target", t.target)
            .apply()
    }

    fun umrahStep(forward: Boolean) {
        _state.value = _state.value.copy(umrahPending = true)
        scope.launch { send(if (forward) WearPaths.UMRAH_ROUND else WearPaths.UMRAH_UNDO, ByteArray(0)) }
    }

    /** «صلّيت» for one of today's prayers; recorded by the phone. */
    fun markPrayed(prayer: Prayer) {
        if (prayer.done || prayer.key.isEmpty()) return
        _state.value = _state.value.copy(prayersPending = _state.value.prayersPending + prayer.key)
        val body = JSONObject().put("prayer", prayer.key).put("day", dayOf(prayer.at))
        scope.launch {
            if (!send(WearPaths.PRAYER_DONE, body.toString().toByteArray())) {
                _state.value = _state.value.copy(prayersPending = _state.value.prayersPending - prayer.key)
            }
        }
    }

    /** «أتممت الورد» for today. */
    fun markWirdDone() {
        val wird = _state.value.wird
        if (!wird.known || wird.done) return
        _state.value = _state.value.copy(wirdPending = true)
        val body = JSONObject().put("day", today())
        scope.launch {
            if (!send(WearPaths.WIRD_DONE, body.toString().toByteArray())) {
                _state.value = _state.value.copy(wirdPending = false)
            }
        }
    }

    /** Sends to every connected phone; true when at least one received it. */
    private suspend fun send(path: String, data: ByteArray): Boolean = runCatching {
        val nodes = Wearable.getNodeClient(context).connectedNodes.await()
        nodes.forEach { Wearable.getMessageClient(context).sendMessage(it.id, path, data).await() }
        nodes.isNotEmpty()
    }.getOrDefault(false).also { delivered ->
        if (!delivered) _state.value = _state.value.copy(connected = false, umrahPending = false)
    }

    private fun today() = dayOf(System.currentTimeMillis())

    private fun dayOf(millis: Long) = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(millis))
}
