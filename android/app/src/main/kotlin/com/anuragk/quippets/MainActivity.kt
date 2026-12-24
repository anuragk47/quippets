package com.anuragk.quippets

import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the Flutter app and the "quippets/widget" channel (see
 * lib/core/widget_bridge.dart): shared widget data, pinning a widget, links
 * from widgets, the phone's quiet modes, and the system save/open screens
 * for backups.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var initialLink: String? = null
    private var pendingSave: Pair<String, MethodChannel.Result>? = null
    private var pendingOpen: MethodChannel.Result? = null

    /** Tells the app when the ringer mode or Do Not Disturb changes. */
    private val quietWatcher = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            channel?.invokeMethod("phoneQuiet", PhoneQuiet.toMap(this@MainActivity))
        }
    }
    private var watchingQuiet = false

    companion object {
        private const val REQ_SAVE = 4101
        private const val REQ_OPEN = 4102
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        initialLink = intent?.data?.toString()
        val ch = MethodChannel(engine.dartExecutor.binaryMessenger, "quippets/widget")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "initialLink" -> {
                        result.success(initialLink)
                        initialLink = null
                    }
                    "put" -> {
                        val map = call.arguments as Map<*, *>
                        val e = WidgetStore.prefs(this).edit()
                        // An empty string removes the key (old line queues).
                        for ((k, v) in map) if (k is String && v is String) {
                            if (v.isEmpty()) e.remove(k) else e.putString(k, v)
                        }
                        e.apply()
                        result.success(null)
                    }
                    "get" -> result.success(WidgetStore.prefs(this).getString(call.arguments as String, null))
                    "refresh" -> {
                        WideWidgetProvider.refreshAll(this)
                        result.success(null)
                    }
                    "pinSupported" -> result.success(AppWidgetManager.getInstance(this).isRequestPinAppWidgetSupported)
                    "requestPin" -> result.success(requestPin(call.arguments as String))
                    "widgets" -> {
                        val st = WidgetStore.state(this)
                        result.success(WideWidgetProvider.ids(this).map { id ->
                            mapOf("id" to id, "pet" to WidgetStore.petFor(this, id, st))
                        })
                    }
                    "takeBoops" -> result.success(WidgetStore.takeBoops(this))
                    "takeSeen" -> result.success(WidgetStore.takeSeen(this))
                    "artDir" -> result.success(WidgetStore.artDir(this).absolutePath)
                    "phoneQuiet" -> result.success(PhoneQuiet.toMap(this))
                    "saveFile" -> {
                        val name = call.argument<String>("name") ?: "quippets-backup.json"
                        val text = call.argument<String>("text") ?: ""
                        pendingSave = text to result
                        val i = Intent(Intent.ACTION_CREATE_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("application/json")
                            .putExtra(Intent.EXTRA_TITLE, name)
                        @Suppress("DEPRECATION")
                        startActivityForResult(i, REQ_SAVE)
                    }
                    "openFile" -> {
                        pendingOpen = result
                        val i = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*")
                            .putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain", "application/octet-stream"))
                        @Suppress("DEPRECATION")
                        startActivityForResult(i, REQ_OPEN)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("failed", e.message, null)
            }
        }
    }

    private fun requestPin(pet: String): Boolean {
        val m = AppWidgetManager.getInstance(this)
        if (!m.isRequestPinAppWidgetSupported) return false
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
        // The launcher adds the new widget's id to this broadcast.
        val cb = PendingIntent.getBroadcast(
            this, pet.hashCode(),
            Intent(this, WideWidgetProvider::class.java)
                .setAction(WideWidgetProvider.ACTION_PINNED)
                .putExtra(WideWidgetProvider.EXTRA_PET, pet),
            flags,
        )
        val provider = WideWidgetProvider.component(this)
        // The launcher's "Add widget?" box shows this pet, not the stock
        // picture. If that can't be drawn or sent, ask without it.
        try {
            WideWidgetProvider.preview(this, pet)?.let {
                val extras = Bundle().apply { putParcelable(AppWidgetManager.EXTRA_APPWIDGET_PREVIEW, it) }
                if (m.requestPinAppWidget(provider, extras, cb)) return true
            }
        } catch (_: Exception) {
        }
        return m.requestPinAppWidget(provider, null, cb)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.data?.toString()?.let { channel?.invokeMethod("link", it) }
    }

    override fun onResume() {
        super.onResume()
        // Widgets may have been added or removed while we were away.
        channel?.invokeMethod("widgetsChanged", null)
        // Quiet modes may have changed too (touch feedback has no broadcast).
        channel?.invokeMethod("phoneQuiet", PhoneQuiet.toMap(this))
        if (!watchingQuiet) {
            val f = IntentFilter().apply {
                addAction(AudioManager.RINGER_MODE_CHANGED_ACTION)
                addAction(NotificationManager.ACTION_INTERRUPTION_FILTER_CHANGED)
            }
            if (Build.VERSION.SDK_INT >= 33) registerReceiver(quietWatcher, f, Context.RECEIVER_NOT_EXPORTED)
            else registerReceiver(quietWatcher, f)
            watchingQuiet = true
        }
    }

    override fun onPause() {
        if (watchingQuiet) {
            try { unregisterReceiver(quietWatcher) } catch (_: Exception) {}
            watchingQuiet = false
        }
        super.onPause()
    }

    @Deprecated("Uses the platform activity result API; fine for two simple pickers.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        val uri: Uri? = if (resultCode == RESULT_OK) data?.data else null
        when (requestCode) {
            REQ_SAVE -> {
                val (text, res) = pendingSave ?: return
                pendingSave = null
                if (uri == null) {
                    res.success(false)
                    return
                }
                try {
                    contentResolver.openOutputStream(uri, "wt")?.use { it.write(text.toByteArray()) }
                    res.success(true)
                } catch (e: Exception) {
                    res.error("save", e.message, null)
                }
            }
            REQ_OPEN -> {
                val res = pendingOpen ?: return
                pendingOpen = null
                if (uri == null) {
                    res.success(null)
                    return
                }
                try {
                    val text = contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
                    res.success(text)
                } catch (e: Exception) {
                    res.error("open", e.message, null)
                }
            }
        }
    }
}
