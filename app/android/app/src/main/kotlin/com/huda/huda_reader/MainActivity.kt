package com.huda.huda_reader

import android.app.Activity
import android.content.Intent
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.ArrayDeque
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingTreeResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        @Suppress("UNUSED_VARIABLE")
        val keepNotificationIcon = R.drawable.ic_notification
        installCrashHandler()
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
                                if (path.startsWith("content://")) {
                                    retriever.setDataSource(this@MainActivity, Uri.parse(path))
                                } else {
                                    retriever.setDataSource(path)
                                }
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

                    "pickAudioFolder" -> {
                        if (pendingTreeResult != null) {
                            result.error("BUSY", "Folder picker already open", null)
                            return@setMethodCallHandler
                        }
                        pendingTreeResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                            )
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val current = savedTreeUri()
                                if (current != null) {
                                    putExtra(DocumentsContract.EXTRA_INITIAL_URI, current)
                                }
                            }
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQUEST_OPEN_TREE)
                    }

                    "getAudioFolder" -> {
                        val uri = savedTreeUri()
                        result.success(uri?.let { treeInfoMap(it) })
                    }

                    "clearAudioFolder" -> {
                        val uri = savedTreeUri()
                        if (uri != null) {
                            try {
                                contentResolver.releasePersistableUriPermission(
                                    uri,
                                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                        Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                                )
                            } catch (_: Exception) {
                            }
                        }
                        getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
                            .edit()
                            .remove(KEY_TREE_URI)
                            .apply()
                        result.success(null)
                    }

                    "listAudioFolderFiles" -> {
                        val uri = savedTreeUri()
                        if (uri == null) {
                            result.success(emptyList<Map<String, String>>())
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val files = listTreeFiles(uri)
                            mainHandler.post { result.success(files) }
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

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQUEST_OPEN_TREE) {
            val pending = pendingTreeResult
            pendingTreeResult = null
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                pending?.success(null)
                return
            }
            val treeUri = data.data!!
            val flags = Intent.FLAG_GRANT_READ_URI_PERMISSION or
                Intent.FLAG_GRANT_WRITE_URI_PERMISSION
            try {
                contentResolver.takePersistableUriPermission(treeUri, flags)
            } catch (_: SecurityException) {
                try {
                    contentResolver.takePersistableUriPermission(
                        treeUri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION
                    )
                } catch (_: SecurityException) {
                }
            }
            getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
                .edit()
                .putString(KEY_TREE_URI, treeUri.toString())
                .apply()
            pending?.success(treeInfoMap(treeUri))
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun savedTreeUri(): Uri? {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        val raw = prefs.getString(KEY_TREE_URI, null) ?: return null
        val uri = Uri.parse(raw)
        val stillGranted = contentResolver.persistedUriPermissions.any {
            it.uri == uri && it.isReadPermission
        }
        if (!stillGranted) {
            prefs.edit().remove(KEY_TREE_URI).apply()
            return null
        }
        return uri
    }

    private fun treeInfoMap(treeUri: Uri): Map<String, String> = mapOf(
        "uri" to treeUri.toString(),
        "displayPath" to formatTreePath(treeUri),
    )

    private fun formatTreePath(treeUri: Uri): String {
        val docId = try {
            DocumentsContract.getTreeDocumentId(treeUri)
        } catch (_: Exception) {
            return treeUri.lastPathSegment ?: treeUri.toString()
        }
        val parts = docId.split(":", limit = 2)
        if (parts.size == 2) {
            val volume = parts[0]
            val rel = parts[1].trimStart('/')
            if (volume == "primary") {
                return if (rel.isEmpty()) "/storage/emulated/0" else "/storage/emulated/0/$rel"
            }
            return if (rel.isEmpty()) "/storage/$volume" else "/storage/$volume/$rel"
        }
        return docId
    }

    private fun listTreeFiles(treeUri: Uri): List<Map<String, String>> {
        val result = mutableListOf<Map<String, String>>()
        val rootId = try {
            DocumentsContract.getTreeDocumentId(treeUri)
        } catch (_: Exception) {
            return result
        }
        data class Node(val docId: String, val prefix: String, val depth: Int)
        val queue = ArrayDeque<Node>()
        queue.add(Node(rootId, "", 0))

        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )

        while (queue.isNotEmpty()) {
            val node = queue.removeFirst()
            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, node.docId)
            try {
                contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
                    while (cursor.moveToNext()) {
                        val docId = cursor.getString(0) ?: continue
                        val name = cursor.getString(1) ?: continue
                        val mime = cursor.getString(2) ?: ""
                        if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                            if (node.depth < 3 && !name.startsWith(".") && name != "Android") {
                                queue.add(Node(docId, "${node.prefix}$name/", node.depth + 1))
                            }
                        } else {
                            val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                            result.add(
                                mapOf(
                                    "uri" to docUri.toString(),
                                    "name" to name,
                                    "relativePath" to "${node.prefix}$name",
                                )
                            )
                        }
                    }
                }
            } catch (_: Exception) {
            }
        }
        return result
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val REQUEST_OPEN_TREE = 4102
        private const val PREFS_NAME = "huda_saf_prefs"
        private const val KEY_TREE_URI = "audio_tree_uri"

        @Volatile
        private var crashHandlerInstalled = false
    }
}
