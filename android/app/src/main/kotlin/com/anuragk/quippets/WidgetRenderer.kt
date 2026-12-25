package com.anuragk.quippets

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.fonts.Font
import android.graphics.fonts.FontFamily
import android.graphics.fonts.FontStyle
import android.os.Build
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt
import kotlin.random.Random

/**
 * Draws the whole Wide widget as one picture: habitat scene, pet (with boop
 * frames), particles, the tagged speech bubble and the open icon in the corner.
 * Everything is laid out in dp and drawn at [scale] pixels per dp.
 */
object WidgetRenderer {
    enum class Mode { NORMAL, EMPTY, SWAPPED }

    /** One frame of the pet: squash/stretch, lift, particles and pixel scatter. */
    data class Frame(
        val sx: Float = 1f,
        val sy: Float = 1f,
        val lift: Float = 0f, // dp up
        val particles: Float = -1f, // 0..1 progress, -1 = none
        val scatter: Float = 0f, // 0..1 pixel burst
        val seed: Int = 0,
    ) {
        companion object {
            val idle = Frame()
        }
    }

    // Colours shared with the app (lib/core/tokens.dart).
    private const val BUBBLE = 0xFFF4EFFC.toInt()
    private const val ON_BUBBLE = 0xFF1A1430.toInt()
    private const val ON_BUBBLE_MUTE = 0xA61A1430.toInt()
    private const val EDGE = 0x40000000

    private val particleShapes = mapOf(
        "heart" to listOf(".X.X.", "XXXXX", "XXXXX", ".XXX.", "..X.."),
        "note" to listOf("..XX", "..X.", "..X.", "XXX.", "XX.."),
        "bubble" to listOf(".XX.", "X..X", "X..X", ".XX."),
        "star" to listOf("..X..", ".XXX.", "XXXXX", ".XXX.", "..X.."),
        "spark" to listOf(".X.", "XXX", ".X."),
        "z" to listOf("XXXX", "..X.", ".X..", "XXXX"),
        "drop" to listOf(".X.", "XXX", ".X."),
        "snow" to listOf("X.X", ".X.", "X.X"),
    )
    private val particleColors = mapOf(
        "heart" to listOf(0xFFFF5C8A, 0xFFFF8FB1),
        "note" to listOf(0xFF7CD4FF, 0xFFFFCF4A, 0xFFC9A9FF),
        "bubble" to listOf(0xFF9BE7FF, 0xFFD4F5FF),
        "star" to listOf(0xFFFFCF4A, 0xFFFFF3B0, 0xFFFF9F43),
        "spark" to listOf(0xFFFFFFFF, 0xFFC9A9FF, 0xFF7CD4FF, 0xFFFFCF4A),
        "z" to listOf(0xFFC9A9FF),
        "drop" to listOf(0xFF7CD4FF, 0xFFBFEAFF),
        "snow" to listOf(0xFFFFFFFF, 0xFFDCE8FF),
    )

    private val iconOpen = listOf("...XXXXX", "......XX", ".....X.X", "....X..X", "...X....", "..X.....", ".X......", "X.......")

    private val faces = mutableMapOf<Int, Typeface>()
    private val sceneCache = LinkedHashMap<String, Bitmap>()

    /** Pixelify Sans with Quippets Digits for numbers, at a real variable weight. */
    fun face(ctx: Context, weight: Int): Typeface = faces.getOrPut(weight) {
        val pixPath = "flutter_assets/assets/fonts/PixelifySans.ttf"
        val digPath = if (weight >= 600) "flutter_assets/assets/fonts/QuippetsDigits-Bold.ttf" else "flutter_assets/assets/fonts/QuippetsDigits-Regular.ttf"
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                val pix = Font.Builder(ctx.assets, pixPath).setFontVariationSettings("'wght' $weight").setWeight(weight).build()
                val dig = Font.Builder(ctx.assets, digPath).setWeight(weight).build()
                Typeface.CustomFallbackBuilder(FontFamily.Builder(dig).build())
                    .addCustomFallback(FontFamily.Builder(pix).build())
                    .setStyle(FontStyle(weight, FontStyle.FONT_SLANT_UPRIGHT))
                    .build()
            } else {
                val base = Typeface.createFromAsset(ctx.assets, pixPath)
                if (weight >= 600) Typeface.create(base, Typeface.BOLD) else base
            }
        } catch (_: Exception) {
            Typeface.MONOSPACE
        }
    }

    /**
     * Android 12+ sends the picture to the launcher in shared memory
     * ([forLauncher]), so it can be drawn at the screen's full density and
     * 32-bit colour: one widget pixel per screen pixel, nothing stretched.
     * Older versions copy it through a ~1 MB pipe, so they stay smaller
     * (16-bit, < ~600 KB) and the launcher scales them up.
     */
    val fullRes: Boolean get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S

    private val config: Bitmap.Config get() = if (fullRes) Bitmap.Config.ARGB_8888 else Bitmap.Config.RGB_565

    /** Pixels per dp. */
    fun scaleFor(density: Float, wDp: Float, hDp: Float): Float {
        val budget = if (fullRes) 6_000_000f else 240_000f
        return min(density, sqrt(budget / (wDp * hDp))).coerceAtLeast(1f)
    }

    /** The bitmap to hand to RemoteViews (shared memory on Android 12+). */
    fun forLauncher(bmp: Bitmap): Bitmap = if (fullRes) bmp.asShared() else bmp

    fun render(
        ctx: Context,
        wDp: Float,
        hDp: Float,
        scale: Float,
        pet: WPet?,
        line: WidgetStore.Line?,
        showBubble: Boolean,
        mode: Mode,
        frame: Frame,
        daylight: Float,
        art: Bitmap? = null,
        boops: Int? = null,
    ): Bitmap {
        val w = max(1, (wDp * scale).roundToInt())
        val h = max(1, (hDp * scale).roundToInt())
        val dp = scale
        val u = max(2f, floor(h / 90f))
        val floorTop = ((h * .72f) / u).roundToInt() * u

        // The scene is the same for every boop frame: draw it once, then copy.
        val hab = pet?.habitat ?: "land"
        val sceneKey = "$w x $h|$hab|${(daylight * 50).roundToInt()}"
        val base = synchronized(sceneCache) {
            sceneCache[sceneKey] ?: Bitmap.createBitmap(w, h, config).also { b ->
                // Sun and moon sit left of the corner icon.
                Scene.paint(Canvas(b), w.toFloat(), h.toFloat(), u, floorTop, hab, daylight, sunX = .6f)
                sceneCache[sceneKey] = b
                while (sceneCache.size > 3) sceneCache.remove(sceneCache.keys.first())
            }
        }
        val bmp = base.copy(config, true)
        val cv = Canvas(bmp)

        val p = Paint().apply { isAntiAlias = false }

        // ---- Pet ----
        var spriteRight = 14 * dp
        var spriteTop = h * .4f
        var spriteCx = 0f
        if (pet != null && pet.gridW > 0) {
            val sizeDp = min(hDp * .6f, 96f)
            val cell = max(1f, floor(sizeDp * dp / pet.gridW))
            val sw = cell * pet.gridW
            val sh = cell * pet.gridH
            val left = 14 * dp
            val feet = h - 12 * dp
            val cx = left + sw / 2
            spriteCx = cx
            spriteRight = left + sw
            spriteTop = feet - sh - frame.lift * dp

            // Shadow, smaller while in the air.
            val shrink = 1f / (1f + frame.lift / 30f)
            p.color = 0x40000000
            val shw = sw * .62f * shrink
            cv.drawRect(cx - shw / 2, feet - cell * .5f, cx + shw / 2, feet + cell * .7f, p)

            val alpha = if (mode == Mode.EMPTY) .35f else if (mode == Mode.SWAPPED) .5f else 1f
            if (art != null && frame.scatter == 0f) {
                // The app's own picture of the pet in this pose (face, accessory,
                // sign), ART_CELL px a cell: scaled to this cell size, feet on the floor.
                val k = cell / ART_CELL
                val ox = (cx - ART_FEET_X * cell).roundToInt().toFloat()
                val oy = (feet - frame.lift * dp - ART_FEET_Y * cell).roundToInt().toFloat()
                cv.save()
                cv.scale(frame.sx, frame.sy, cx, feet - frame.lift * dp)
                cv.translate(ox, oy)
                cv.scale(k, k)
                val ap = Paint().apply { isFilterBitmap = false; this.alpha = (alpha * 255).roundToInt() }
                cv.drawBitmap(art, 0f, 0f, ap)
                cv.restore()
            } else {
            cv.save()
            cv.translate(cx, feet - frame.lift * dp)
            cv.scale(frame.sx, frame.sy)
            val r = Random(frame.seed + 11)
            val gx = pet.gridW / 2f - .5f
            val gy = pet.gridH / 2f - .5f
            for (c in pet.cells) {
                var ox = 0f
                var oy = 0f
                if (frame.scatter > 0f) {
                    val vx = (c.x - gx) * (.6f + r.nextFloat() * .9f) + (r.nextFloat() - .5f) * 3f
                    val vy = (c.y - gy) * (.6f + r.nextFloat() * .9f) - (2f + r.nextFloat() * 4f)
                    ox = vx * cell * 1.4f * frame.scatter
                    oy = vy * cell * 1.4f * frame.scatter
                }
                p.color = Scene.alpha(c.color, alpha)
                val x = -sw / 2 + c.x * cell + ox
                val y = -sh + c.y * cell + oy
                cv.drawRect(x, y, x + cell, y + cell, p)
            }
            cv.restore()
            }

            // Particles rising from the pet.
            if (frame.particles >= 0f) {
                val kind = if (particleShapes.containsKey(pet.particles)) pet.particles else "spark"
                val shape = particleShapes[kind]!!
                val cols = particleColors[kind]!!
                val pr = Random(frame.seed)
                val ps = max(1f, floor(2f * dp))
                repeat(6) {
                    val sx = cx + (pr.nextFloat() - .5f) * sw * .9f + (pr.nextFloat() - .5f) * 26 * dp * frame.particles
                    val sy = spriteTop + sh * .25f - (10 + pr.nextFloat() * 22) * dp * frame.particles
                    val a = (1f - max(0f, (frame.particles - .55f) / .45f)).coerceIn(0f, 1f)
                    p.color = Scene.alpha(cols[pr.nextInt(cols.size)].toInt(), a)
                    shape.forEachIndexed { ry, row ->
                        row.forEachIndexed { rx, ch ->
                            if (ch == 'X') cv.drawRect(sx + rx * ps, sy + ry * ps, sx + (rx + 1) * ps, sy + (ry + 1) * ps, p)
                        }
                    }
                }
            }
        }

        // ---- Bubble ----
        if (showBubble && line != null) {
            drawBubble(ctx, cv, dp, w.toFloat(), h.toFloat(), spriteRight + 10 * dp, line, pet != null)
        }

        // ---- Open icon (its tap area is a view at the same spot) ----
        drawIcon(cv, dp, w - (4 + 38) * dp, 4 * dp, iconOpen)

        // ---- Boops so far, over the pet, so the bubble gets the full height ----
        if (boops != null && boops > 0 && mode == Mode.NORMAL) drawBoops(ctx, cv, dp, boops)

        @Suppress("UNUSED_VARIABLE") val keep = spriteCx
        return bmp
    }

    /** Pictures drawn by the app are this many px a sprite cell, with the
     *  pet's feet at (ART_FEET_X, ART_FEET_Y) cells (lib/core/widget_art.dart). */
    private const val ART_CELL = 8f
    private const val ART_FEET_X = 13f
    private const val ART_FEET_Y = 27f

    private val artCache = object : android.util.LruCache<String, Bitmap>(12) {}

    /** A picture from the app, decoded once (it only changes when redrawn under a new name). */
    fun loadArt(f: java.io.File): Bitmap? {
        val key = "${f.path}|${f.lastModified()}"
        artCache.get(key)?.let { return it }
        val opts = android.graphics.BitmapFactory.Options().apply { inScaled = false }
        val b = android.graphics.BitmapFactory.decodeFile(f.path, opts) ?: return null
        artCache.put(key, b)
        return b
    }

    /** Exact up to 9,999, then 10k, 12.3k, 123k, 1.2M (shortCount in state.dart). */
    private fun shortCount(n: Int): String {
        if (n < 10_000) return String.format("%,d", n)
        val unit = if (n < 1_000_000) 1_000 else 1_000_000
        val mark = if (n < 1_000_000) "k" else "M"
        val tenths = n / (unit / 10)
        return if (tenths >= 1_000 || tenths % 10 == 0) "${tenths / 10}$mark" else "${tenths / 10}.${tenths % 10}$mark"
    }

    /** "123 boops" in a small chip at the top left (as on iOS). */
    private fun drawBoops(ctx: Context, cv: Canvas, dp: Float, n: Int) {
        val num = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { typeface = face(ctx, 700); textSize = 12.5f * dp; color = 0xFFFFCF4A.toInt() }
        val word = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { typeface = face(ctx, 600); textSize = 11f * dp; color = 0xE6FFFFFF.toInt() }
        val a = shortCount(n)
        val b = if (n == 1) " boop" else " boops"
        val tw = num.measureText(a) + word.measureText(b)
        val left = 10 * dp
        val top = 10 * dp
        val r = RectF(left, top, left + tw + 16 * dp, top + 20 * dp)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = 0x4D000000 }
        cv.drawRoundRect(r, 7 * dp, 7 * dp, p)
        val base = r.centerY() + 4.3f * dp
        cv.drawText(a, r.left + 8 * dp, base, num)
        cv.drawText(b, r.left + 8 * dp + num.measureText(a), base, word)
    }

    private fun drawIcon(cv: Canvas, dp: Float, x: Float, y: Float, mask: List<String>) {
        val p = Paint().apply { isAntiAlias = true; color = 0x4D000000 }
        val chip = 30 * dp
        val cx = x + 4 * dp
        val cy = y + 4 * dp
        cv.drawRoundRect(RectF(cx, cy, cx + chip, cy + chip), 8 * dp, 8 * dp, p)
        p.isAntiAlias = false
        p.color = 0xE6FFFFFF.toInt()
        val cell = floor(2 * dp).coerceAtLeast(1f)
        val ox = cx + (chip - cell * 8) / 2
        val oy = cy + (chip - cell * 8) / 2
        mask.forEachIndexed { ry, row ->
            row.forEachIndexed { rx, ch ->
                if (ch == 'X') cv.drawRect(ox + rx * cell, oy + ry * cell, ox + (rx + 1) * cell, oy + (ry + 1) * cell, p)
            }
        }
    }

    /** Smallest text below the open icon, then beside it (dp). */
    private const val MIN_BELOW = 12f
    private const val MIN_BESIDE = 10f

    /** Line text size in dp by length: big for short lines, smaller for long ones. */
    private fun lineSize(n: Int): Float = when {
        n <= 20 -> 20f
        n <= 45 -> 17f
        n <= 90 -> 15f
        else -> 14f
    }

    private fun drawBubble(ctx: Context, cv: Canvas, dp: Float, w: Float, h: Float, left0: Float, line: WidgetStore.Line, tail: Boolean) {
        val right = w - 12 * dp
        val left = left0
        if (right - left < 60 * dp) return
        val padH = 10 * dp
        val padV = 7 * dp
        val bottom = h - 12 * dp

        val tagPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = face(ctx, 700); textSize = 10.5f * dp; color = ON_BUBBLE_MUTE
        }
        val textPaint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = face(ctx, 600); color = ON_BUBBLE
        }
        val tagH = 14 * dp
        val gap = 2 * dp
        // Below the open icon, or (see below) beside it.
        var topLimit = 46 * dp
        var maxW = min(right - left, 236 * dp)
        fun innerW() = (maxW - padH * 2).roundToInt().coerceAtLeast(10)
        fun avail() = bottom - topLimit - padV * 2 - tagH - gap
        fun build(size: Float, maxLines: Int = Int.MAX_VALUE): StaticLayout {
            textPaint.textSize = size * dp
            return StaticLayout.Builder.obtain(line.text, 0, line.text.length, textPaint, innerW())
                .setAlignment(Layout.Alignment.ALIGN_NORMAL)
                .setLineSpacing(0f, 1.12f)
                .setIncludePad(false)
                .setMaxLines(maxLines)
                .setEllipsize(TextUtils.TruncateAt.END)
                .build()
        }
        // Short lines start big, long ones small (same length steps as the
        // app's widgetLineSize in bubble_fit.dart); then step down until the
        // whole line fits. Lines too long for that go up beside the open icon,
        // a little narrower, and are only cut with "…" at the smallest size.
        var size = lineSize(line.text.codePointCount(0, line.text.length))
        var layout = build(size)
        while (layout.height > avail() && size > MIN_BELOW) {
            size = max(MIN_BELOW, size - 1f)
            layout = build(size)
        }
        val besideW = min(w - 44 * dp - left, 296 * dp)
        if (layout.height > avail() && besideW >= 60 * dp) {
            topLimit = 8 * dp
            maxW = besideW
            size = MIN_BELOW + 2f
            layout = build(size)
            while (layout.height > avail() && size > MIN_BESIDE) {
                size -= 1f
                layout = build(size)
            }
        }
        if (layout.height > avail()) {
            val lineH = textPaint.fontSpacing * 1.12f
            layout = build(size, max(1, floor(avail() / lineH).toInt()))
        }
        var textW = 0f
        for (i in 0 until layout.lineCount) textW = max(textW, layout.getLineWidth(i))
        val tag = TextUtils.ellipsize(line.tag, tagPaint, innerW() - 9 * dp, TextUtils.TruncateAt.END).toString()
        val tagW = 9 * dp + tagPaint.measureText(tag)
        val bw = min(maxW, max(textW, tagW) + padH * 2)
        val bh = padV * 2 + tagH + gap + layout.height
        val top = max(topLimit, bottom - bh)
        val rect = RectF(left, top, left + bw, top + bh)

        val p = Paint(Paint.ANTI_ALIAS_FLAG)
        p.color = EDGE
        cv.drawRoundRect(RectF(rect.left, rect.top + 3 * dp, rect.right, rect.bottom + 3 * dp), 9 * dp, 9 * dp, p)
        p.color = BUBBLE
        cv.drawRoundRect(rect, 9 * dp, 9 * dp, p)
        if (tail) {
            val path = Path().apply {
                moveTo(rect.left + 1, rect.bottom - 16 * dp)
                lineTo(rect.left - 7 * dp, rect.bottom - 6 * dp)
                lineTo(rect.left + 1, rect.bottom - 7 * dp)
                close()
            }
            cv.drawPath(path, p)
        }

        // Tag: coloured square + label.
        val dotP = Paint().apply { color = line.dot or 0xFF000000.toInt() }
        val ty = rect.top + padV
        cv.drawRect(rect.left + padH, ty + 4 * dp, rect.left + padH + 5 * dp, ty + 9 * dp, dotP)
        cv.drawText(tag, rect.left + padH + 9 * dp, ty + 10.5f * dp, tagPaint)

        cv.save()
        cv.translate(rect.left + padH, ty + tagH + gap)
        layout.draw(cv)
        cv.restore()
    }
}
