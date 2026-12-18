package com.spotiduck.app

import android.app.Activity
import android.Manifest
import android.content.ContentUris
import android.content.pm.PackageManager
import com.ryanheise.audioservice.AudioServiceActivity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    private val mediaExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingExportJson: String? = null
    private var pendingImportResult: MethodChannel.Result? = null
    private var pendingNotificationResult: MethodChannel.Result? = null
    private var pendingAudioPermissionResult: MethodChannel.Result? = null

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
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.spotiduck.app/media"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasAudioPermission" -> result.success(hasAudioPermission())
                "requestAudioPermission" -> {
                    if (hasAudioPermission()) {
                        result.success(true)
                    } else if (pendingAudioPermissionResult != null) {
                        result.error(
                            "permission_in_progress",
                            "Audio library permission is already being requested",
                            null
                        )
                    } else {
                        pendingAudioPermissionResult = result
                        requestPermissions(
                            arrayOf(audioPermission()),
                            AUDIO_PERMISSION_REQUEST_CODE
                        )
                    }
                }
                "queryAudio" -> queryAudio(result)
                "loadArtwork" -> {
                    val artworkUri = call.argument<String>("uri")
                    if (artworkUri == null) {
                        result.error("invalid_artwork_uri", "Missing artwork URI", null)
                        return@setMethodCallHandler
                    }
                    mediaExecutor.execute {
                        try {
                            val input = contentResolver.openInputStream(Uri.parse(artworkUri))
                                ?: throw IOException("Could not open album artwork")
                            val bytes = input.use { it.readBytes() }
                            mainHandler.post { result.success(bytes) }
                        } catch (error: IOException) {
                            mainHandler.post {
                                result.error("artwork_load_failed", error.message, null)
                            }
                        } catch (error: SecurityException) {
                            mainHandler.post {
                                result.error("artwork_load_denied", error.message, null)
                            }
                        }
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
        when (requestCode) {
            NOTIFICATION_REQUEST_CODE -> {
                val result = pendingNotificationResult ?: return
                pendingNotificationResult = null
                result.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            }
            AUDIO_PERMISSION_REQUEST_CODE -> {
                val result = pendingAudioPermissionResult ?: return
                pendingAudioPermissionResult = null
                result.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            }
        }
    }

    override fun onDestroy() {
        mediaExecutor.shutdown()
        super.onDestroy()
    }

    private fun audioPermission(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }

    private fun hasAudioPermission(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(audioPermission()) == PackageManager.PERMISSION_GRANTED

    private fun queryAudio(result: MethodChannel.Result) {
        if (!hasAudioPermission()) {
            result.error(
                "audio_permission_required",
                "Grant access to audio files before scanning the device",
                null
            )
            return
        }

        mediaExecutor.execute {
            try {
                val tracks = queryAudioRows()
                mainHandler.post { result.success(tracks) }
            } catch (error: SecurityException) {
                mainHandler.post {
                    result.error("audio_query_denied", error.message, null)
                }
            } catch (error: IOException) {
                mainHandler.post {
                    result.error("audio_query_failed", error.message, null)
                }
            }
        }
    }

    @Throws(IOException::class, SecurityException::class)
    private fun queryAudioRows(): List<Map<String, Any?>> {
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION
        )
        val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} > ?"

        val cursor = contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            arrayOf("10000"),
            "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"
        ) ?: throw IOException("Android could not query local audio files")

        return cursor.use { audioCursor ->
            val idColumn = audioCursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleColumn = audioCursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistColumn = audioCursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumColumn = audioCursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdColumn = audioCursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val durationColumn = audioCursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val items = mutableListOf<Map<String, Any?>>()

            while (audioCursor.moveToNext()) {
                val id = audioCursor.getLong(idColumn)
                val albumId = audioCursor.getLong(albumIdColumn)
                val contentUri = ContentUris.withAppendedId(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    id
                )
                val artworkUri = if (albumId > 0) {
                    "content://media/external/audio/albumart/$albumId"
                } else {
                    null
                }
                items.add(
                    mapOf(
                        "id" to id.toString(),
                        "title" to audioCursor.getString(titleColumn),
                        "artist" to audioCursor.getString(artistColumn),
                        "album" to audioCursor.getString(albumColumn),
                        "durationMs" to audioCursor.getLong(durationColumn),
                        "uri" to contentUri.toString(),
                        "artUri" to artworkUri
                    )
                )
            }
            items
        }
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
        private const val AUDIO_PERMISSION_REQUEST_CODE = 7405
    }
}
