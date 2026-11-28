package app.tawabti.widgets

import android.content.Context
import android.content.Intent
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

/**
 * Registered in every Flutter engine (UI and background), so a lock-screen
 * notification action handled while the app is closed can still redraw the
 * home-screen widgets. The widgets themselves live in the app module and
 * listen for [ACTION_REFRESH], scoped to this package.
 */
class TawabtiWidgetsPlugin : FlutterPlugin {
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context: Context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "app.tawabti/widgets").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "refresh" -> {
                        context.sendBroadcast(
                            Intent(ACTION_REFRESH).setPackage(context.packageName),
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    companion object {
        const val ACTION_REFRESH = "app.tawabti.WIDGETS_REFRESH"
    }
}
