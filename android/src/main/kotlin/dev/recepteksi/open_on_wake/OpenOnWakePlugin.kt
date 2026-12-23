package dev.recepteksi.open_on_wake

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** The channel to Dart. */
class OpenOnWakePlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware {
    private lateinit var channel: MethodChannel
    private lateinit var app: Context
    private var activity: Activity? = null

    override fun onAttachedToEngine(b: FlutterPlugin.FlutterPluginBinding) {
        app = b.applicationContext
        channel = MethodChannel(b.binaryMessenger, "open_on_wake")
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(b: FlutterPlugin.FlutterPluginBinding) =
        channel.setMethodCallHandler(null)

    override fun onAttachedToActivity(b: ActivityPluginBinding) {
        activity = b.activity
        AutoOpen.watch(app) // Started by hand after the system stopped the service.
    }

    override fun onDetachedFromActivity() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(b: ActivityPluginBinding) {
        activity = b.activity
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "enable", "describe" -> {
                val title = call.argument<String>(AutoOpen.KEY_TITLE).orEmpty()
                val text = call.argument<String>(AutoOpen.KEY_TEXT).orEmpty()
                val name = call.argument<String>(AutoOpen.KEY_CHANNEL).orEmpty()
                if (call.method == "enable") AutoOpen.enable(app, title, text, name)
                else AutoOpen.describe(app, title, text, name)
                result.success(null)
            }
            "homeMode" -> result.success(
                mapOf("available" to HomeMode.available(app), "on" to HomeMode.on(app)),
            )
            "setHomeMode" -> result.success(
                activity?.let {
                    HomeMode.set(it, call.argument<Boolean>("on") == true, chooser(call))
                } ?: false,
            )
            "leave" -> result.success(activity?.let { HomeMode.leave(it, chooser(call)) } ?: false)
            "disable" -> {
                AutoOpen.disable(app)
                result.success(null)
            }
            "status" -> result.success(
                mapOf("enabled" to AutoOpen.enabled(app), "allowed" to AutoOpen.allowed(app)),
            )
            "requestPermission" -> result.success(ask())
            else -> result.notImplemented()
        }
    }

    private fun chooser(call: MethodCall) = call.argument<String>("chooser").orEmpty()

    private fun ask(): Boolean {
        val a = activity ?: return false
        if (AutoOpen.allowed(a)) return false
        val mine = Uri.parse("package:${a.packageName}")
        // Some TVs have only the list of apps, not the page of one; some have neither.
        for (page in listOf(
            Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, mine),
            Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, mine),
        )) {
            val opened = attempt("nothing opens $page", false) {
                a.startActivity(page)
                true
            }
            if (opened) return true
        }
        return false
    }
}
