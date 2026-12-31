package com.progrunning.boardgamescompanion

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.belhassen.boardgamescompanion/notifications",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openSettings" -> {
                    openNotificationSettings()
                    result.success(null)
                }
                "isDelayed" -> result.success(isBatteryOptimized())
                "preventDelays" -> {
                    askToIgnoreBatteryOptimizations()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        val updates = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tndice/updates")
        UpdateReceiver.onFailed = { isCancelled ->
            runOnUiThread { updates.invokeMethod("failed", isCancelled) }
        }
        updates.setMethodCallHandler { call, result ->
            when (call.method) {
                "install" -> {
                    val file = File(call.arguments as String)
                    thread {
                        try {
                            UpdateReceiver.install(applicationContext, file)
                            runOnUiThread { result.success(null) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("install", e.message, null) }
                        }
                    }
                }
                "open" -> {
                    try {
                        openUpdate(File(call.arguments as String))
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("open", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tndice/screen")
            .setMethodCallHandler { call, result ->
                if (call.method == "keepOn") {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onResume() {
        super.onResume()
        val installedAt = packageManager.getPackageInfo(packageName, 0).lastUpdateTime
        if (startedFrom == 0L) {
            startedFrom = installedAt
        } else if (installedAt != startedFrom) {
            // Some phones keep the old version running after an update
            packageManager.getLaunchIntentForPackage(packageName)?.component?.let {
                startActivity(Intent.makeRestartActivityTask(it))
            }
            Runtime.getRuntime().exit(0)
        }
    }

    /** Whichever app the user has chosen for this takes over. Only when the direct way fails. */
    private fun openUpdate(file: File) {
        val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
        )
    }

    private fun isBatteryOptimized(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
            !(getSystemService(Context.POWER_SERVICE) as PowerManager)
                .isIgnoringBatteryOptimizations(packageName)

    private fun askToIgnoreBatteryOptimizations() {
        if (!isBatteryOptimized()) {
            return
        }
        try {
            startActivity(
                Intent(
                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                    Uri.fromParts("package", packageName, null),
                ),
            )
        } catch (e: ActivityNotFoundException) {
            // Some phones have left this question out
            startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", packageName, null),
                ),
            )
        }
    }

    private fun openNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            )
        }
        startActivity(intent)
    }

    private companion object {
        /** When the version that is running was installed. */
        var startedFrom = 0L
    }
}
