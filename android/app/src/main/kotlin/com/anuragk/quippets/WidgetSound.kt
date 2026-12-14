package com.anuragk.quippets

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import java.io.File

/**
 * Boop sounds and a buzz for the widget. Sounds come from the app's assets.
 * Both stay quiet when the phone asks for quiet (see PhoneQuiet). Sounds play
 * at the media volume, like the app, and never pause your music.
 */
object WidgetSound {
    private var pool: SoundPool? = null
    private val ids = mutableMapOf<String, Int>()
    private val ready = mutableSetOf<Int>()
    private val waiting = mutableMapOf<Int, Float>()

    @Synchronized
    private fun pool(): SoundPool {
        pool?.let { return it }
        val p = SoundPool.Builder()
            .setMaxStreams(4)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .build()
        p.setOnLoadCompleteListener { sp, id, status ->
            if (status == 0) {
                ready.add(id)
                waiting.remove(id)?.let { v -> sp.play(id, v, v, 1, 0, 1f) }
            }
        }
        pool = p
        return p
    }

    fun play(ctx: Context, name: String, volume: Float = .8f) {
        if (!PhoneQuiet.soundAllowed(ctx)) return
        try {
            val p = pool()
            val id = ids[name] ?: load(ctx, p, name)?.also { ids[name] = it } ?: return
            if (ready.contains(id)) p.play(id, volume, volume, 1, 0, 1f) else waiting[id] = volume
        } catch (_: Exception) {
        }
    }

    private fun load(ctx: Context, p: SoundPool, name: String): Int? {
        val path = "flutter_assets/assets/sounds/$name.wav"
        return try {
            ctx.assets.openFd(path).use { fd -> p.load(fd, 1) }
        } catch (_: Exception) {
            // Compressed in the APK: copy it out once, then load from the file.
            try {
                val f = File(ctx.cacheDir, "snd_$name.wav")
                if (!f.exists()) ctx.assets.open(path).use { input -> f.outputStream().use { input.copyTo(it) } }
                p.load(f.absolutePath, 1)
            } catch (_: Exception) {
                null
            }
        }
    }

    fun tick(ctx: Context, strong: Boolean = false) {
        if (!PhoneQuiet.hapticsAllowed(ctx)) return
        try {
            val v: Vibrator = if (Build.VERSION.SDK_INT >= 31) {
                (ctx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                ctx.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            // A firm, short buzz you can actually feel (the old "tick" was too
            // faint on most phones); a double buzz for the pixel burst.
            val amp = if (v.hasAmplitudeControl()) 255 else VibrationEffect.DEFAULT_AMPLITUDE
            val effect = if (strong) {
                VibrationEffect.createWaveform(longArrayOf(0, 45, 70, 60), intArrayOf(0, amp, 0, amp), -1)
            } else {
                VibrationEffect.createOneShot(40, amp)
            }
            if (Build.VERSION.SDK_INT >= 33) {
                // Touch feedback: follows the phone's vibration strength setting.
                v.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH))
            } else {
                v.vibrate(effect)
            }
        } catch (_: Exception) {
        }
    }
}
