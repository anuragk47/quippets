package com.anuragk.quippets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.widget.RemoteViews
import kotlin.random.Random

/**
 * The Wide (4x2) home-screen widget. Tap the pet to boop it: it squashes,
 * jumps and lands (frames A, B, C) with its particles and sound, and says the
 * next line the app queued. Five fast taps burst it into pixels. The arrow
 * opens the pet's page, still saying the line on show. Picking who lives on
 * the widget is Android's own long-press "Customise" (WidgetConfigureActivity).
 */
class WideWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_BOOP = "com.anuragk.quippets.BOOP"
        const val ACTION_PINNED = "com.anuragk.quippets.PINNED"
        const val EXTRA_PET = "pet"
        private const val BURST_TAPS = 5
        private const val BURST_WINDOW_MS = 1700L

        private val SOUND_DOT = 0xFF7CD4FF.toInt()
        private val SURPRISE_DOT = 0xFFFFCF4A.toInt()

        fun component(ctx: Context) = ComponentName(ctx, WideWidgetProvider::class.java)

        fun ids(ctx: Context): IntArray = AppWidgetManager.getInstance(ctx).getAppWidgetIds(component(ctx))

        /** Redraw every widget (the app calls this after it syncs). */
        fun refreshAll(ctx: Context) {
            val m = AppWidgetManager.getInstance(ctx)
            for (id in ids(ctx)) draw(ctx, m, id, WidgetRenderer.Frame.idle)
        }

        private fun sizeDp(m: AppWidgetManager, id: Int): Pair<Float, Float> {
            val o: Bundle = m.getAppWidgetOptions(id)
            val w = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            val h = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            return Pair(if (w > 0) w.toFloat() else 320f, if (h > 0) h.toFloat() else 150f)
        }

        /** What the widget shows: its pet, the mode and the line in the bubble. */
        private data class View(val pet: WPet?, val mode: WidgetRenderer.Mode, val line: WidgetStore.Line?, val bubble: Boolean, val label: String)

        private fun resolve(ctx: Context, id: Int): View {
            val st = WidgetStore.state(ctx)
            if (st.adopted.isEmpty()) {
                return View(
                    PetData.byId(ctx, "cat"), WidgetRenderer.Mode.EMPTY,
                    WidgetStore.Line("quippets", SURPRISE_DOT, "No pets yet! Tap to adopt some.", null), true,
                    "No pets yet. Tap to open Quippets and adopt some.",
                )
            }
            val petId = WidgetStore.petFor(ctx, id, st)
            val pet = PetData.byId(ctx, petId)
            if (pet == null || !st.adopted.contains(pet.id)) {
                val name = if (pet != null) st.nameOf(pet.id, pet.name) else "Your pet"
                return View(
                    pet, WidgetRenderer.Mode.SWAPPED,
                    WidgetStore.Line("moved out", SOUND_DOT, "$name went back to All pets. Tap to pick who lives here.", null), true,
                    "$name went back to All pets. Tap to pick who lives here.",
                )
            }
            val name = st.nameOf(pet.id, pet.name)
            val line = WidgetStore.currentLine(ctx, id)
                ?: WidgetStore.Line("sound", SOUND_DOT, pet.hello.ifBlank { pet.soundLine }, null)
            return View(pet, WidgetRenderer.Mode.NORMAL, line, true, "$name says: ${line.text}. Tap to boop.")
        }

        fun draw(ctx: Context, m: AppWidgetManager, id: Int, frame: WidgetRenderer.Frame) {
            val v = resolve(ctx, id)
            val (wDp, hDp) = sizeDp(m, id)
            val scale = WidgetRenderer.scaleFor(ctx.resources.displayMetrics.density, wDp, hDp)
            val bmp = WidgetRenderer.render(ctx, wDp, hDp, scale, v.pet, v.line, v.bubble, v.mode, frame, Scene.daylight())

            val rv = RemoteViews(ctx.packageName, R.layout.widget_wide)
            rv.setImageViewBitmap(R.id.canvas, WidgetRenderer.forLauncher(bmp))
            rv.setContentDescription(R.id.canvas, v.label)

            val petId = v.pet?.id ?: ""
            val tap = when (v.mode) {
                WidgetRenderer.Mode.NORMAL -> PendingIntent.getBroadcast(
                    ctx, id,
                    Intent(ctx, WideWidgetProvider::class.java).setAction(ACTION_BOOP).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                WidgetRenderer.Mode.SWAPPED -> link(ctx, "quippets://customise/$id", id * 10 + 3)
                WidgetRenderer.Mode.EMPTY -> link(ctx, "quippets://home", id * 10 + 4)
            }
            rv.setOnClickPendingIntent(R.id.canvas, tap)
            rv.setOnClickPendingIntent(R.id.hit_open, link(ctx, openUri(petId, if (v.mode == WidgetRenderer.Mode.NORMAL) v.line else null), id * 10 + 2))
            m.updateAppWidget(id, rv)
        }

        /** quippets://pet/<id> plus the line on show, so the app keeps saying it. */
        private fun openUri(petId: String, line: WidgetStore.Line?): String {
            if (petId.isEmpty()) return "quippets://home"
            val b = Uri.Builder().scheme("quippets").authority("pet").appendPath(petId)
            if (line != null) {
                b.appendQueryParameter("tag", line.tag)
                b.appendQueryParameter("dot", String.format("#%06X", 0xFFFFFF and line.dot))
                b.appendQueryParameter("text", line.text)
                line.answer?.let { b.appendQueryParameter("answer", it) }
            }
            return b.build().toString()
        }

        private fun link(ctx: Context, uri: String, code: Int): PendingIntent {
            val i = Intent(Intent.ACTION_VIEW, Uri.parse(uri), ctx, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return PendingIntent.getActivity(ctx, code, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        /** Handles one tap; returns the frames to show, in order, with their delays. */
        fun boop(ctx: Context, id: Int): List<Pair<Long, WidgetRenderer.Frame>> {
            val st = WidgetStore.state(ctx)
            val petId = WidgetStore.petFor(ctx, id, st) ?: return emptyList()
            val pet = PetData.byId(ctx, petId) ?: return emptyList()
            val prefs = WidgetStore.prefs(ctx)
            val now = System.currentTimeMillis()

            // Five fast taps = pixel burst.
            val taps = (prefs.getString("taps.$id", "") ?: "").split(',')
                .mapNotNull { it.toLongOrNull() }.filter { now - it < BURST_WINDOW_MS } + now
            val burst = taps.size >= BURST_TAPS
            prefs.edit().putString("taps.$id", if (burst) "" else taps.joinToString(",")).apply()

            WidgetStore.addBoop(ctx, pet.id)
            // Settings > Sound & feel, Widgets column. WidgetSound also keeps
            // quiet when the phone is on silent, vibrate or Do Not Disturb.
            if (st.widgetHaptics) WidgetSound.tick(ctx, strong = burst)
            if (st.widgetSound) WidgetSound.play(ctx, if (burst) "boom" else pet.sound, if (burst) .6f else .8f)

            val seed = Random.nextInt()
            if (burst) {
                WidgetStore.setLine(ctx, id, WidgetStore.Line("surprise", SURPRISE_DOT, "ta-da!", null))
                return listOf(
                    0L to WidgetRenderer.Frame(scatter = .35f, seed = seed, particles = 0f),
                    130L to WidgetRenderer.Frame(scatter = .75f, seed = seed, particles = .3f),
                    280L to WidgetRenderer.Frame(scatter = 1f, seed = seed, particles = .6f),
                    520L to WidgetRenderer.Frame(scatter = .45f, seed = seed, particles = .9f),
                    700L to WidgetRenderer.Frame(scatter = .12f, seed = seed),
                    860L to WidgetRenderer.Frame.idle,
                )
            }

            // Next line: a riddle's answer, else the app's queue, else a pet sound.
            val pendingAnswer = prefs.getString("answer.$id", null)
            val line: WidgetStore.Line
            if (pendingAnswer != null) {
                val prev = WidgetStore.currentLine(ctx, id)
                line = WidgetStore.Line("answer", prev?.dot ?: SOUND_DOT, pendingAnswer, null)
                prefs.edit().remove("answer.$id").apply()
            } else {
                // Same "they say" setting as the app's pet page.
                val cat = st.says[pet.id] ?: "random"
                val queued = WidgetStore.popLine(ctx, pet.id, cat)
                line = if (queued != null) {
                    if (queued.answer != null) {
                        prefs.edit().putString("answer.$id", queued.answer).apply()
                        queued.copy(tag = "${queued.tag} · tap to answer")
                    } else queued
                } else {
                    val s = (pet.sounds + pet.soundLine).filter { it.isNotBlank() }
                    WidgetStore.Line("sound", SOUND_DOT, if (s.isEmpty()) "..." else s.random(), null)
                }
            }
            WidgetStore.setLine(ctx, id, line)
            return listOf(
                0L to WidgetRenderer.Frame(sx = 1.14f, sy = .84f, particles = 0f, seed = seed), // A: squash
                110L to WidgetRenderer.Frame(sx = .92f, sy = 1.1f, lift = 16f, particles = .35f, seed = seed), // B: jump
                250L to WidgetRenderer.Frame(sx = 1f, sy = 1f, lift = 6f, particles = .7f, seed = seed),
                360L to WidgetRenderer.Frame(sx = 1.08f, sy = .93f, particles = .95f, seed = seed), // C: land
                480L to WidgetRenderer.Frame.idle,
            )
        }
    }

    override fun onUpdate(ctx: Context, m: AppWidgetManager, ids: IntArray) {
        for (id in ids) draw(ctx, m, id, WidgetRenderer.Frame.idle)
    }

    override fun onAppWidgetOptionsChanged(ctx: Context, m: AppWidgetManager, id: Int, newOptions: Bundle) {
        draw(ctx, m, id, WidgetRenderer.Frame.idle)
    }

    override fun onDeleted(ctx: Context, ids: IntArray) {
        for (id in ids) WidgetStore.forget(ctx, id)
    }

    override fun onReceive(ctx: Context, intent: Intent) {
        when (intent.action) {
            ACTION_BOOP -> {
                val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
                if (id == AppWidgetManager.INVALID_APPWIDGET_ID) return
                val m = AppWidgetManager.getInstance(ctx)
                val frames = boop(ctx, id)
                if (frames.isEmpty()) {
                    draw(ctx, m, id, WidgetRenderer.Frame.idle)
                    return
                }
                // Keep the receiver alive while the frames play (well under 10s).
                val pending = goAsync()
                val h = Handler(Looper.getMainLooper())
                frames.forEachIndexed { i, (delay, frame) ->
                    h.postDelayed({
                        try {
                            draw(ctx, m, id, frame)
                        } finally {
                            if (i == frames.lastIndex) pending.finish()
                        }
                    }, delay)
                }
            }
            ACTION_PINNED -> {
                val id = intent.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, AppWidgetManager.INVALID_APPWIDGET_ID)
                val pet = intent.getStringExtra(EXTRA_PET)
                if (id != AppWidgetManager.INVALID_APPWIDGET_ID && pet != null) {
                    WidgetStore.saveConfigPet(ctx, id, pet)
                    draw(ctx, AppWidgetManager.getInstance(ctx), id, WidgetRenderer.Frame.idle)
                }
            }
            else -> super.onReceive(ctx, intent)
        }
    }
}
