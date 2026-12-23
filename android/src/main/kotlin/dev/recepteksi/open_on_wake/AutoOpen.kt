package dev.recepteksi.open_on_wake

import android.content.Context
import android.content.Intent
import android.graphics.PixelFormat
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager

/** The setting, and opening the app. */
internal object AutoOpen {
    const val KEY_TITLE = "title"
    const val KEY_TEXT = "text"
    const val KEY_CHANNEL = "channel"

    /**
     * Some TVs bring their own launcher up a few seconds after power-on and cover the app, so the
     * launch is repeated; while the app is in front a repeat does nothing.
     */
    private val DELAYS_MS = longArrayOf(300, 3000, 7000)
    private const val ANCHOR_MS = 1500L

    private fun prefs(c: Context) = c.getSharedPreferences(OpenSettings.PREFS, Context.MODE_PRIVATE)

    fun enabled(c: Context): Boolean = OpenSettings.enabled(c)

    fun text(c: Context, key: String): String = prefs(c).getString(key, null).orEmpty()

    fun enable(c: Context, title: String, text: String, channel: String) {
        OpenSettings.setEnabled(c, true)
        describe(c, title, text, channel)
    }

    /** New words for the notification; it is shown again only while opening is on. */
    fun describe(c: Context, title: String, text: String, channel: String) {
        prefs(c).edit().putString(KEY_TITLE, title)
            .putString(KEY_TEXT, text).putString(KEY_CHANNEL, channel).apply()
        watch(c)
    }

    fun disable(c: Context) {
        OpenSettings.setEnabled(c, false)
        c.stopService(Intent(c, WatchService::class.java))
    }

    fun allowed(c: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || Settings.canDrawOverlays(c)

    /** Starts listening for the screen; the service carries on by itself. */
    fun watch(c: Context) {
        if (!enabled(c)) return
        try {
            val i = Intent(c, WatchService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) c.startForegroundService(i)
            else c.startService(i)
        } catch (_: Exception) {
            // Not allowed right now; the next start of the device or the app tries again.
        }
    }

    fun open(c: Context) {
        if (!enabled(c)) return
        val app = c.applicationContext
        val i = app.packageManager.run {
            getLaunchIntentForPackage(app.packageName)
                ?: getLeanbackLaunchIntentForPackage(app.packageName)
        }?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT) ?: return
        val main = Handler(Looper.getMainLooper())
        val anchor = addAnchor(app)
        for (delay in DELAYS_MS) {
            main.postDelayed({
                try {
                    app.startActivity(i)
                } catch (_: Exception) {
                    // Refused in the background: the permission is missing.
                }
            }, delay)
        }
        if (anchor != null) {
            main.postDelayed({
                try {
                    app.getSystemService(WindowManager::class.java).removeView(anchor)
                } catch (_: Exception) {}
            }, DELAYS_MS.last() + ANCHOR_MS)
        }
    }

    /** Android 15+ honours the permission only while the app has a window: one clear pixel. */
    private fun addAnchor(c: Context): View? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || !Settings.canDrawOverlays(c)) return null
        return try {
            View(c).also {
                c.getSystemService(WindowManager::class.java).addView(
                    it,
                    WindowManager.LayoutParams(
                        1, 1,
                        WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
                        PixelFormat.TRANSPARENT,
                    ).apply { gravity = Gravity.TOP or Gravity.START },
                )
            }
        } catch (_: Exception) {
            null
        }
    }
}
