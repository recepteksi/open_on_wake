package dev.recepteksi.open_on_wake

import android.content.IntentFilter
import android.content.ComponentName
import android.app.Activity
import android.app.Application
import android.app.NotificationManager
import android.content.ContextWrapper
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.Settings
import android.view.WindowManager
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowLog
import org.robolectric.shadows.ShadowLooper
import org.robolectric.shadows.ShadowSettings
import org.robolectric.shadows.ShadowWindowManagerImpl
import java.util.concurrent.TimeUnit

/** The answers Dart gets, and a system that refuses. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [24, 26, 27, 28, 29, 30, 31, 33, 34, 35, 36], application = Application::class)
class OpenOnWakePluginTest {
    private val app: Application get() = RuntimeEnvironment.getApplication()
    private val plugin = OpenOnWakePlugin()
    private val dart by lazy { FlutterSide(app, plugin) }
    private val screen: Activity by lazy { Robolectric.buildActivity(Activity::class.java).setup().get() }
    private val words = mapOf("title" to "Board", "text" to "Opens by itself", "channel" to "Auto start")

    private fun attach() = plugin.onAttachedToActivity(dart.on(screen))

    private fun pass(ms: Long) = ShadowLooper.idleMainLooper(ms, TimeUnit.MILLISECONDS)

    private fun opened(): Intent? = shadowOf(app).nextStartedActivity

    private fun status() = dart.call("status") as Map<*, *>

    @Test
    fun `on, other words, and off`() {
        assertEquals(false, status()["enabled"])
        assertNull(dart.call("describe", words))
        assertNull("words alone start nothing", shadowOf(app).nextStartedService)
        assertNull(dart.call("enable", words))
        assertEquals(true, status()["enabled"])
        assertNotNull(shadowOf(app).nextStartedService)
        assertNull(dart.call("disable"))
        assertEquals(false, status()["enabled"])
        assertEquals(FlutterSide.NOTHING, dart.call("sing"))
    }

    @Test
    fun `an app started by hand listens again, a turned one need not`() {
        dart.call("enable", mapOf<String, String>())
        shadowOf(app).nextStartedService
        attach()
        assertNotNull(shadowOf(app).nextStartedService)
        plugin.onDetachedFromActivityForConfigChanges()
        plugin.onReattachedToActivityForConfigChanges(dart.on(screen))
        assertNull(shadowOf(app).nextStartedService)
        plugin.onDetachedFromActivity()
        plugin.onDetachedFromEngine(dart.binding)
        assertNull(dart.handler)
    }

    @Test
    fun `the page for the permission`() {
        ShadowSettings.setCanDrawOverlays(false)
        assertEquals("no screen to open it from", false, dart.call("requestPermission"))
        attach()
        val needed = RuntimeEnvironment.getApiLevel() >= 29
        assertEquals(!needed, status()["allowed"])
        assertEquals(needed, dart.call("requestPermission"))
        if (!needed) return
        assertEquals(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, opened()!!.action)
        shadowOf(app).checkActivities(true)
        assertEquals("a TV without any of the pages", false, dart.call("requestPermission"))
        ShadowSettings.setCanDrawOverlays(true)
        assertEquals("already allowed", false, dart.call("requestPermission"))
    }

    @Test
    fun `home mode without the alias, or without a screen, is a no`() {
        val none = mapOf("on" to true, "chooser" to "Home")
        assertEquals(mapOf("available" to false, "on" to false), dart.call("homeMode"))
        assertEquals(false, dart.call("setHomeMode", none))
        assertEquals(false, dart.call("leave", none))
        attach()
        assertEquals(false, dart.call("setHomeMode", none))
        assertEquals(true, dart.call("leave"))
        assertTrue(opened()!!.hasCategory(Intent.CATEGORY_HOME))
        shadowOf(app).checkActivities(true)
        assertEquals("a device without a home screen", false, dart.call("leave"))
    }

    @Test
    fun `with the permission a clear pixel lets the app open, and goes again`() {
        ShadowSettings.setCanDrawOverlays(true)
        dart.call("enable", words)
        fun windows() =
            (shadowOf(app.getSystemService(WindowManager::class.java)) as ShadowWindowManagerImpl).views.size
        AutoOpen.open(app)
        assertEquals(if (RuntimeEnvironment.getApiLevel() >= 26) 1 else 0, windows())
        pass(9_000)
        assertEquals(0, windows())
        assertNotNull(opened())
    }

    @Test
    fun `an app without a screen to launch opens nothing`() {
        dart.call("enable", words)
        AutoOpen.open(object : ContextWrapper(app) {
            override fun getApplicationContext() = this
            override fun getPackageManager(): PackageManager = app.packageManager
            override fun getPackageName() = "nobody.there"
        })
        pass(10_000)
        assertNull(opened())
    }

    @Test
    fun `a system that refuses is logged, and nothing breaks`() {
        dart.call("enable", words)
        ShadowSettings.setCanDrawOverlays(true)
        val refusing = object : ContextWrapper(app) {
            override fun getApplicationContext() = this
            override fun startActivity(i: Intent?) = throw SecurityException("refused")
            override fun startService(i: Intent?) = throw IllegalStateException("not now")
            override fun startForegroundService(i: Intent?) = throw IllegalStateException("not now")
            override fun getSystemService(name: String): Any? =
                if (name == WINDOW_SERVICE) throw SecurityException("refused") else super.getSystemService(name)
        }
        AutoOpen.watch(refusing)
        AutoOpen.open(refusing)
        pass(10_000)
        val said = ShadowLog.getLogsForTag("open_on_wake").map { it.msg }
        assertTrue("$said", said.any { "starting to listen" in it })
        assertEquals("$said", 3, said.count { "opening the app" in it })
    }

    @Test
    fun `a listener that may not run ends, and does not crash the app`() {
        dart.call("enable", words)
        val service = Robolectric.buildService(WatchService::class.java)
        shadowOf(service.get()).setThrowInStartForeground(IllegalStateException("not now"))
        service.create()
        assertTrue(shadowOf(service.get()).isStoppedBySelf)
        service.destroy()
        assertTrue(ShadowLog.getLogsForTag("open_on_wake").any { "listening" in it.msg })
    }

    @Test
    fun `a listener started after opening was turned off ends`() {
        val service = Robolectric.buildService(WatchService::class.java).create().startCommand(0, 1)
        assertTrue(shadowOf(service.get()).isStoppedBySelf)
        assertNull(service.get().onBind(null))
        service.destroy()
    }

    @Test
    fun `without words the notification has the app's name`() {
        dart.call("enable", mapOf<String, String>())
        app.applicationInfo.icon = android.R.drawable.ic_delete
        val service = Robolectric.buildService(WatchService::class.java).create().startCommand(0, 1)
        val shown = shadowOf(service.get()).lastForegroundNotification
        assertEquals(android.R.drawable.ic_delete, shown.smallIcon.resId)
        if (RuntimeEnvironment.getApiLevel() >= 26) {
            val manager = app.getSystemService(NotificationManager::class.java)
            assertEquals("Auto start", manager.getNotificationChannel("open_on_wake").name)
        }
        assertFalse(shadowOf(service.get()).isStoppedBySelf)
        service.destroy()
    }

    @Test
    fun `a broadcast that is not a start does nothing`() {
        dart.call("enable", words)
        shadowOf(app).nextStartedService
        StartReceiver().onReceive(app, Intent("something else"))
        pass(1_000)
        assertNull(opened())
        assertNull(shadowOf(app).nextStartedService)
    }

    @Test
    fun `Dart switches the home mode on and off`() {
        attach()
        val alias = ComponentName(app, "x.HomeAlias")
        shadowOf(app.packageManager).run {
            addActivityIfNotPresent(alias)
            addIntentFilterForActivity(
                alias,
                IntentFilter(Intent.ACTION_MAIN).apply {
                    addCategory(Intent.CATEGORY_HOME)
                    addCategory(Intent.CATEGORY_DEFAULT)
                },
            )
        }
        for (on in listOf(true, false)) {
            assertEquals(true, dart.call("setHomeMode", mapOf("on" to on, "chooser" to "Home")))
            assertEquals(mapOf("available" to true, "on" to on), dart.call("homeMode"))
        }
    }
}
