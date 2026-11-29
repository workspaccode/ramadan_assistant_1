package app.tawabti.wear

import android.os.Build
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.focusable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.rotary.onRotaryScrollEvent
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.foundation.lazy.ScalingLazyColumn
import androidx.wear.compose.material.Button
import androidx.wear.compose.material.ButtonDefaults
import androidx.wear.compose.material.Chip
import androidx.wear.compose.material.ChipDefaults
import androidx.wear.compose.material.CircularProgressIndicator
import androidx.wear.compose.material.MaterialTheme
import androidx.wear.compose.material.Scaffold
import androidx.wear.compose.material.Text
import androidx.wear.compose.material.TimeText
import kotlinx.coroutines.delay

private val Green = Color(0xFF3CC488)
private val Gold = Color(0xFFE0BB55)
private val Dim = Color(0xFF9AA59F)
private val Orange = Color(0xFFFF9F43)
private val Blue = Color(0xFF5AC8FA)
private val Red = Color(0xFFFF6B6B)
private val Surface = Color(0xFF1B2420)
private val Track = Color(0xFF2A3530)

private enum class Screen { HOME, TASBIH, UMRAH, PRAYER, WIRD }

class MainActivity : ComponentActivity() {
    private lateinit var store: WatchStore

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        store = WatchStore(applicationContext)
        setContent { App(store, ::buzz) }
    }

    override fun onStart() {
        super.onStart()
        store.start()
    }

    override fun onStop() {
        store.stop()
        super.onStop()
    }

    /** Short tick per count; a longer double pulse when a target is reached. */
    private fun buzz(strong: Boolean) {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Vibrator::class.java)
        } ?: return
        val effect = if (strong) {
            VibrationEffect.createWaveform(longArrayOf(0, 120, 80, 120), -1)
        } else {
            VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
        }
        vibrator.vibrate(effect)
    }
}

@Composable
private fun App(store: WatchStore, buzz: (Boolean) -> Unit) {
    val state by store.state.collectAsState()
    var screen by remember { mutableStateOf(Screen.HOME) }
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(Unit) {
        while (true) {
            now = System.currentTimeMillis()
            delay(1000)
        }
    }
    BackHandler(enabled = screen != Screen.HOME) { screen = Screen.HOME }
    CompositionLocalProvider(
        LocalLayoutDirection provides if (state.rtl) LayoutDirection.Rtl else LayoutDirection.Ltr,
    ) {
        MaterialTheme {
            Scaffold(timeText = { if (screen != Screen.TASBIH) TimeText() }) {
                when (screen) {
                    Screen.HOME -> Home(state, now) { screen = it }
                    Screen.TASBIH -> TasbihScreen(state, store, buzz)
                    Screen.UMRAH -> UmrahScreen(state, store, buzz)
                    Screen.PRAYER -> PrayerScreen(state, store, now, buzz)
                    Screen.WIRD -> WirdScreen(state, store, buzz)
                }
            }
        }
    }
}

/**
 * «اليوم»: the next prayer with a big countdown and four tiles (wird, qada,
 * tasbih, next appointment), then one card per feature to scroll with the
 * crown.
 */
@Composable
private fun Home(state: WatchState, now: Long, open: (Screen) -> Unit) {
    val next = nextPrayer(state, now)
    val day = state.day
    ScalingLazyColumn(modifier = Modifier.fillMaxSize()) {
        item {
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                modifier = Modifier.fillMaxWidth().clickable { open(Screen.PRAYER) },
            ) {
                Text(state.label("today", "اليوم"), color = Green, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                Text(next?.let { "${it.name} ${it.time}" } ?: "—", color = Dim, fontSize = 12.sp, maxLines = 1)
                Text(
                    next?.let { countdown(it.at - now, state.arabic) } ?: "--:--",
                    color = Green,
                    fontSize = 34.sp,
                    fontWeight = FontWeight.Bold,
                )
            }
        }
        item {
            Column(modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp)) {
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Tile(
                        value = when {
                            !state.wird.known -> "—"
                            state.wird.done -> "✓"
                            else -> state.wird.range.ifEmpty { "—" }
                        },
                        label = state.label("wird", "الورد"),
                        color = Green,
                        modifier = Modifier.weight(1f),
                    ) { open(Screen.WIRD) }
                    Tile(
                        value = day.qada ?: "—",
                        label = state.label("qada", "القضاء"),
                        color = Orange,
                        modifier = Modifier.weight(1f),
                    ) { open(Screen.PRAYER) }
                }
                Spacer(Modifier.height(6.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Tile(
                        value = digits(day.tasbihSaved + state.tasbih.count, state.arabic),
                        label = state.label("tasbihToday", "التسبيح"),
                        color = Blue,
                        modifier = Modifier.weight(1f),
                    ) { open(Screen.TASBIH) }
                    Tile(
                        value = day.eventTime ?: "—",
                        label = day.eventTitle ?: state.label("noEvent", "لا مواعيد"),
                        color = Red,
                        modifier = Modifier.weight(1f),
                        onClick = null,
                    )
                }
            }
        }
        item { NextPrayerCard(state, next, now) { open(Screen.PRAYER) } }
        if (state.wird.known) {
            item {
                Card(onClick = { open(Screen.WIRD) }) {
                    Text(state.wird.title.ifEmpty { state.label("wird", "الورد") }, color = Dim, fontSize = 12.sp)
                    Text(
                        if (state.wird.done) state.wird.status else state.wird.range,
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                    )
                    Spacer(Modifier.height(6.dp))
                    Bar(if (state.wird.done) 1f else 0f, Green)
                }
            }
        }
        item {
            Card(onClick = { open(Screen.TASBIH) }) {
                Text(state.label("tasbih", "التسبيح"), color = Dim, fontSize = 12.sp)
                Text(
                    "${state.tasbih.label} · ${digits(state.tasbih.count, state.arabic)} / ${digits(state.tasbih.target, state.arabic)}",
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                Spacer(Modifier.height(6.dp))
                Bar((state.tasbih.count % state.tasbih.target).toFloat() / state.tasbih.target, Blue)
            }
        }
        item {
            Card(onClick = { open(Screen.UMRAH) }) {
                Text(state.label("umrah", "العمرة"), color = Dim, fontSize = 12.sp)
                Text(
                    if (state.umrah.active) state.umrah.title else state.umrah.idle.ifEmpty { "—" },
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                    maxLines = 2,
                )
                if (state.umrah.active) {
                    Spacer(Modifier.height(6.dp))
                    Bar(state.umrah.progress / 100f, Gold)
                }
            }
        }
        val eventTitle = day.eventTitle
        if (eventTitle != null) {
            item {
                Card(onClick = null) {
                    Text(eventTitle, color = Dim, fontSize = 12.sp, maxLines = 1)
                    Text(day.eventTime ?: "", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Red)
                }
            }
        }
        if (!state.connected) {
            item {
                Text(
                    state.label("noPhone", "افتح ثوابتي على الهاتف"),
                    color = Dim,
                    fontSize = 12.sp,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(top = 6.dp),
                )
            }
        }
    }
}

@Composable
private fun Tile(
    value: String,
    label: String,
    color: Color,
    modifier: Modifier = Modifier,
    onClick: (() -> Unit)?,
) {
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = modifier
            .background(Surface, RoundedCornerShape(14.dp))
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .padding(vertical = 8.dp, horizontal = 4.dp),
    ) {
        Text(value, color = color, fontSize = 18.sp, fontWeight = FontWeight.Bold, maxLines = 1)
        Text(label, color = Dim, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun Card(onClick: (() -> Unit)?, content: @Composable () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(Surface, RoundedCornerShape(18.dp))
            .then(if (onClick != null) Modifier.clickable(onClick = onClick) else Modifier)
            .padding(horizontal = 14.dp, vertical = 10.dp),
    ) { content() }
}

@Composable
private fun Bar(progress: Float, color: Color) {
    Box(modifier = Modifier.fillMaxWidth().height(5.dp).background(Track, RoundedCornerShape(3.dp))) {
        Box(
            modifier = Modifier
                .fillMaxWidth(progress.coerceIn(0f, 1f))
                .height(5.dp)
                .background(color, RoundedCornerShape(3.dp)),
        )
    }
}

/** Next prayer with a ring for how much of the wait has passed. */
@Composable
private fun NextPrayerCard(state: WatchState, next: Prayer?, now: Long, onClick: () -> Unit) {
    Card(onClick = onClick) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(modifier = Modifier.weight(1f)) {
                Text(state.label("next", "الصلاة القادمة"), color = Dim, fontSize = 12.sp)
                Text(next?.name ?: "—", fontSize = 18.sp, fontWeight = FontWeight.Bold)
                Text(next?.time ?: "", fontSize = 14.sp)
                if (next != null) {
                    Text(
                        "${state.label("in", "بعد")} ${countdown(next.at - now, state.arabic)}",
                        color = Green,
                        fontSize = 12.sp,
                    )
                }
            }
            Box(contentAlignment = Alignment.Center, modifier = Modifier.size(44.dp)) {
                CircularProgressIndicator(
                    progress = waitProgress(state, next, now),
                    indicatorColor = Green,
                    trackColor = Track,
                    strokeWidth = 4.dp,
                    modifier = Modifier.fillMaxSize(),
                )
                Text("☀", color = Green, fontSize = 14.sp)
            }
        }
    }
}

/** Today's prayers: «صلّيت» on any prayer whose time has started. */
@Composable
private fun PrayerScreen(state: WatchState, store: WatchStore, now: Long, buzz: (Boolean) -> Unit) {
    val next = nextPrayer(state, now)
    ScalingLazyColumn(modifier = Modifier.fillMaxSize()) {
        item {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                Text(state.label("next", "الصلاة القادمة"), color = Green, fontSize = 12.sp)
                Text(next?.let { "${it.name} ${it.time}" } ?: "—", fontWeight = FontWeight.Bold)
                Text(
                    next?.let { countdown(it.at - now, state.arabic) } ?: "",
                    color = Gold,
                    fontSize = 22.sp,
                    fontWeight = FontWeight.Bold,
                )
            }
        }
        val qada = state.day.qada
        if (qada != null) {
            item { Text("${state.label("qada", "القضاء")}: $qada", color = Orange, fontSize = 12.sp) }
        }
        state.prayers.forEach { prayer ->
            item {
                val started = prayer.at <= now
                val pending = prayer.key in state.prayersPending
                Chip(
                    onClick = {
                        if (!prayer.done && started && !pending) {
                            store.markPrayed(prayer)
                            buzz(false)
                        }
                    },
                    enabled = prayer.done || started,
                    label = { Text(prayer.name, maxLines = 1) },
                    secondaryLabel = {
                        Text(
                            if (prayer.done || !started) prayer.time
                            else "${prayer.time} · ${state.label("prayed", "صلّيت")}?",
                            maxLines = 1,
                        )
                    },
                    icon = {
                        Text(
                            when {
                                prayer.done -> "✓"
                                pending -> "…"
                                else -> "○"
                            },
                            color = if (prayer.done) Green else Dim,
                            fontSize = 18.sp,
                        )
                    },
                    colors = if (prayer.done) {
                        ChipDefaults.chipColors(backgroundColor = Color(0xFF153826))
                    } else {
                        ChipDefaults.secondaryChipColors()
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }
}

/** Today's wird and «أتممت الورد». */
@Composable
private fun WirdScreen(state: WatchState, store: WatchStore, buzz: (Boolean) -> Unit) {
    val w = state.wird
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
        modifier = Modifier.fillMaxSize().padding(horizontal = 18.dp, vertical = 24.dp),
    ) {
        if (!w.known) {
            Text(state.label("noPhone", "افتح ثوابتي على الهاتف"), color = Dim, textAlign = TextAlign.Center)
            return@Column
        }
        Text(w.title.ifEmpty { state.label("wird", "الورد") }, color = Green, fontSize = 13.sp)
        Text(w.range, fontSize = 26.sp, fontWeight = FontWeight.Bold)
        Text(if (w.done) w.status else w.pending, color = if (w.done) Green else Gold, fontSize = 13.sp)
        Spacer(Modifier.height(10.dp))
        if (!w.done) {
            Button(
                onClick = { store.markWirdDone(); buzz(true) },
                enabled = !state.wirdPending,
                colors = ButtonDefaults.buttonColors(backgroundColor = Green),
                modifier = Modifier.fillMaxWidth().height(48.dp),
            ) {
                Text(state.label("wirdDone", "أتممت الورد"), color = Color.Black, fontWeight = FontWeight.Bold, maxLines = 1)
            }
        }
    }
}

/** Share of the wait from the previous prayer to [next] that has passed. */
private fun waitProgress(state: WatchState, next: Prayer?, now: Long): Float {
    if (next == null) return 0f
    val previous = state.prayers.lastOrNull { it.at <= now }?.at ?: return 0f
    val span = (next.at - previous).coerceAtLeast(1)
    return ((now - previous).toFloat() / span).coerceIn(0f, 1f)
}

/**
 * The whole face counts: tap anywhere or turn the crown. A tick on each
 * count and a double pulse at the target, so it works without looking.
 */
@Composable
private fun TasbihScreen(state: WatchState, store: WatchStore, buzz: (Boolean) -> Unit) {
    val t = state.tasbih
    val focus = remember { FocusRequester() }
    var crown by remember { mutableFloatStateOf(0f) }
    fun plus() {
        store.tasbihPlus()
        buzz((t.count + 1) % t.target == 0)
    }
    LaunchedEffect(Unit) { focus.requestFocus() }
    Box(
        contentAlignment = Alignment.Center,
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black)
            .onRotaryScrollEvent {
                crown += it.verticalScrollPixels
                // One count per crown detent-sized turn, forward only.
                while (crown > 40f) {
                    crown -= 40f
                    plus()
                }
                if (crown < -40f) crown = 0f
                true
            }
            .focusRequester(focus)
            .focusable()
            .semantics { contentDescription = "${t.label} ${t.count} / ${t.target}" }
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
            ) { plus() },
    ) {
        CircularProgressIndicator(
            progress = ((t.count % t.target).toFloat() / t.target).let {
                if (t.count > 0 && t.count % t.target == 0) 1f else it
            },
            indicatorColor = Green,
            trackColor = Color(0xFF1F2A25),
            strokeWidth = 6.dp,
            modifier = Modifier.fillMaxSize().padding(4.dp),
        )
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Text(t.label, color = Green, fontSize = 14.sp, maxLines = 1)
            Text(
                digits(t.count, state.arabic),
                color = Color.White,
                fontSize = 52.sp,
                fontWeight = FontWeight.Bold,
            )
            Text(
                "/ ${digits(t.target, state.arabic)}",
                color = Dim,
                fontSize = 13.sp,
            )
            Spacer(Modifier.height(6.dp))
            Button(
                onClick = { store.tasbihUndo(); buzz(false) },
                enabled = t.count > 0,
                colors = ButtonDefaults.secondaryButtonColors(),
                modifier = Modifier.height(32.dp),
            ) {
                Text(state.label("undo", "تراجع"), fontSize = 12.sp)
            }
        }
    }
}

/** The current round and one big «أتممت الشوط» button. */
@Composable
private fun UmrahScreen(state: WatchState, store: WatchStore, buzz: (Boolean) -> Unit) {
    val u = state.umrah
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
        modifier = Modifier.fillMaxSize().padding(horizontal = 18.dp, vertical = 24.dp),
    ) {
        if (!u.active) {
            Text(
                u.idle.ifEmpty { state.label("noPhone", "افتح ثوابتي على الهاتف") },
                textAlign = TextAlign.Center,
                color = Dim,
            )
            return@Column
        }
        Text(
            u.title,
            color = Gold,
            fontWeight = FontWeight.Bold,
            textAlign = TextAlign.Center,
            maxLines = 2,
        )
        Spacer(Modifier.height(4.dp))
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(6.dp)
                .background(Color(0xFF2A2412), RoundedCornerShape(3.dp)),
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth(u.progress.coerceIn(0, 100) / 100f)
                    .height(6.dp)
                    .background(Gold, RoundedCornerShape(3.dp)),
            )
        }
        Spacer(Modifier.height(8.dp))
        Button(
            onClick = { store.umrahStep(forward = true); buzz(true) },
            enabled = !state.umrahPending,
            colors = ButtonDefaults.buttonColors(backgroundColor = Gold),
            modifier = Modifier.fillMaxWidth().height(56.dp),
        ) {
            Text(
                state.label("round", "أتممت الشوط"),
                color = Color.Black,
                fontWeight = FontWeight.Bold,
            )
        }
        Spacer(Modifier.height(6.dp))
        Button(
            onClick = { store.umrahStep(forward = false); buzz(false) },
            enabled = !state.umrahPending,
            colors = ButtonDefaults.secondaryButtonColors(),
            modifier = Modifier.height(32.dp),
        ) {
            Text(state.label("undo", "تراجع"), fontSize = 12.sp)
        }
    }
}

private fun nextPrayer(state: WatchState, now: Long): Prayer? =
    state.prayers.firstOrNull { it.at > now } ?: state.tomorrow?.takeIf { it.at > now }

private fun countdown(ms: Long, arabic: Boolean): String {
    val total = (ms / 1000).coerceAtLeast(0)
    val h = total / 3600
    val m = (total % 3600) / 60
    val s = total % 60
    val text = if (h > 0) "%d:%02d:%02d".format(h, m, s) else "%02d:%02d".format(m, s)
    return if (arabic) text.map { if (it in '0'..'9') "٠١٢٣٤٥٦٧٨٩"[it - '0'] else it }.joinToString("") else text
}

private fun digits(value: Int, arabic: Boolean): String =
    if (arabic) value.toString().map { if (it in '0'..'9') "٠١٢٣٤٥٦٧٨٩"[it - '0'] else it }.joinToString("") else value.toString()
