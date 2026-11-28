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

/** Paths shared with the phone bridge (android/app/.../wear/WearBridge.kt). */
object WearPaths {
    const val STATE = "/tawabti/state"
    const val TASBIH_SET = "/tawabti/tasbih/set"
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

data class Prayer(val name: String, val at: Long, val time: String, val done: Boolean)

data class WatchState(
    val connected: Boolean = false,
    val arabic: Boolean = true,
    val rtl: Boolean = true,
    val labels: Map<String, String> = emptyMap(),
    val tasbih: Tasbih = Tasbih("SubhanAllah", "سبحان الله", 0, 33),
    val umrah: Umrah = Umrah(false, "", "", 0, ""),
    val prayers: List<Prayer> = emptyList(),
    val tomorrow: Prayer? = null,
    val umrahPending: Boolean = false,
) {
    fun label(key: String, fallback: String) = labels[key]?.takeIf { it.isNotEmpty() } ?: fallback
}

/**
 * Phone state arrives as one JSON DataItem; the watch sends small messages
 * back. The tasbih count is kept on the watch as well, so counting works
 * with the phone out of reach: an unsent count is "dirty" and wins until
 * the phone echoes it back.
 */
class WatchStore(private val context: Context) : DataClient.OnDataChangedListener {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val prefs = context.getSharedPreferences("watch", Context.MODE_PRIVATE)
    private val _state = MutableStateFlow(
        WatchState(
            tasbih = Tasbih(
                prefs.getString("tasbih_key", "SubhanAllah")!!,
                prefs.getString("tasbih_label", "سبحان الله")!!,
                prefs.getInt("tasbih_count", 0),
                prefs.getInt("tasbih_target", 33),
            ),
        ),
    )
    val state: StateFlow<WatchState> = _state

    private var dirty: Boolean
        get() = prefs.getBoolean("tasbih_dirty", false)
        set(value) { prefs.edit().putBoolean("tasbih_dirty", value).apply() }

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
        val names = json.optJSONObject("tasbihNames")
        val phoneTasbih = json.optJSONObject("tasbih")?.let {
            val key = it.optString("dhikr", "SubhanAllah")
            Tasbih(key, names?.optString(key)?.takeIf { n -> n.isNotEmpty() } ?: key, it.optInt("count"), it.optInt("target", 33).coerceAtLeast(1))
        }
        val local = _state.value.tasbih
        val tasbih = when {
            phoneTasbih == null -> local
            !dirty -> phoneTasbih
            phoneTasbih.count == local.count && phoneTasbih.key == local.key -> { dirty = false; phoneTasbih }
            else -> { sendTasbih(local); local.copy(label = phoneTasbih.label.takeIf { phoneTasbih.key == local.key } ?: local.label) }
        }
        saveTasbih(tasbih)
        val umrah = json.optJSONObject("umrah")?.let {
            Umrah(it.optBoolean("active"), it.optString("title"), it.optString("body"), it.optInt("progress"), it.optString("idle"))
        } ?: _state.value.umrah
        val prayersJson = json.optJSONObject("prayers")
        val prayers = prayersJson?.optJSONArray("items")?.let { arr ->
            (0 until arr.length()).map { i ->
                val p = arr.getJSONObject(i)
                Prayer(p.optString("name"), p.optLong("at"), p.optString("time"), p.optBoolean("done"))
            }
        } ?: _state.value.prayers
        val tomorrow = prayersJson?.optJSONObject("tomorrow")?.let {
            Prayer(it.optString("name"), it.optLong("at"), it.optString("time"), false)
        } ?: _state.value.tomorrow
        _state.value = _state.value.copy(
            connected = true,
            arabic = lang == "ar",
            rtl = lang == "ar" || lang == "ur",
            labels = labels,
            tasbih = tasbih,
            umrah = umrah,
            prayers = prayers,
            tomorrow = tomorrow,
            umrahPending = false,
        )
    }

    fun tasbihPlus() = setCount(_state.value.tasbih.count + 1)

    fun tasbihUndo() {
        val count = _state.value.tasbih.count
        if (count > 0) setCount(count - 1)
    }

    private fun setCount(count: Int) {
        val next = _state.value.tasbih.copy(count = count)
        dirty = true
        saveTasbih(next)
        _state.value = _state.value.copy(tasbih = next)
        sendTasbih(next)
    }

    private fun saveTasbih(t: Tasbih) {
        prefs.edit()
            .putString("tasbih_key", t.key)
            .putString("tasbih_label", t.label)
            .putInt("tasbih_count", t.count)
            .putInt("tasbih_target", t.target)
            .apply()
    }

    private fun sendTasbih(t: Tasbih) {
        val body = JSONObject().put("dhikr", t.key).put("target", t.target).put("count", t.count)
        send(WearPaths.TASBIH_SET, body.toString().toByteArray())
    }

    fun umrahStep(forward: Boolean) {
        _state.value = _state.value.copy(umrahPending = true)
        send(if (forward) WearPaths.UMRAH_ROUND else WearPaths.UMRAH_UNDO, ByteArray(0))
    }

    /** Sends to every connected phone; failures leave dirty data for later. */
    private fun send(path: String, data: ByteArray) {
        scope.launch {
            runCatching {
                val nodes = Wearable.getNodeClient(context).connectedNodes.await()
                if (nodes.isEmpty()) {
                    _state.value = _state.value.copy(connected = false, umrahPending = false)
                }
                nodes.forEach { Wearable.getMessageClient(context).sendMessage(it.id, path, data).await() }
            }.onFailure {
                _state.value = _state.value.copy(connected = false, umrahPending = false)
            }
        }
    }
}
