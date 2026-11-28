package app.tawabti.widgets

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

/**
 * Registered in every Flutter engine (UI and background), so a lock-screen
 * notification action handled while the app is closed can still redraw the
 * home-screen widgets. The widgets themselves live in the app module and
 * listen for [ACTION_REFRESH], scoped to this package.
 *
 * It also lets the app put a widget on the home screen itself
 * (requestPinAppWidget), which is far easier than finding it in a launcher's
 * widget picker, and reports how many copies are placed so the app can tell
 * whether that worked: some launchers accept the request but never call
 * back, or ignore it entirely.
 */
class TawabtiWidgetsPlugin : FlutterPlugin {
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context: Context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "app.tawabti/widgets").apply {
            setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "refresh" -> {
                            context.sendBroadcast(
                                Intent(ACTION_REFRESH).setPackage(context.packageName),
                            )
                            result.success(null)
                        }
                        "device" -> result.success(
                            mapOf(
                                "manufacturer" to Build.MANUFACTURER.lowercase(),
                                "brand" to Build.BRAND.lowercase(),
                                "sdk" to Build.VERSION.SDK_INT,
                                "pinSupported" to pinSupported(context),
                            ),
                        )
                        "info" -> {
                            val provider = provider(context, call.argument<String>("name"))
                            result.success(
                                provider?.let {
                                    mapOf(
                                        // The name the launcher's picker shows, in the
                                        // phone's language (not necessarily the app's).
                                        "label" to it.loadLabel(context.packageManager),
                                        "placed" to placed(context, it),
                                    )
                                },
                            )
                        }
                        "pin" -> {
                            val provider = provider(context, call.argument<String>("name"))
                            result.success(
                                provider != null && pinSupported(context) &&
                                    AppWidgetManager.getInstance(context)
                                        .requestPinAppWidget(provider.provider, null, null),
                            )
                        }
                        "openAppSettings" -> {
                            context.startActivity(
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                    .setData(Uri.fromParts("package", context.packageName, null))
                                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                            )
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("widgets_unavailable", error.message, null)
                }
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun pinSupported(context: Context): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            AppWidgetManager.getInstance(context).isRequestPinAppWidgetSupported

    /** Finds this app's widget whose class is named [name] (e.g. "TasbihWidget"). */
    private fun provider(context: Context, name: String?): AppWidgetProviderInfo? {
        if (name.isNullOrEmpty()) return null
        val manager = AppWidgetManager.getInstance(context)
        val providers = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.getInstalledProvidersForPackage(context.packageName, null)
        } else {
            manager.installedProviders.filter { it.provider.packageName == context.packageName }
        }
        return providers.firstOrNull { it.provider.className.endsWith(".$name") }
    }

    private fun placed(context: Context, info: AppWidgetProviderInfo): Int =
        AppWidgetManager.getInstance(context).getAppWidgetIds(info.provider).size

    companion object {
        const val ACTION_REFRESH = "app.tawabti.WIDGETS_REFRESH"
    }
}
