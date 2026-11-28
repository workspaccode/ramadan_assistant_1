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

private enum class Screen { HOME, TASBIH, UMRAH, PRAYER }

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
    BackHandler(enabled = screen != Screen.HOME) { screen = Screen.HOME }
    CompositionLocalProvider(
        LocalLayoutDirection provides if (state.rtl) LayoutDirection.Rtl else LayoutDirection.Ltr,
    ) {
        MaterialTheme {
            Scaffold(timeText = { if (screen != Screen.TASBIH) TimeText() }) {
                when (screen) {
                    Screen.HOME -> Home(state) { screen = it }
                    Screen.TASBIH -> TasbihScreen(state, store, buzz)
                    Screen.UMRAH -> UmrahScreen(state, store, buzz)
                    Screen.PRAYER -> PrayerScreen(state)
                }
            }
        }
    }
}

@Composable
private fun Home(state: WatchState, open: (Screen) -> Unit) {
    val next = nextPrayer(state, System.currentTimeMillis())
    ScalingLazyColumn(modifier = Modifier.fillMaxSize()) {
        item {
            Text(
                state.label("app", "ثوابتي"),
                color = Green,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.padding(bottom = 4.dp),
            )
        }
        item {
            HomeChip(
                state.label("tasbih", "التسبيح"),
                "${state.tasbih.label} · ${digits(state.tasbih.count, state.arabic)}",
            ) { open(Screen.TASBIH) }
        }
        item {
            HomeChip(
                state.label("umrah", "العمرة"),
                if (state.umrah.active) state.umrah.title else state.umrah.idle.ifEmpty { "—" },
            ) { open(Screen.UMRAH) }
        }
        item {
            HomeChip(
                state.label("next", "الصلاة القادمة"),
                next?.let { "${it.name} · ${it.time}" } ?: "—",
            ) { open(Screen.PRAYER) }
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
private fun HomeChip(title: String, subtitle: String, onClick: () -> Unit) {
    Chip(
        onClick = onClick,
        label = { Text(title, maxLines = 1, overflow = TextOverflow.Ellipsis) },
        secondaryLabel = { Text(subtitle, maxLines = 1, overflow = TextOverflow.Ellipsis) },
        colors = ChipDefaults.secondaryChipColors(),
        modifier = Modifier.fillMaxWidth(),
    )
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

/** Next prayer with a live countdown. */
@Composable
private fun PrayerScreen(state: WatchState) {
    var now by remember { mutableLongStateOf(System.currentTimeMillis()) }
    LaunchedEffect(Unit) {
        while (true) {
            now = System.currentTimeMillis()
            delay(1000)
        }
    }
    val next = nextPrayer(state, now)
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
        modifier = Modifier.fillMaxSize().padding(16.dp),
    ) {
        if (next == null) {
            Text(state.label("noPhone", "افتح ثوابتي على الهاتف"), color = Dim, textAlign = TextAlign.Center)
            return@Column
        }
        Text(state.label("next", "الصلاة القادمة"), color = Green, fontSize = 13.sp)
        Text(next.name, fontSize = 30.sp, fontWeight = FontWeight.Bold)
        Text(next.time, fontSize = 18.sp)
        Text(
            "${state.label("in", "بعد")} ${countdown(next.at - now, state.arabic)}",
            color = Gold,
            fontSize = 15.sp,
            fontWeight = FontWeight.Bold,
        )
        Spacer(Modifier.height(6.dp))
        Text(
            state.prayers.joinToString("  ") { if (it.done) "✓${it.name}" else it.name },
            color = Dim,
            fontSize = 10.sp,
            textAlign = TextAlign.Center,
            maxLines = 2,
        )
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
    if (arabic) value.toString().map { "٠١٢٣٤٥٦٧٨٩"[it - '0'] }.joinToString("") else value.toString()
