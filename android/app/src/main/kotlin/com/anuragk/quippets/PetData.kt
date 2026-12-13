package com.anuragk.quippets

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** A pet as the widget needs it, read from the app's bundled JSON. */
data class WPet(
    val id: String,
    val name: String,
    val habitat: String,
    val particles: String,
    val sound: String,
    val soundLine: String,
    val sounds: List<String>,
    val hello: String,
    val gridW: Int,
    val gridH: Int,
    val cells: List<Cell>,
) {
    data class Cell(val x: Int, val y: Int, val color: Int)
}

/** Loads pets from flutter_assets (the same files the Flutter app uses). */
object PetData {
    private var cache: Map<String, WPet>? = null

    private fun read(ctx: Context, path: String): String =
        ctx.assets.open("flutter_assets/$path").bufferedReader().use { it.readText() }

    @Synchronized
    fun all(ctx: Context): Map<String, WPet> {
        cache?.let { return it }
        val out = mutableMapOf<String, WPet>()
        try {
            val index = JSONObject(read(ctx, "assets/pets/index.json"))
            val cols = index.getJSONArray("collections")
            for (c in 0 until cols.length()) {
                val files = cols.getJSONObject(c).getJSONArray("pets")
                for (f in 0 until files.length()) {
                    try {
                        val p = parse(JSONObject(read(ctx, "assets/pets/" + files.getString(f))))
                        out[p.id] = p
                    } catch (_: Exception) {
                    }
                }
            }
        } catch (_: Exception) {
        }
        cache = out
        return out
    }

    fun byId(ctx: Context, id: String?): WPet? = if (id == null) null else all(ctx)[id]

    private fun parse(j: JSONObject): WPet {
        val pal = j.getJSONObject("palette")
        val colors = mutableMapOf<Char, Int>()
        pal.keys().forEach { k -> colors[k[0]] = WidgetStore.parseColor(pal.getString(k)) }
        val grid = j.getJSONArray("grid")
        val cells = mutableListOf<WPet.Cell>()
        var w = 0
        for (y in 0 until grid.length()) {
            val row = grid.getString(y)
            w = maxOf(w, row.length)
            row.forEachIndexed { x, ch ->
                val col = colors[ch]
                if (ch != '.' && col != null) cells.add(WPet.Cell(x, y, col))
            }
        }
        return WPet(
            id = j.getString("id"),
            name = j.getString("name"),
            habitat = j.optString("habitat", "land"),
            particles = j.optString("particles", "spark"),
            sound = j.optString("sound", "boop"),
            soundLine = j.optString("soundLine", "..."),
            sounds = j.optJSONArray("sounds").strings(),
            hello = j.optString("hello", ""),
            gridW = w,
            gridH = grid.length(),
            cells = cells,
        )
    }

    private fun JSONArray?.strings(): List<String> =
        if (this == null) emptyList() else (0 until length()).mapNotNull { optString(it, null) }
}
