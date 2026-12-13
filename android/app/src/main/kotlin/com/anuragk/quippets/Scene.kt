package com.anuragk.quippets

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import java.util.Calendar
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.random.Random

/**
 * Habitat backdrops, a still port of lib/stage/scene.dart: pixel sky bands,
 * sun or moon, stars, and each habitat's scenery, in muted colours so the pet
 * stays the brightest thing. Follows the local clock like the app.
 */
object Scene {
    /** 0 = night, 1 = day; dawn 5-7h, dusk 17:30-19:30. */
    fun daylight(cal: Calendar = Calendar.getInstance()): Float {
        val h = cal.get(Calendar.HOUR_OF_DAY) + cal.get(Calendar.MINUTE) / 60f
        fun ss(a: Float, b: Float, x: Float): Float {
            val v = ((x - a) / (b - a)).coerceIn(0f, 1f)
            return v * v * (3 - 2 * v)
        }
        return ss(5f, 7f, h) * (1 - ss(17.5f, 19.5f, h))
    }

    private class Pal(val top: Int, val bottom: Int, val floor: Int, val edge: Int, val far: Int) {
        fun lerp(b: Pal, t: Float) = Pal(mix(top, b.top, t), mix(bottom, b.bottom, t), mix(floor, b.floor, t), mix(edge, b.edge, t), mix(far, b.far, t))
    }

    private fun c(hex: Long) = hex.toInt()

    private val night = mapOf(
        "land" to Pal(c(0xFF141130), c(0xFF262552), c(0xFF1D3A29), c(0xFF2A5236), c(0xFF1A2A2C)),
        "sea" to Pal(c(0xFF14305A), c(0xFF0C1C3A), c(0xFF34312A), c(0xFF4A4535), c(0xFF163C48)),
        "sky" to Pal(c(0xFF16143A), c(0xFF2E2A62), c(0xFF4E4A80), c(0xFF6A6698), c(0xFF3A3870)),
        "space" to Pal(c(0xFF0B0819), c(0xFF1C1235), c(0xFF3A3456), c(0xFF4F4870), c(0xFF2A2442)),
        "snow" to Pal(c(0xFF121734), c(0xFF252D58), c(0xFF5C6890), c(0xFF7884AC), c(0xFF18283A)),
    )
    private val day = mapOf(
        "land" to Pal(c(0xFF3A4A8C), c(0xFF6378B0), c(0xFF2F5B3D), c(0xFF467F50), c(0xFF35574F)),
        "sea" to Pal(c(0xFF2F6CA0), c(0xFF1C4677), c(0xFF6B6248), c(0xFF8A7E5A), c(0xFF245E6E)),
        "sky" to Pal(c(0xFF3E58A8), c(0xFF7F86CC), c(0xFFA9A6D8), c(0xFFC4C1EA), c(0xFF9EA4DA)),
        "space" to Pal(c(0xFF150F2C), c(0xFF2A1A4A), c(0xFF4F4870), c(0xFF6A6290), c(0xFF3A3358)),
        "snow" to Pal(c(0xFF41538E), c(0xFF7183B8), c(0xFFA8B6D6), c(0xFFC8D4EC), c(0xFF2E4A5E)),
    )
    private val dusk = c(0xFFE08A6A)

    fun mix(a: Int, b: Int, t: Float): Int {
        val u = t.coerceIn(0f, 1f)
        fun ch(s: Int) = (((a shr s) and 0xFF) + (((b shr s) and 0xFF) - ((a shr s) and 0xFF)) * u).roundToInt()
        return (ch(24) shl 24) or (ch(16) shl 16) or (ch(8) shl 8) or ch(0)
    }

    fun alpha(col: Int, a: Float): Int = (((a.coerceIn(0f, 1f) * 255).roundToInt()) shl 24) or (col and 0xFFFFFF)

    private class Layout(hab: String) {
        val r = Random(hab.hashCode() xor 0x5ca1e)
        fun rr(a: Float, b: Float) = a + r.nextFloat() * (b - a)
        val seedA = Random(hab.hashCode()).nextFloat() * 6
        val seedB = Random(hab.hashCode() + 7).nextFloat() * 6
        val stars = List(46) { floatArrayOf(r.nextFloat(), rr(.03f, .62f), r.nextFloat(), if (r.nextFloat() < .15f) 1f else 0f) }
        val tufts = List(9) { i -> floatArrayOf((i + rr(.1f, .9f)) / 9, rr(2f, 4f).roundToInt().toFloat(), rr(2f, 4f).roundToInt().toFloat()) }
        val flowers = List(4) { i -> floatArrayOf(rr(.05f, .95f), rr(3f, 5f).roundToInt().toFloat(), (i % 3).toFloat()) }
        val weeds = listOf(.09f, .23f, .78f, .92f).map { floatArrayOf(it + rr(-.03f, .03f), rr(9f, 16f).roundToInt().toFloat(), r.nextFloat() * 6) }
        val specks = List(26) { floatArrayOf(r.nextFloat(), rr(.15f, .95f), r.nextFloat()) }
        val trees = listOf(
            floatArrayOf(rr(.06f, .12f), rr(15f, 19f).roundToInt().toFloat()),
            floatArrayOf(rr(.2f, .26f), rr(10f, 13f).roundToInt().toFloat()),
            floatArrayOf(rr(.84f, .92f), rr(16f, 21f).roundToInt().toFloat()),
        )
        val craters = List(5) { i -> floatArrayOf((i + rr(.15f, .85f)) / 5, rr(.25f, .8f), rr(4f, 8f).roundToInt().toFloat()) }
        val bumps = mutableListOf<FloatArray>().apply {
            var x = -.02f
            while (x < 1.05f) {
                add(floatArrayOf(x, rr(3f, 6f).roundToInt().toFloat()))
                x += rr(.07f, .12f)
            }
        }
        val clouds = List(4) { i -> floatArrayOf(rr(.08f, .45f), rr(.004f, .012f), r.nextFloat(), (i % 2).toFloat(), if (i < 2) 0f else 1f) }
    }

    private val layouts = mutableMapOf<String, Layout>()

    private val shapes = mapOf(
        "spark" to listOf(".X.", "XXX", ".X."),
        "bubble" to listOf(".XX.", "X..X", "X..X", ".XX."),
    )

    /**
     * Paints the scene into [w] x [h] pixels. [u] is the pixel-art unit in
     * pixels, [floorTop] the floor line.
     */
    fun paint(cv: Canvas, w: Float, h: Float, u: Float, floorTop: Float, hab0: String, d0: Float) {
        val hab = if (night.containsKey(hab0)) hab0 else "land"
        val lay = layouts.getOrPut(hab) { Layout(hab) }
        val d = d0.coerceIn(0f, 1f)
        val pal = night[hab]!!.lerp(day[hab]!!, d)
        val glow = if (hab == "space" || hab == "sea") 0f else 4 * d * (1 - d)
        val p = Paint().apply { isAntiAlias = false }

        fun snap(v: Float) = (v / u).roundToInt() * u
        fun px(x: Float, y: Float, pw: Float, ph: Float, col: Int) {
            p.color = col
            val sx = snap(x); val sy = snap(y)
            cv.drawRect(sx, sy, sx + pw, sy + ph, p)
        }
        fun disk(cx: Float, cy: Float, r: Int, col: Int) {
            p.color = col
            val x0 = snap(cx); val y0 = snap(cy)
            for (dy in -r..r) {
                val hw = floor(sqrt((r * r - dy * dy).toFloat())).toInt()
                cv.drawRect(x0 - hw * u, y0 + dy * u, x0 + (hw + 1) * u, y0 + (dy + 1) * u, p)
            }
        }
        fun mask(rows: List<String>, x: Float, y: Float, col: Int, s: Float = 1f) {
            p.color = col
            val cs = u * s
            val x0 = snap(x); val y0 = snap(y)
            rows.forEachIndexed { ry, row ->
                var run = -1
                for (rx in 0..row.length) {
                    val on = rx < row.length && row[rx] == 'X'
                    if (on && run < 0) run = rx
                    if (!on && run >= 0) {
                        cv.drawRect(x0 + run * cs, y0 + ry * cs, x0 + rx * cs, y0 + (ry + 1) * cs, p)
                        run = -1
                    }
                }
            }
        }

        // Sky in pixel bands.
        val bands = 12
        val bh = Math.ceil((floorTop / bands / u).toDouble()).toFloat() * u
        for (i in 0 until bands) {
            val f = i / (bands - 1f)
            var col = mix(pal.top, pal.bottom, f)
            if (glow > 0) col = mix(col, dusk, glow * .35f * f)
            p.color = col
            cv.drawRect(0f, i * bh, w, (i + 1) * bh + 1, p)
        }
        fun skyAt(y: Float): Int {
            val f = (y / floorTop).coerceIn(0f, 1f)
            var col = mix(pal.top, pal.bottom, floor(f * (bands - 1)) / (bands - 1))
            if (glow > 0) col = mix(col, dusk, glow * .35f * f)
            return col
        }

        // Stars.
        val starA = when (hab) { "space" -> 1 - .25f * d; "sea" -> 0f; else -> 1 - d }
        if (starA > .02f) {
            for (s in lay.stars) {
                val sy = s[1] * floorTop
                if (sy > floorTop - 4 * u) continue
                val tw = .5f + .5f * sin(s[2] * 10)
                val col = alpha(c(0xFFFFF6D8), starA * (.3f + .6f * tw) * .8f)
                if (s[3] > 0) mask(shapes["spark"]!!, s[0] * w - u, sy - u, col) else px(s[0] * w, sy, u, u, col)
            }
        }

        // Nebula.
        if (hab == "space") {
            val neb = mix(c(0xFF5A6CFF), c(0xFFFF6FA8), d)
            disk(w * .72f, floorTop * .32f, (floorTop * .22f / u).roundToInt(), alpha(neb, 16 / 255f))
            disk(w * .82f, floorTop * .22f, (floorTop * .14f / u).roundToInt(), alpha(neb, 14 / 255f))
            disk(w * .3f, floorTop * .55f, (floorTop * .16f / u).roundToInt(), alpha(c(0xFF8A5CFF), 12 / 255f))
        }

        // Aurora (snow at night).
        if (hab == "snow") {
            val a = (1 - d) * .55f
            if (a > .03f) {
                var x = 0f
                while (x < w) {
                    val y = floorTop * .2f + sin(x / w * 2 * Math.PI.toFloat() * 1.4f) * floorTop * .06f + sin(x * .02f) * u * 2
                    val hgt = (4 + 3 * sin(x / w * 9)).roundToInt() * u
                    px(x, y, u, hgt, alpha(c(0xFF5BFFB0), a * 50 / 255f))
                    px(x, y + hgt, u, u * 2, alpha(c(0xFF8F7BFF), a * 36 / 255f))
                    x += u
                }
            }
        }

        // Sun or moon.
        if (hab != "sea" && hab != "space") {
            val cx = w * .82f
            val cy = floorTop * .24f
            val r = max(4, (floorTop * .07f / u).roundToInt())
            if (d > .02f) {
                val sy = cy + (1 - d) * floorTop * .35f
                disk(cx, sy, r + 2, alpha(c(0xFFFFD978), d * 26 / 255f))
                disk(cx, sy, r, alpha(c(0xFFFFD978), d * 150 / 255f))
            }
            if (d < .98f) {
                val my = cy + d * floorTop * .35f
                disk(cx, my, r, alpha(c(0xFFE6E1C8), (1 - d) * 170 / 255f))
                disk(cx + u * 2, my - u, r - 1, alpha(skyAt(my), 1 - d))
            }
        }

        // Light rays (sea).
        if (hab == "sea") {
            p.color = alpha(c(0xFFBFE8FF), (14 + 26 * d) / 255f)
            for (i in 0 until 3) {
                val x0 = w * (.18f + i * .3f) + sin(i.toFloat()) * w * .03f
                val path = Path().apply {
                    moveTo(x0, 0f); lineTo(x0 + w * .07f, 0f); lineTo(x0 + w * .16f, floorTop); lineTo(x0 + w * .05f, floorTop); close()
                }
                cv.drawPath(path, p)
            }
        }

        // Planet (space).
        if (hab == "space") {
            val cx = w * .2f
            val cy = floorTop * .26f
            val r = max(5, (floorTop * .09f / u).roundToInt())
            fun ring(front: Boolean) {
                val rx = r * 1.9f
                val ry = r * .45f
                var a = 0.0
                while (a < 2 * Math.PI) {
                    if ((sin(a) > 0) == front) px(cx + cos(a).toFloat() * rx * u, cy + sin(a).toFloat() * ry * u, u, u, alpha(c(0xFFB89A5E), 150 / 255f))
                    a += .06
                }
            }
            ring(false)
            disk(cx, cy, r, c(0xFF6E5A96))
            disk(cx + u * (r * .35f), cy + u * (r * .2f), (r * .7f).roundToInt(), c(0xFF5E4C84))
            ring(true)
        }

        // Clouds (land, sky).
        if (hab == "land" || hab == "sky") {
            val c1 = listOf("...XXX......", "..XXXXX.XX..", ".XXXXXXXXXX.", "XXXXXXXXXXXX")
            val c2 = listOf("....XX....", "..XXXXXX..", "XXXXXXXXXX")
            val base = if (hab == "sky") mix(c(0xFF5C5A94), c(0xFFE3E1FA), d) else mix(c(0xFF3A3866), c(0xFFC9D0F0), d)
            for (cl in lay.clouds) {
                val shape = if (cl[3] == 0f) c1 else c2
                val s = if (cl[4] == 0f) 1f else 1.5f
                val cw = shape[0].length * u * s
                val x = cl[2] * (w + cw) - cw
                val a = (if (cl[4] == 0f) .35f else .55f) * (if (hab == "sky") 1f else .8f)
                mask(shape, x, cl[0] * floorTop, alpha(base, a), s)
            }
        }

        // Hills (land).
        if (hab == "land") {
            p.color = pal.far
            var x = 0f
            while (x < w) {
                val f = x / w
                val hh = (floorTop * (.13f + .06f * sin(f * 2 * Math.PI.toFloat() * 1.2f + lay.seedA) + .03f * sin(f * 2 * Math.PI.toFloat() * 2.7f + lay.seedB)) / u).roundToInt() * u
                cv.drawRect(x, floorTop - hh, x + u, floorTop, p)
                x += u
            }
        }

        // Pines (snow).
        if (hab == "snow") {
            for (tr in lay.trees) {
                val cx = snap(tr[0] * w)
                val th = tr[1].toInt()
                for (k in 0 until th) {
                    val half = floor(k * .62f).toInt() - (if (k % 4 == 3) 2 else 0)
                    val y = floorTop - (th + 2 - k) * u
                    px(cx - half * u, y, (2 * half + 1) * u, u, pal.far)
                    if (k % 4 == 0 && k > 0) {
                        px(cx - half * u, y, u * 2, u, alpha(c(0xFFDDE6F7), 140 / 255f))
                        px(cx + (half - 1) * u, y, u * 2, u, alpha(c(0xFFDDE6F7), 140 / 255f))
                    }
                }
                px(cx - u, floorTop - 2 * u, 3 * u, 2 * u, mix(pal.far, Color.BLACK, .3f))
            }
        }

        // Floor.
        p.color = pal.floor
        cv.drawRect(0f, floorTop, w, h, p)
        p.color = pal.edge
        cv.drawRect(0f, floorTop, w, floorTop + u, p)
        for (s in lay.specks) {
            val sy = floorTop + u * 2 + s[1] * (h - floorTop - u * 3)
            px(s[0] * w, sy, u * (if (s[2] > .7f) 2 else 1), u, alpha(if (s[2] > .5f) pal.edge else mix(pal.floor, Color.BLACK, .25f), 150 / 255f))
        }

        // Cloud-top floor (sky) and snow drifts.
        if (hab == "sky" || hab == "snow") {
            for (b in lay.bumps) disk(b[0] * w, floorTop + u * 2, b[1].toInt(), pal.edge)
            for (b in lay.bumps) disk(b[0] * w, floorTop + u * 3, b[1].toInt(), pal.floor)
        }

        // Craters (space).
        if (hab == "space") {
            for (cr in lay.craters) {
                val cx = cr[0] * w
                val cy = floorTop + u * 2 + cr[1] * (h - floorTop - u * 4)
                val cw = cr[2]
                px(cx - cw / 2 * u, cy, cw * u, u, alpha(pal.edge, 170 / 255f))
                px(cx - (cw / 2 - 1) * u, cy + u, (cw - 2) * u, u * 2, mix(pal.floor, Color.BLACK, .35f))
            }
        }

        // Grass and flowers (land).
        if (hab == "land") {
            val blade = mix(c(0xFF2A5236), c(0xFF5DA060), d)
            lay.tufts.forEachIndexed { i, tf ->
                val lean = sin(i * 1.7f) * .7f
                val bx = tf[0] * w
                for (b in 0 until tf[1].toInt()) {
                    val hb = (tf[2] + (b % 2)).toInt()
                    for (k in 1..hb) {
                        val off = (lean * Math.pow((k.toFloat() / hb).toDouble(), 1.5)).roundToInt() * u
                        px(bx + (b - tf[1] / 2) * u * 1.5f + off, floorTop - k * u, u, u, blade)
                    }
                }
            }
            val fc = listOf(c(0xFFFF8FB1), c(0xFFFFCF4A), c(0xFFE8E4FF))
            lay.flowers.forEach { fl ->
                val hb = fl[1].toInt()
                val fx = fl[0] * w
                for (k in 1..hb) px(fx, floorTop - k * u, u, u, blade)
                val col = alpha(fc[fl[2].toInt()], (150 + 80 * d) / 255f)
                px(fx - u, floorTop - (hb + 1) * u, u * 3, u, col)
                px(fx, floorTop - (hb + 2) * u, u, u * 3, col)
            }
        }

        // Seaweed, shell, rock (sea).
        if (hab == "sea") {
            for (wd in lay.weeds) {
                val hb = wd[1].toInt()
                val bx = wd[0] * w
                for (k in 1..hb) {
                    val f = k.toFloat() / hb
                    val off = (sin(wd[2] + k * .45f) * f * 2.2f).roundToInt() * u
                    px(bx + off, floorTop - k * u, u * (if (k < hb * .7f) 2 else 1), u, mix(c(0xFF1F5A48), c(0xFF3E8C66), d * (.6f + .4f * f)))
                }
            }
            mask(listOf(".XXX.", "XXXXX", "X.X.X"), w * .62f, floorTop + u * 3, alpha(c(0xFFE0B6A0), 170 / 255f))
            mask(listOf("..XXXX..", ".XXXXXXX", "XXXXXXXX"), w * .33f, floorTop - u, mix(pal.floor, Color.BLACK, .35f))
        }

        // Bubbles drifting up in the sea (a still frame of the ambient ones).
        if (hab == "sea") {
            val br = Random(7)
            repeat(5) {
                mask(shapes["bubble"]!!, br.nextFloat() * w, floorTop * (.25f + br.nextFloat() * .55f), alpha(c(0xFFBFE8FF), .45f))
            }
        }
        @Suppress("UNUSED_VARIABLE") val unused = RectF()
    }
}
