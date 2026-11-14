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
    private var pendingTreeKey: String? = null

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
                crashFile.writeText(
                    "Thread: ${thread.name}\n${Log.getStackTraceString(throwable)}"
                )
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

                    "pickSafFolder" -> {
                        if (pendingTreeResult != null) {
                            result.error("BUSY", "Folder picker already open", null)
                            return@setMethodCallHandler
                        }
                        val key = keyForKind(call.argument<String>("kind"))
                        pendingTreeResult = result
                        pendingTreeKey = key
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                            )
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val current = savedTreeUri(key)
                                if (current != null) {
                                    putExtra(DocumentsContract.EXTRA_INITIAL_URI, current)
                                }
                            }
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQUEST_OPEN_TREE)
                    }

                    "getSafFolder" -> {
                        val key = keyForKind(call.argument<String>("kind"))
                        val uri = savedTreeUri(key)
                        result.success(uri?.let { treeInfoMap(it) })
                    }

                    "clearSafFolder" -> {
                        val key = keyForKind(call.argument<String>("kind"))
                        val uri = savedTreeUri(key)
                        if (uri != null) {
                            val otherKey =
                                if (key == KEY_AUDIO_TREE) KEY_NOTES_TREE else KEY_AUDIO_TREE
                            if (savedTreeUri(otherKey) != uri) {
                                try {
                                    contentResolver.releasePersistableUriPermission(
                                        uri,
                                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                            Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                                    )
                                } catch (_: Exception) {
                                }
                            }
                        }
                        getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
                            .edit()
                            .remove(key)
                            .apply()
                        result.success(null)
                    }

                    "listAudioFolderFiles" -> {
                        val uri = savedTreeUri(KEY_AUDIO_TREE)
                        if (uri == null) {
                            result.success(emptyList<Map<String, String>>())
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val files = listTreeFiles(uri)
                            mainHandler.post { result.success(files) }
                        }
                    }

                    "writeSafFile" -> {
                        val fileName = call.argument<String>("fileName")
                        val mimeType = call.argument<String>("mimeType") ?: "text/plain"
                        val content = call.argument<String>("content") ?: ""
                        val treeUri = savedTreeUri(KEY_NOTES_TREE)
                        if (treeUri == null || fileName.isNullOrEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val ok = writeTreeFile(treeUri, fileName, mimeType, content)
                            mainHandler.post { result.success(ok) }
                        }
                    }

                    "readSafFile" -> {
                        val fileName = call.argument<String>("fileName")
                        val treeUri = savedTreeUri(KEY_NOTES_TREE)
                        if (treeUri == null || fileName.isNullOrEmpty()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val text = readTreeFile(treeUri, fileName)
                            mainHandler.post { result.success(text) }
                        }
                    }

                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val subject = call.argument<String>("subject")
                        try {
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                                if (!subject.isNullOrEmpty()) {
                                    putExtra(Intent.EXTRA_SUBJECT, subject)
                                }
                            }
                            startActivity(Intent.createChooser(intent, subject))
                        } catch (_: Exception) {
                        }
                        result.success(null)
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
            val key = pendingTreeKey ?: KEY_AUDIO_TREE
            pendingTreeResult = null
            pendingTreeKey = null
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
                .putString(key, treeUri.toString())
                .apply()
            pending?.success(treeInfoMap(treeUri))
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun keyForKind(kind: String?): String =
        if (kind == "notes") KEY_NOTES_TREE else KEY_AUDIO_TREE

    private fun savedTreeUri(key: String): Uri? {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        val raw = prefs.getString(key, null) ?: return null
        val uri = Uri.parse(raw)
        val stillGranted = contentResolver.persistedUriPermissions.any {
            it.uri == uri && it.isReadPermission
        }
        if (!stillGranted) {
            prefs.edit().remove(key).apply()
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

    private fun findChildDocumentUri(treeUri: Uri, displayName: String): Uri? {
        val rootId = DocumentsContract.getTreeDocumentId(treeUri)
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, rootId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
        )
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            while (cursor.moveToNext()) {
                val docId = cursor.getString(0) ?: continue
                val name = cursor.getString(1) ?: continue
                if (name == displayName) {
                    return DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                }
            }
        }
        return null
    }

    private fun writeTreeFile(
        treeUri: Uri,
        displayName: String,
        mimeType: String,
        content: String,
    ): Boolean {
        return try {
            val existing = findChildDocumentUri(treeUri, displayName)
            val targetUri = existing ?: DocumentsContract.createDocument(
                contentResolver,
                DocumentsContract.buildDocumentUriUsingTree(
                    treeUri,
                    DocumentsContract.getTreeDocumentId(treeUri),
                ),
                mimeType,
                displayName,
            ) ?: return false

            val out = try {
                contentResolver.openOutputStream(targetUri, "wt")
            } catch (_: Exception) {
                contentResolver.openOutputStream(targetUri, "rwt")
            } ?: return false

            out.use { stream ->
                stream.write(content.toByteArray(Charsets.UTF_8))
                stream.flush()
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun readTreeFile(treeUri: Uri, displayName: String): String? {
        return try {
            val docUri = findChildDocumentUri(treeUri, displayName) ?: return null
            contentResolver.openInputStream(docUri)?.bufferedReader(Charsets.UTF_8)?.use {
                it.readText()
            }
        } catch (_: Exception) {
            null
        }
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
        private const val KEY_AUDIO_TREE = "audio_tree_uri"
        private const val KEY_NOTES_TREE = "notes_tree_uri"

        @Volatile
        private var crashHandlerInstalled = false
    }
}
