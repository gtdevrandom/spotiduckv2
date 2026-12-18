package com.spotiduck.app

import android.app.Activity
import android.Manifest
import android.content.pm.PackageManager
import com.ryanheise.audioservice.AudioServiceActivity
import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class MainActivity : AudioServiceActivity() {
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingExportJson: String? = null
    private var pendingImportResult: MethodChannel.Result? = null
    private var pendingNotificationResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.spotiduck.app/settings"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openBatteryOptimization" -> {
                    try {
                        val manager = getSystemService(POWER_SERVICE) as android.os.PowerManager
                        if (manager.isIgnoringBatteryOptimizations(packageName)) {
                            startActivity(Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                        } else {
                            startActivity(
                                Intent(
                                    android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    Uri.parse("package:$packageName")
                                )
                            )
                        }
                        result.success(true)
                    } catch (error: android.content.ActivityNotFoundException) {
                        result.error("settings_unavailable", error.message, null)
                    }
                }
                "requestNotifications" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        result.success(true)
                    } else if (pendingNotificationResult != null) {
                        result.error("permission_in_progress", "Notification permission is already being requested", null)
                    } else {
                        pendingNotificationResult = result
                        requestPermissions(
                            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                            NOTIFICATION_REQUEST_CODE
                        )
                    }
                }
                "exportBackup" -> {
                    if (pendingExportResult != null) {
                        result.error("export_in_progress", "An export is already in progress", null)
                        return@setMethodCallHandler
                    }
                    val json = call.argument<String>("json")
                    if (json == null) {
                        result.error("invalid_backup", "Missing JSON backup content", null)
                        return@setMethodCallHandler
                    }
                    pendingExportResult = result
                    pendingExportJson = json
                    try {
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, "spotiduck-backup.json")
                        }
                        startActivityForResult(intent, EXPORT_REQUEST_CODE)
                    } catch (error: android.content.ActivityNotFoundException) {
                        pendingExportResult = null
                        pendingExportJson = null
                        result.error("export_unavailable", error.message, null)
                    }
                }
                "importBackup" -> {
                    if (pendingImportResult != null) {
                        result.error("import_in_progress", "An import is already in progress", null)
                        return@setMethodCallHandler
                    }
                    pendingImportResult = result
                    try {
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                        }
                        startActivityForResult(intent, IMPORT_REQUEST_CODE)
                    } catch (error: android.content.ActivityNotFoundException) {
                        pendingImportResult = null
                        result.error("import_unavailable", error.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    @Deprecated("Deprecated in Android")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != NOTIFICATION_REQUEST_CODE) return
        val result = pendingNotificationResult ?: return
        pendingNotificationResult = null
        result.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
    }

    @Deprecated("Deprecated in Android")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == IMPORT_REQUEST_CODE) {
            val result = pendingImportResult ?: return
            pendingImportResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                result.success(null)
                return
            }
            try {
                val input = contentResolver.openInputStream(data.data!!)
                    ?: throw IOException("Could not open the selected backup")
                input.use { stream ->
                    result.success(stream.bufferedReader().use { it.readText() })
                }
            } catch (error: IOException) {
                result.error("import_failed", error.message, null)
            }
            return
        }
        if (requestCode != EXPORT_REQUEST_CODE) return

        val result = pendingExportResult ?: return
        val json = pendingExportJson
        pendingExportResult = null
        pendingExportJson = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(false)
            return
        }

        try {
            val output = contentResolver.openOutputStream(data.data!!)
                ?: throw IOException("Could not open the selected destination")
            output.use { it.write((json ?: "").toByteArray(Charsets.UTF_8)) }
            result.success(true)
        } catch (error: IOException) {
            result.error("export_failed", error.message, null)
        }
    }

    companion object {
        private const val EXPORT_REQUEST_CODE = 7402
        private const val NOTIFICATION_REQUEST_CODE = 7403
        private const val IMPORT_REQUEST_CODE = 7404
    }
}
