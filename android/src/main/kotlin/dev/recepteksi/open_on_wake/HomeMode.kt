package dev.recepteksi.open_on_wake

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings

/**
 * For firmware that blocks every other way: the app offered as the home screen. It is an
 * activity-alias in the app's manifest with the HOME category, disabled until switched on.
 */
internal object HomeMode {
    private val home get() = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)

    @Suppress("DEPRECATION")
    private fun alias(c: Context): ComponentName? = c.packageManager.queryIntentActivities(
        home.setPackage(c.packageName),
        PackageManager.MATCH_DISABLED_COMPONENTS,
    ).firstOrNull()?.activityInfo?.let { ComponentName(it.packageName, it.name) }

    fun available(c: Context): Boolean = alias(c) != null

    fun on(c: Context): Boolean = alias(c)?.let {
        c.packageManager.getComponentEnabledSetting(it) ==
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED
    } == true

    /** Then lets the user choose the home screen: this app, or the device's own again. */
    fun set(a: Activity, on: Boolean, chooser: String): Boolean {
        a.packageManager.setComponentEnabledSetting(
            alias(a) ?: return false,
            if (on) PackageManager.COMPONENT_ENABLED_STATE_ENABLED
            else PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP,
        )
        return start(a, Intent(Settings.ACTION_HOME_SETTINGS)) || choose(a, chooser)
    }

    /** To the device's own home screen, also while this app is one. */
    fun leave(a: Activity, chooser: String): Boolean =
        if (on(a)) choose(a, chooser) else start(a, home)

    private fun choose(a: Activity, title: String) = start(a, Intent.createChooser(home, title))

    private fun start(a: Activity, i: Intent): Boolean = try {
        a.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: Exception) {
        false
    }
}
