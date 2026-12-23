package dev.recepteksi.open_on_wake

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Cold start: open the app and listen from now on. After an update only listen again,
 * unless the app updated itself (`AFTER_UPDATE`): it was on screen then. */
class StartReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action !in STARTS && i.action != Intent.ACTION_MY_PACKAGE_REPLACED) return
        AutoOpen.watch(c)
        val updated = i.action == Intent.ACTION_MY_PACKAGE_REPLACED && OpenSettings.takeUpdated(c)
        if (AutoOpen.enabled(c) && (i.action in STARTS || updated)) AutoOpen.open(c)
    }

    private companion object {
        val STARTS = setOf(Intent.ACTION_BOOT_COMPLETED, "android.intent.action.QUICKBOOT_POWERON")
    }
}
