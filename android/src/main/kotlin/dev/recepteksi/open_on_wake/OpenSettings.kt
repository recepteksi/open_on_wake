package dev.recepteksi.open_on_wake

import android.app.UiModeManager
import android.content.Context
import android.content.pm.PackageManager
import android.content.res.Configuration

/**
 * Whether opening is on. Read by receivers too, which run before any Dart code (after an update,
 * at a cold start), so an app's own wishes come from its manifest (README, "Moving an app over").
 */
internal object OpenSettings {
    const val PREFS = "open_on_wake"
    private const val KEY_ENABLED = "enabled"
    private const val META = "dev.recepteksi.open_on_wake."
    private const val TV = "tv"

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** What was chosen; else what the app kept before it used this plugin; else its default. */
    fun enabled(c: Context): Boolean {
        val p = prefs(c)
        if (p.contains(KEY_ENABLED)) return p.getBoolean(KEY_ENABLED, false)
        val onlyTv = meta(c, "DEFAULT") == TV
        if (onlyTv && !isTv(c)) return false
        return meta(c, "IMPORT")?.let { old(c, it) } ?: onlyTv
    }

    fun setEnabled(c: Context, on: Boolean) = prefs(c).edit().putBoolean(KEY_ENABLED, on).apply()

    /** True once after an update the app made itself (the flags named in AFTER_UPDATE). */
    fun takeUpdated(c: Context): Boolean {
        var was = false
        for (flag in meta(c, "AFTER_UPDATE").orEmpty().split(",")) {
            val (file, key) = split(flag) ?: continue
            if (old(c, flag) != true) continue
            was = true
            c.getSharedPreferences(file, Context.MODE_PRIVATE).edit().putBoolean(key, false).apply()
        }
        return was
    }

    /** "file/key" of a boolean in the app's preferences; null when it was never set. */
    private fun old(c: Context, flag: String): Boolean? {
        val (file, key) = split(flag) ?: return null
        return c.getSharedPreferences(file, Context.MODE_PRIVATE).all[key] as? Boolean
    }

    private fun split(flag: String): Pair<String, String>? =
        flag.trim().split("/").takeIf { it.size == 2 }?.let { it[0] to it[1] }

    private fun meta(c: Context, name: String): String? = try {
        c.packageManager.getApplicationInfo(c.packageName, PackageManager.GET_META_DATA)
            .metaData?.getString(META + name)
    } catch (_: PackageManager.NameNotFoundException) {
        null
    }

    /** A phone firmware may declare leanback too; a touchscreen tells them apart. */
    private fun isTv(c: Context): Boolean {
        val pm = c.packageManager
        return c.getSystemService(UiModeManager::class.java)?.currentModeType ==
            Configuration.UI_MODE_TYPE_TELEVISION ||
            (pm.hasSystemFeature(PackageManager.FEATURE_LEANBACK) &&
                !pm.hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN))
    }
}
