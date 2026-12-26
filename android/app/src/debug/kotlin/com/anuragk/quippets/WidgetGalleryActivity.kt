package com.anuragk.quippets

import android.app.Activity
import android.appwidget.AppWidgetHost
import android.appwidget.AppWidgetManager
import android.graphics.Color
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.util.TypedValue
import android.view.ViewGroup
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/**
 * Debug-only screen for CI. Modes (extra "mode"):
 * - "day" / "night": the widget drawn for five habitats.
 * - "states": empty, swapped-out, riddle and long-text states.
 * - "host": a real widget hosted here (needs `appwidget grantbind`), tapped
 *   "taps" times, "gap" ms apart, so the full provider path runs.
 */
class WidgetGalleryActivity : Activity() {
    private val tag = "QuippetsGallery"

    private fun dp(v: Float) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v, resources.displayMetrics)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val mode = intent.getStringExtra("mode") ?: "day"
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#15112A"))
            setPadding(dp(12f).toInt(), dp(28f).toInt(), dp(12f).toInt(), dp(12f).toInt())
        }
        setContentView(root)
        seed()
        when (mode) {
            "host" -> host(root, intent.getIntExtra("taps", 1), intent.getIntExtra("gap", 1200))
            "states" -> states(root)
            else -> habitats(root, if (mode == "night") 0f else 1f)
        }
    }

    /** Fake app data so the widget has pets and queued lines. */
    private fun seed() {
        val p = WidgetStore.prefs(this)
        if (p.getString("state", null) != null && intent.getBooleanExtra("keep", false)) return
        val state = JSONObject()
            .put("adopted", JSONArray(listOf("cat", "fish", "alien")))
            .put("nicknames", JSONObject().put("cat", "Mochi"))
            .put("says", JSONObject().put("fish", "riddle"))
            .put("lastPet", "cat").put("sound", true).put("haptics", true)
        val lines = JSONArray()
            .put(JSONObject().put("tag", "pun").put("dot", "#FFCF4A").put("text", "I'm feline fine, thanks for asking."))
            .put(JSONObject().put("tag", "fortune cookie").put("dot", "#FF6B6B").put("text", "A small kindness will come back to you this week."))
            .put(JSONObject().put("tag", "fun fact").put("dot", "#7CD4FF").put("text", "Cats spend about 70 percent of their lives asleep."))
        val riddles = JSONArray()
            .put(JSONObject().put("tag", "riddle").put("dot", "#C9A9FF").put("text", "What has keys but can't open locks?").put("answer", "A piano."))
        p.edit().clear()
            .putString("state", state.toString())
            .putString("queue.cat.random", lines.toString())
            .putString("queue.fish.riddle", riddles.toString())
            .apply()
    }

    private fun label(root: LinearLayout, text: String) {
        root.addView(TextView(this).apply {
            this.text = text
            setTextColor(Color.parseColor("#A79FC4"))
            textSize = 12f
            setPadding(0, dp(6f).toInt(), 0, dp(4f).toInt())
        })
    }

    private fun image(root: LinearLayout, pet: WPet?, line: WidgetStore.Line?, mode: WidgetRenderer.Mode, d: Float, frame: WidgetRenderer.Frame = WidgetRenderer.Frame.idle) {
        val wDp = 320f
        val hDp = 150f
        val scale = WidgetRenderer.scaleFor(resources.displayMetrics.density, wDp, hDp)
        val bmp = WidgetRenderer.render(this, wDp, hDp, scale, pet, line, true, mode, frame, d, boops = 1234)
        root.addView(ImageView(this).apply {
            setImageBitmap(bmp)
            scaleType = ImageView.ScaleType.FIT_XY
            layoutParams = LinearLayout.LayoutParams(dp(wDp).toInt(), dp(hDp).toInt()).apply { bottomMargin = dp(6f).toInt() }
        })
    }

    private fun habitats(root: LinearLayout, d: Float) {
        val picks = listOf("cat" to "land", "fish" to "sea", "bird" to "sky", "alien" to "space", "penguin" to "snow")
        for ((id, hab) in picks) {
            val pet = PetData.byId(this, id)
            label(root, "$hab · ${if (d > .5f) "day" else "night"} · ${pet?.name ?: "missing $id"}")
            image(root, pet, WidgetStore.Line("pun", 0xFFFFCF4A.toInt(), "I'm feline fine, thanks for asking.", null), WidgetRenderer.Mode.NORMAL, d)
        }
    }

    private fun states(root: LinearLayout) {
        val cat = PetData.byId(this, "cat")
        label(root, "boop frame B (jump + particles)")
        image(root, cat, WidgetStore.Line("sound", 0xFF7CD4FF.toInt(), "meeeow", null), WidgetRenderer.Mode.NORMAL, 1f,
            WidgetRenderer.Frame(sx = .92f, sy = 1.1f, lift = 16f, particles = .35f, seed = 3))
        label(root, "five-tap burst")
        image(root, cat, WidgetStore.Line("surprise", 0xFFFFCF4A.toInt(), "ta-da!", null), WidgetRenderer.Mode.NORMAL, 1f,
            WidgetRenderer.Frame(scatter = .8f, seed = 5, particles = .4f))
        label(root, "long line, beside the icon")
        image(root, cat, WidgetStore.Line("this week in history", 0xFF9BE7FF.toInt(),
            "On 14 December 1911, Roald Amundsen's team became the first people to reach the South Pole, beating Scott by five weeks.", null), WidgetRenderer.Mode.NORMAL, 1f)
        label(root, "quiz, all choices showing")
        image(root, cat, WidgetStore.Line("quiz · tap to answer", 0xFF4FD1C5.toInt(),
            "Which planet in our solar system has the shortest day?\nA) Jupiter · B) Mercury · C) Mars", null), WidgetRenderer.Mode.NORMAL, 1f)
        label(root, "swapped out")
        image(root, cat, WidgetStore.Line("moved out", 0xFF7CD4FF.toInt(), "Mochi went back to All pets. Tap to pick who lives here.", null), WidgetRenderer.Mode.SWAPPED, 1f)
        label(root, "empty")
        image(root, cat, WidgetStore.Line("quippets", 0xFFFFCF4A.toInt(), "No pets yet! Tap to adopt some.", null), WidgetRenderer.Mode.EMPTY, 0f)
    }

    /** A real widget, bound and drawn by the provider, then tapped. */
    private fun host(root: LinearLayout, taps: Int, gap: Int) {
        val host = AppWidgetHost(this, 4242)
        host.startListening()
        val m = AppWidgetManager.getInstance(this)
        val id = host.allocateAppWidgetId()
        val ok = m.bindAppWidgetIdIfAllowed(id, WideWidgetProvider.component(this))
        Log.i(tag, "bound=$ok id=$id")
        label(root, "real widget (bound=$ok)")
        if (!ok) return
        val info = m.getAppWidgetInfo(id)
        val view = host.createView(this, id, info)
        val opts = Bundle().apply {
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 320); putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 320)
            putInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 150); putInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 150)
        }
        m.updateAppWidgetOptions(id, opts)
        root.addView(view, LinearLayout.LayoutParams(dp(320f).toInt(), dp(150f).toInt()))
        WideWidgetProvider.refreshAll(this)
        val h = Handler(Looper.getMainLooper())
        for (i in 0 until taps) {
            h.postDelayed({
                val canvas = view.findViewById<ImageView>(R.id.canvas)
                val clicked = canvas?.performClick()
                Log.i(tag, "tap ${i + 1} clicked=$clicked")
            }, 2500L + i * gap.toLong())
        }
        (view.layoutParams as? ViewGroup.MarginLayoutParams)?.bottomMargin = dp(8f).toInt()
    }
}
