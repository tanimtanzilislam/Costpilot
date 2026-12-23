package com.costpilot.cost_pilot

import android.content.Intent
import android.content.ActivityNotFoundException
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.costpilot/bkash_launcher",
        ).setMethodCallHandler { call, result ->
            if (call.method != "open") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val bkashPackage = "com.bKash.customerapp"
            val launchIntent = packageManager.getLaunchIntentForPackage(bkashPackage)
            if (launchIntent != null) {
                if (startActivityIfAvailable(launchIntent)) {
                    result.success("app")
                } else {
                    result.error(
                        "bkash_launch_failed",
                        "Android could not open the installed bKash app.",
                        null,
                    )
                }
                return@setMethodCallHandler
            }

            val storeIntent = Intent(
                Intent.ACTION_VIEW,
                Uri.parse("market://details?id=$bkashPackage"),
            )
            val webStoreIntent = Intent(
                Intent.ACTION_VIEW,
                Uri.parse("https://play.google.com/store/apps/details?id=$bkashPackage"),
            )
            if (startActivityIfAvailable(storeIntent) ||
                startActivityIfAvailable(webStoreIntent)
            ) {
                result.success("store")
            } else {
                result.error(
                    "bkash_store_unavailable",
                    "Android could not open Google Play for bKash.",
                    null,
                )
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.costpilot/app_update_installer",
        ).setMethodCallHandler { call, result ->
            if (call.method != "installApk") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val requestedPath = call.argument<String>("path")
            if (requestedPath == null) {
                result.error("invalid_path", "APK path is missing.", null)
                return@setMethodCallHandler
            }

            try {
                val updatesDirectory = File(cacheDir, "updates").canonicalFile
                val apkFile = File(requestedPath).canonicalFile
                if (!apkFile.path.startsWith(updatesDirectory.path + File.separator) ||
                    !apkFile.isFile || apkFile.length() == 0L
                ) {
                    result.error("invalid_apk", "The downloaded APK is unavailable.", null)
                    return@setMethodCallHandler
                }

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                    !packageManager.canRequestPackageInstalls()
                ) {
                    startActivity(
                        Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName"),
                        ),
                    )
                    result.success(false)
                    return@setMethodCallHandler
                }

                val apkUri = FileProvider.getUriForFile(
                    this,
                    "$packageName.fileprovider",
                    apkFile,
                )
                val installIntent = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(apkUri, "application/vnd.android.package-archive")
                    addFlags(
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_ACTIVITY_NEW_TASK,
                    )
                }
                startActivity(installIntent)
                result.success(true)
            } catch (error: Exception) {
                result.error(
                    "install_failed",
                    error.message ?: "Android could not open the package installer.",
                    null,
                )
            }
        }
    }

    private fun startActivityIfAvailable(intent: Intent): Boolean {
        return try {
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }
}
