package com.anuragk.quippets

import android.app.NotificationManager
import android.content.Context
import android.media.AudioManager
import android.provider.Settings

/**
 * Whether the phone wants quiet right now. Used by the widget on every boop
 * and sent to the app (MainActivity pushes changes as they happen).
 *
 * - Sound plays only with the ringer on Sound (not Vibrate or Silent) and Do
 *   Not Disturb off. Volume then follows the media volume, like a game.
 * - Haptics are off on Silent, and when the phone's own touch feedback is off.
 */
object PhoneQuiet {
    fun soundAllowed(ctx: Context): Boolean {
        return try {
            val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (am.ringerMode != AudioManager.RINGER_MODE_NORMAL) return false
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val f = nm.currentInterruptionFilter
            f == NotificationManager.INTERRUPTION_FILTER_ALL || f == NotificationManager.INTERRUPTION_FILTER_UNKNOWN
        } catch (_: Exception) {
            true
        }
    }

    fun hapticsAllowed(ctx: Context): Boolean {
        return try {
            val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (am.ringerMode == AudioManager.RINGER_MODE_SILENT) return false
            Settings.System.getInt(ctx.contentResolver, Settings.System.HAPTIC_FEEDBACK_ENABLED, 1) != 0
        } catch (_: Exception) {
            true
        }
    }

    fun toMap(ctx: Context): Map<String, Boolean> =
        mapOf("sound" to soundAllowed(ctx), "haptics" to hapticsAllowed(ctx))
}
