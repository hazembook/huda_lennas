package com.huda.huda_reader

import android.media.MediaMetadataRetriever
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        installCrashHandler()
        val keepNotificationIcon = R.drawable.ic_notification
    }

    private fun installCrashHandler() {
        if (crashHandlerInstalled) return
        crashHandlerInstalled = true
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        val crashFile = File(filesDir, "last_crash.txt")
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            try {
                val text = "Thread: ${thread.name}\n${Log.getStackTraceString(throwable)}"
                crashFile.writeText(text)
            } catch (_: Exception) {
            }
            previous?.uncaughtException(thread, throwable)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val crashFile = File(filesDir, "last_crash.txt")
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.huda.reader/media")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDurationMs" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val retriever = MediaMetadataRetriever()
                            val durationMs = try {
                                retriever.setDataSource(path)
                                retriever.extractMetadata(
                                    MediaMetadataRetriever.METADATA_KEY_DURATION
                                )?.toLongOrNull()
                            } catch (_: Exception) {
                                null
                            } finally {
                                try {
                                    retriever.release()
                                } catch (_: Exception) {
                                }
                            }
                            mainHandler.post { result.success(durationMs) }
                        }
                    }
                    "saveCrash" -> {
                        val text = call.argument<String>("text")
                        if (!text.isNullOrEmpty()) {
                            try {
                                crashFile.writeText(text)
                            } catch (_: Exception) {
                            }
                        }
                        result.success(null)
                    }
                    "getLastCrash" -> {
                        val text = try {
                            if (crashFile.exists()) crashFile.readText() else null
                        } catch (_: Exception) {
                            null
                        }
                        result.success(text)
                    }
                    "clearLastCrash" -> {
                        try {
                            if (crashFile.exists()) crashFile.delete()
                        } catch (_: Exception) {
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }

    companion object {
        @Volatile
        private var crashHandlerInstalled = false
    }
}
