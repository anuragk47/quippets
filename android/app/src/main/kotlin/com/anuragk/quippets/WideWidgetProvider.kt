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
import android.os.SystemClock
import android.util.Log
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

        private val main = Handler(Looper.getMainLooper())
        private val playing = mutableMapOf<Int, Any>() // widget id -> its frames still to show

        private val SOUND_DOT = 0xFF7CD4FF.toInt()
        private val SURPRISE_DOT = 0xFFFFCF4A.toInt()

        private const val TAG = "QuippetsWidget"

        /** Timings for tools/android_ci.sh; off unless `setprop log.tag.QuippetsWidget DEBUG`. */
        private fun trace(what: String) {
            if (Log.isLoggable(TAG, Log.DEBUG)) Log.d(TAG, what)
        }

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

        /** What the widget shows: its pet, the mode, the line in the bubble,
         *  the pet's face and accessory, and its boops so far. */
        private data class View(
            val pet: WPet?,
            val mode: WidgetRenderer.Mode,
            val line: WidgetStore.Line?,
            val bubble: Boolean,
            val label: String,
            val face: String = "neutral",
            val wear: String? = null,
            val boops: Int? = null,
        )

        private const val HOUR = 3_600_000L
        private const val REACT_MS = 2600L
        private val happyFaces = listOf("happy", "joy", "love", "excited", "laugh")

        /**
         * The face the pet has when nobody's booping: a reaction while it
         * lasts, else bored after 3 hours alone and asleep after 8 (or at
         * night after half an hour), in a nightcap.
         */
        fun pose(ctx: Context, id: Int, petId: String): Pair<String, String?> {
            val now = System.currentTimeMillis()
            WidgetStore.reaction(ctx, id)?.let { if (it.until > now) return it.face to it.wear }
            val last = WidgetStore.lastActive(ctx, petId)
            if (last <= 0L) return "neutral" to null
            val idle = now - last
            val night = Scene.daylight() < .25f
            if (idle > 8 * HOUR || (night && idle > HOUR / 2)) return "asleep" to "nightcap"
            if (idle > 3 * HOUR) return "bored" to null
            return "neutral" to null
        }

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
            val (face, wear) = pose(ctx, id, pet.id)
            val asleep = if (face == "asleep") " $name is asleep." else ""
            return View(
                pet, WidgetRenderer.Mode.NORMAL, line, true, "$name says: ${line.text}.$asleep Tap to boop.",
                face, wear, WidgetStore.boopTotal(ctx, pet.id),
            )
        }

        /**
         * Draws one widget. [partial]: only swap the picture (animation frames),
         * so the launcher keeps the views and their tap targets as they are; a
         * full update rebuilds them, and some launchers (OnePlus) open the app
         * for a tap that lands while that happens.
         */
        fun draw(ctx: Context, m: AppWidgetManager, id: Int, frame: WidgetRenderer.Frame, partial: Boolean = false) {
            show(m, id, prepare(ctx, m, id, frame, partial), partial)
        }

        private fun show(m: AppWidgetManager, id: Int, rv: RemoteViews, partial: Boolean) {
            if (partial) m.partiallyUpdateAppWidget(id, rv) else m.updateAppWidget(id, rv)
        }

        /** The slow part of [draw]: everything but handing it to the launcher. */
        private fun prepare(ctx: Context, m: AppWidgetManager, id: Int, frame: WidgetRenderer.Frame, partial: Boolean): RemoteViews {
            val v = resolve(ctx, id)
            val (wDp, hDp) = sizeDp(m, id)
            val scale = WidgetRenderer.scaleFor(ctx.resources.displayMetrics.density, wDp, hDp)
            val art = v.pet?.let { p -> WidgetStore.artFile(ctx, p.id, v.face, v.wear)?.let { WidgetRenderer.loadArt(it) } }
            val bmp = WidgetRenderer.render(ctx, wDp, hDp, scale, v.pet, v.line, v.bubble, v.mode, frame, Scene.daylight(), art, v.boops)

            val rv = RemoteViews(ctx.packageName, R.layout.widget_wide)
            rv.setImageViewBitmap(R.id.canvas, WidgetRenderer.forLauncher(bmp))
            rv.setContentDescription(R.id.canvas, v.label)
            if (partial) return rv

            val petId = v.pet?.id ?: ""
            val tap = when (v.mode) {
                // Foreground: Android runs it at full speed, ahead of background
                // work. (A flag only sticks to a new PendingIntent, so it has its
                // own request code; older versions used the plain widget id.)
                WidgetRenderer.Mode.NORMAL -> PendingIntent.getBroadcast(
                    ctx, id * 10 + 5,
                    Intent(ctx, WideWidgetProvider::class.java).setAction(ACTION_BOOP).putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)
                        .addFlags(Intent.FLAG_RECEIVER_FOREGROUND),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                WidgetRenderer.Mode.SWAPPED -> link(ctx, "quippets://customise/$id", id * 10 + 3)
                WidgetRenderer.Mode.EMPTY -> link(ctx, "quippets://home", id * 10 + 4)
            }
            // The whole widget boops (root too, so no spot is left without a
            // tap target: launchers may open the app for those).
            rv.setOnClickPendingIntent(R.id.root, tap)
            rv.setOnClickPendingIntent(R.id.canvas, tap)
            rv.setOnClickPendingIntent(R.id.hit_open, link(ctx, openUri(petId, if (v.mode == WidgetRenderer.Mode.NORMAL) v.line else null), id * 10 + 2))
            return rv
        }

        /** How a new widget for [petId] will look, for the launcher's "Add widget?" box. */
        fun preview(ctx: Context, petId: String): RemoteViews? {
            val pet = PetData.byId(ctx, petId) ?: return null
            val line = WidgetStore.Line("sound", SOUND_DOT, pet.hello.ifBlank { pet.soundLine }, null)
            val art = WidgetStore.artFile(ctx, pet.id, "neutral", null)?.let { WidgetRenderer.loadArt(it) }
            val bmp = WidgetRenderer.render(
                ctx, 320f, 150f, 2f, pet, line, true, WidgetRenderer.Mode.NORMAL,
                WidgetRenderer.Frame.idle, Scene.daylight(), art, WidgetStore.boopTotal(ctx, pet.id),
            )
            return RemoteViews(ctx.packageName, R.layout.widget_wide).apply { setImageViewBitmap(R.id.canvas, WidgetRenderer.forLauncher(bmp)) }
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

        /** What one tap does: frames to show, in order, with their delays, and a sound. */
        private class Boop(val sound: String?, val volume: Float, val frames: List<Pair<Long, WidgetRenderer.Frame>>)

        /** Handles one tap: buzzes, counts it and picks the next line. */
        private fun boop(ctx: Context, id: Int): Boop? {
            val st = WidgetStore.state(ctx)
            val petId = WidgetStore.petFor(ctx, id, st) ?: return null
            val pet = PetData.byId(ctx, petId) ?: return null
            val prefs = WidgetStore.prefs(ctx)
            val now = System.currentTimeMillis()
            val wasAsleep = pose(ctx, id, pet.id).first == "asleep"

            // Five fast taps = pixel burst.
            val taps = (prefs.getString("taps.$id", "") ?: "").split(',')
                .mapNotNull { it.toLongOrNull() }.filter { now - it < BURST_WINDOW_MS } + now
            val burst = taps.size >= BURST_TAPS
            prefs.edit().putString("taps.$id", if (burst) "" else taps.joinToString(",")).apply()

            WidgetStore.addBoop(ctx, pet.id)
            // Settings > Sound & feel, Widgets column. WidgetSound also keeps
            // quiet when the phone is on silent, vibrate or Do Not Disturb.
            if (st.widgetHaptics) WidgetSound.tick(ctx, strong = burst)
            val sound = if (!st.widgetSound) null else if (burst) "boom" else pet.sound
            val volume = if (burst) .6f else .8f

            val seed = Random.nextInt()
            if (burst) {
                // "ta-da!" takes a riddle's place, so its answer goes too.
                prefs.edit().remove("answer.$id").apply()
                WidgetStore.setLine(ctx, id, WidgetStore.Line("surprise", SURPRISE_DOT, "ta-da!", null))
                WidgetStore.setReaction(ctx, id, WidgetStore.Reaction("dizzy", null, now + 2000))
                return Boop(sound, volume, listOf(
                    0L to WidgetRenderer.Frame(scatter = .35f, seed = seed, particles = 0f),
                    130L to WidgetRenderer.Frame(scatter = .75f, seed = seed, particles = .3f),
                    280L to WidgetRenderer.Frame(scatter = 1f, seed = seed, particles = .6f),
                    520L to WidgetRenderer.Frame(scatter = .45f, seed = seed, particles = .9f),
                    700L to WidgetRenderer.Frame(scatter = .12f, seed = seed),
                    860L to WidgetRenderer.Frame.idle,
                    2060L to WidgetRenderer.Frame.idle, // dizzy wears off
                ))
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
            // React with the line's face and accessory (picked by the app with
            // the line); a pet that was asleep wakes up first, nightcap on.
            WidgetStore.setReaction(
                ctx, id,
                if (wasAsleep) WidgetStore.Reaction("sleepy", "nightcap", now + REACT_MS)
                else WidgetStore.Reaction(line.face ?: happyFaces.random(), line.wear, now + REACT_MS),
            )
            return Boop(sound, volume, listOf(
                0L to WidgetRenderer.Frame(sx = 1.14f, sy = .84f, particles = 0f, seed = seed), // A: squash
                110L to WidgetRenderer.Frame(sx = .92f, sy = 1.1f, lift = 16f, particles = .35f, seed = seed), // B: jump
                250L to WidgetRenderer.Frame(sx = 1f, sy = 1f, lift = 6f, particles = .7f, seed = seed),
                360L to WidgetRenderer.Frame(sx = 1.08f, sy = .93f, particles = .95f, seed = seed), // C: land
                480L to WidgetRenderer.Frame.idle,
                REACT_MS + 60L to WidgetRenderer.Frame.idle, // back to its resting face
            ))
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
                trace("boop received")
                // A new tap cuts the last one's frames short, so two never mix.
                synchronized(playing) { playing.remove(id)?.let { main.removeCallbacksAndMessages(it) } }
                val tap = boop(ctx, id)
                if (tap == null) {
                    draw(ctx, m, id, WidgetRenderer.Frame.idle)
                    return
                }
                // Android holds the next tap back until this one has returned, so
                // never wait here for the animation (goAsync did, for as long as
                // the pet's reaction: taps piled up). Show the first frame, draw
                // the rest while we have full speed, and return; the main thread
                // then only hands over pictures that are ready.
                val frames = tap.frames
                val start = SystemClock.uptimeMillis()
                draw(ctx, m, id, frames.first().second)
                trace("frame 0 shown")
                tap.sound?.let { WidgetSound.play(ctx, it, tap.volume) }
                val token = Any()
                synchronized(playing) { playing[id] = token }
                for (i in 1..frames.lastIndex) {
                    val (delay, frame) = frames[i]
                    val last = i == frames.lastIndex
                    // The resting face depends on when it's shown, so it waits.
                    val ready = if (last) null else prepare(ctx, m, id, frame, partial = true)
                    main.postAtTime({
                        if (ready != null) show(m, id, ready, partial = true) else draw(ctx, m, id, frame, partial = true)
                        trace("frame $i shown")
                        if (last) synchronized(playing) { if (playing[id] === token) playing.remove(id) }
                    }, token, start + delay)
                }
                trace("boop done")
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
