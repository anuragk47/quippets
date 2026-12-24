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
    private val cache = mutableMapOf<String, WPet>()

    private fun read(ctx: Context, path: String): String =
        ctx.assets.open("flutter_assets/$path").bufferedReader().use { it.readText() }

    /**
     * One pet. Only its own file is read (it's named after the pet), so a tap
     * that has to start the widget from cold doesn't wait for every pet.
     */
    @Synchronized
    fun byId(ctx: Context, id: String?): WPet? {
        if (id == null) return null
        cache[id]?.let { return it }
        try {
            val cols = JSONObject(read(ctx, "assets/pets/index.json")).getJSONArray("collections")
            for (c in 0 until cols.length()) {
                val files = cols.getJSONObject(c).getJSONArray("pets")
                for (f in 0 until files.length()) {
                    val file = files.getString(f)
                    if (file.substringAfterLast('/') != "$id.json") continue
                    return parse(JSONObject(read(ctx, "assets/pets/$file"))).also { cache[id] = it }
                }
            }
        } catch (_: Exception) {
        }
        return null
    }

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
