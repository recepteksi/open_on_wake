package dev.recepteksi.open_on_wake

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

/** Waits for "screen on", which cannot be declared in the manifest. No timer, no polling. */
class WatchService : Service() {
    private var receiver: BroadcastReceiver? = null

    override fun onCreate() {
        super.onCreate()
        if (!goForeground()) {
            stopSelf()
            return
        }
        val r = object : BroadcastReceiver() {
            override fun onReceive(c: Context, i: Intent) = AutoOpen.open(c)
        }
        val filter = IntentFilter(Intent.ACTION_SCREEN_ON)
        if (Build.VERSION.SDK_INT >= 33) registerReceiver(r, filter, Context.RECEIVER_NOT_EXPORTED)
        else registerReceiver(r, filter)
        receiver = r
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!AutoOpen.enabled(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        goForeground() // again, so that new texts show
        return START_STICKY
    }

    override fun onDestroy() {
        receiver?.let { unregisterReceiver(it) }
        receiver = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun goForeground(): Boolean = try {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    AutoOpen.text(this, AutoOpen.KEY_CHANNEL).ifEmpty { "Auto start" },
                    NotificationManager.IMPORTANCE_MIN,
                )
            )
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val n = builder
            .setSmallIcon(applicationInfo.icon.takeIf { it != 0 } ?: android.R.drawable.ic_menu_view)
            .setContentTitle(
                AutoOpen.text(this, AutoOpen.KEY_TITLE).ifEmpty { applicationInfo.loadLabel(packageManager) },
            )
            .setContentText(AutoOpen.text(this, AutoOpen.KEY_TEXT))
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= 34) {
            startForeground(ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(ID, n)
        }
        true
    } catch (_: Exception) {
        false // Refused in this moment; see AutoOpen.watch.
    }

    private companion object {
        const val CHANNEL = "open_on_wake"
        const val ID = 7401
    }
}
