package com.anuragk.quippets

import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import org.json.JSONArray
import org.json.JSONObject

/**
 * Shared storage between the Flutter app and the widget (the "quippets_widget"
 * preferences). See lib/core/widget_bridge.dart for the contract:
 * state, queue.<pet>.<cat>, cfg.<widgetId>, boops.<pet>; the widget also keeps
 * line.<widgetId>, answer.<widgetId> and taps.<widgetId>.
 */
object WidgetStore {
    const val PREFS = "quippets_widget"

    fun prefs(ctx: Context): SharedPreferences = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    data class AppState(
        val adopted: List<String>,
        val nicknames: Map<String, String>,
        val says: Map<String, String>,
        val lastPet: String?,
        /** Settings > Sound & feel, Widgets column. */
        val widgetSound: Boolean,
        val widgetHaptics: Boolean,
    ) {
        fun nameOf(id: String, fallback: String) = nicknames[id] ?: fallback
    }

    fun state(ctx: Context): AppState {
        val raw = prefs(ctx).getString("state", null)
        if (raw == null) return AppState(emptyList(), emptyMap(), emptyMap(), null, true, true)
        return try {
            val j = JSONObject(raw)
            AppState(
                adopted = j.optJSONArray("adopted").strings(),
                nicknames = j.optJSONObject("nicknames").stringMap(),
                says = j.optJSONObject("says").stringMap(),
                lastPet = if (j.isNull("lastPet")) null else j.optString("lastPet", null),
                // Older app versions sent one setting for app and widgets.
                widgetSound = j.optBoolean("widgetSound", j.optBoolean("sound", true)),
                widgetHaptics = j.optBoolean("widgetHaptics", j.optBoolean("haptics", true)),
            )
        } catch (_: Exception) {
            AppState(emptyList(), emptyMap(), emptyMap(), null, true, true)
        }
    }

    /**
     * One widget's settings: only who lives there. What the pet says comes
     * from its page, sound and haptics from Settings; the bubble is always on.
     */
    data class Config(val pet: String?)

    fun config(ctx: Context, id: Int): Config {
        val raw = prefs(ctx).getString("cfg.$id", null) ?: return Config(null)
        return try {
            val j = JSONObject(raw)
            Config(pet = if (j.isNull("pet")) null else j.optString("pet", null))
        } catch (_: Exception) {
            Config(null)
        }
    }

    fun saveConfigPet(ctx: Context, id: Int, pet: String) {
        prefs(ctx).edit().putString("cfg.$id", JSONObject().put("pet", pet).toString()).apply()
    }

    /** The pet a widget shows: its own setting, else the last pet, else the first adopted. */
    fun petFor(ctx: Context, id: Int, st: AppState = state(ctx)): String? {
        val cfg = config(ctx, id)
        if (cfg.pet != null) return cfg.pet
        val p = st.lastPet?.takeIf { st.adopted.contains(it) } ?: st.adopted.firstOrNull()
        if (p != null) saveConfigPet(ctx, id, p)
        return p
    }

    data class Line(val tag: String, val dot: Int, val text: String, val answer: String?) {
        fun toJson(): String = JSONObject().put("tag", tag).put("dot", String.format("#%06X", 0xFFFFFF and dot))
            .put("text", text).apply { if (answer != null) put("answer", answer) }.toString()

        companion object {
            fun from(j: JSONObject) = Line(
                j.optString("tag", ""),
                parseColor(j.optString("dot", "#A79FC4")),
                j.optString("text", ""),
                if (j.has("answer")) j.optString("answer") else null,
            )
        }
    }

    /** Takes the next line from a queue the app filled, or null if it's empty. */
    fun popLine(ctx: Context, pet: String, cat: String): Line? {
        val p = prefs(ctx)
        val key = "queue.$pet.$cat"
        val arr = try { JSONArray(p.getString(key, "[]")) } catch (_: Exception) { JSONArray() }
        if (arr.length() == 0) return null
        val first = arr.optJSONObject(0) ?: return null
        val rest = JSONArray()
        for (i in 1 until arr.length()) rest.put(arr.get(i))
        val e = p.edit().putString(key, rest.toString())
        // Hand the line's fingerprint back to the app: it counts as seen now.
        val id = first.optString("id", "")
        if (id.isNotEmpty()) e.putString("seen", (p.getString("seen", "") ?: "") + id + " ")
        e.apply()
        return Line.from(first)
    }

    fun currentLine(ctx: Context, id: Int): Line? {
        val raw = prefs(ctx).getString("line.$id", null) ?: return null
        return try { Line.from(JSONObject(raw)) } catch (_: Exception) { null }
    }

    fun setLine(ctx: Context, id: Int, line: Line?) {
        val e = prefs(ctx).edit()
        if (line == null) e.remove("line.$id") else e.putString("line.$id", line.toJson())
        e.apply()
    }

    fun addBoop(ctx: Context, pet: String) {
        val p = prefs(ctx)
        p.edit().putInt("boops.$pet", p.getInt("boops.$pet", 0) + 1).apply()
    }

    /** Fingerprints of queued lines shown since the app last asked; clears them. */
    fun takeSeen(ctx: Context): List<String> {
        val p = prefs(ctx)
        val raw = p.getString("seen", "") ?: ""
        p.edit().remove("seen").apply()
        return raw.split(' ').filter { it.isNotEmpty() }
    }

    /** Boops made on widgets since the app last asked; clears them. */
    fun takeBoops(ctx: Context): Map<String, Int> {
        val p = prefs(ctx)
        val out = mutableMapOf<String, Int>()
        val e = p.edit()
        for ((k, v) in p.all) {
            if (k.startsWith("boops.") && v is Int && v > 0) {
                out[k.removePrefix("boops.")] = v
                e.remove(k)
            }
        }
        e.apply()
        return out
    }

    fun forget(ctx: Context, id: Int) {
        prefs(ctx).edit()
            .remove("cfg.$id").remove("line.$id").remove("answer.$id").remove("taps.$id")
            .apply()
    }

    fun parseColor(s: String): Int = try { Color.parseColor(s) } catch (_: Exception) { Color.GRAY }

    private fun JSONArray?.strings(): List<String> {
        if (this == null) return emptyList()
        return (0 until length()).mapNotNull { optString(it, null) }
    }

    private fun JSONObject?.stringMap(): Map<String, String> {
        if (this == null) return emptyMap()
        val out = mutableMapOf<String, String>()
        keys().forEach { k -> optString(k, null)?.let { out[k] = it } }
        return out
    }
}
