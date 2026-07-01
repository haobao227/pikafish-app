package com.pikafish.analysis

import android.content.ContentValues
import android.os.Build
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pikafish/runtime")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "nativeLibraryDir" -> result.success(applicationInfo.nativeLibraryDir)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pikafish/media_store")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveGifToGallery" -> saveGifToGallery(
                        call.argument<String>("path"),
                        call.argument<String>("displayName"),
                        result
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun saveGifToGallery(path: String?, displayName: String?, result: MethodChannel.Result) {
        if (path.isNullOrBlank()) {
            result.error("invalid_path", "GIF path is empty.", null)
            return
        }
        val source = File(path)
        if (!source.exists()) {
            result.error("missing_file", "GIF file does not exist.", null)
            return
        }
        val name = displayName?.takeIf { it.isNotBlank() } ?: source.name
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, "image/gif")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.MediaColumns.RELATIVE_PATH, "Pictures/Pikafish")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val resolver = contentResolver
        val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
        if (uri == null) {
            result.error("insert_failed", "Unable to create gallery item.", null)
            return
        }

        try {
            resolver.openOutputStream(uri)?.use { output ->
                source.inputStream().use { input ->
                    input.copyTo(output)
                }
            } ?: run {
                result.error("open_failed", "Unable to open gallery output stream.", null)
                return
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val readyValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                resolver.update(uri, readyValues, null, null)
            }
            result.success(uri.toString())
        } catch (error: Exception) {
            result.error("write_failed", error.message, null)
        }
    }
}
