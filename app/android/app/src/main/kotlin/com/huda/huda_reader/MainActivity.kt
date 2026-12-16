package com.huda.huda_reader

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.Settings
import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.ArrayDeque
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingTreeResult: MethodChannel.Result? = null
    private var installResultReceiver: BroadcastReceiver? = null
    private var mediaChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        @Suppress("UNUSED_VARIABLE")
        val keepNotificationIcon = R.drawable.ic_notification
        installCrashHandler()
        registerInstallResultReceiver()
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
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.huda.reader/media")
        mediaChannel = channel
        channel.setMethodCallHandler { call, result ->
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

                    "configureSafFolder" -> {
                        val useSubdir = call.argument<Boolean>("useSubdir") ?: false
                        val uri = savedTreeUri()
                        if (uri == null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
                            .edit()
                            .putBoolean(KEY_USE_SUBDIR, useSubdir)
                            .apply()
                        ioExecutor.execute {
                            val info = ensureAppStructure(uri, createDirs = true)
                            mainHandler.post { result.success(info) }
                        }
                    }

                    "getSafFolder" -> {
                        val uri = savedTreeUri()
                        if (uri == null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val info = ensureAppStructure(uri, createDirs = false)
                            mainHandler.post { result.success(info) }
                        }
                    }

                    "clearSafFolder" -> {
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
                            .remove(KEY_APP_TREE)
                            .remove(KEY_USE_SUBDIR)
                            .remove(KEY_LEGACY_AUDIO)
                            .remove(KEY_LEGACY_NOTES)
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
                            val rootDocId = resolveAppRootDocId(uri, createIfNeeded = false)
                            val files = listTreeFiles(uri, rootDocId)
                            mainHandler.post { result.success(files) }
                        }
                    }

                    "syncNotesFiles" -> {
                        val jsonContent = call.argument<String>("json") ?: "[]"
                        val rawMd = call.argument<Map<*, *>>("markdownFiles")
                        val mdFiles = mutableMapOf<String, String>()
                        rawMd?.forEach { (k, v) ->
                            if (k is String && v is String) mdFiles[k] = v
                        }
                        val treeUri = savedTreeUri()
                        if (treeUri == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val ok = syncNotesDirectory(treeUri, jsonContent, mdFiles)
                            mainHandler.post { result.success(ok) }
                        }
                    }

                    "readSafFile" -> {
                        val fileName = call.argument<String>("fileName")
                        val treeUri = savedTreeUri()
                        if (treeUri == null || fileName.isNullOrEmpty()) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val text = readNotesFile(treeUri, fileName)
                            mainHandler.post { result.success(text) }
                        }
                    }

                    "saveDownloadToSaf" -> {
                        val surahId = call.argument<String>("surahId")
                        val fileName = call.argument<String>("fileName")
                        val mimeType = call.argument<String>("mimeType") ?: "audio/mpeg"
                        val tempPath = call.argument<String>("tempPath")
                        val treeUri = savedTreeUri()
                        if (treeUri == null ||
                            surahId.isNullOrEmpty() ||
                            fileName.isNullOrEmpty() ||
                            tempPath.isNullOrEmpty()
                        ) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            val savedUri = saveFileToDownloads(
                                treeUri,
                                surahId,
                                fileName,
                                mimeType,
                                File(tempPath),
                            )
                            mainHandler.post { result.success(savedUri) }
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

                    "getInstalledAppInfo" -> {
                        try {
                            val info = packageManager.getPackageInfo(packageName, 0)
                            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                info.longVersionCode
                            } else {
                                @Suppress("DEPRECATION")
                                info.versionCode.toLong()
                            }
                            result.success(
                                mapOf(
                                    "versionCode" to versionCode,
                                    "versionName" to (info.versionName ?: ""),
                                )
                            )
                        } catch (exception: Exception) {
                            result.error("VERSION_FAILED", exception.message, null)
                        }
                    }

                    "getDeviceAbi" -> {
                        result.success(Build.SUPPORTED_ABIS.firstOrNull() ?: Build.CPU_ABI)
                    }

                    "canInstallPackages" -> {
                        result.success(canInstallPackages())
                    }

                    "openInstallPermissionSettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startActivity(
                                    Intent(
                                        Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                        Uri.parse("package:$packageName"),
                                    )
                                )
                            }
                            result.success(null)
                        } catch (exception: Exception) {
                            result.error("SETTINGS_FAILED", exception.message, null)
                        }
                    }

                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.error("BAD_ARGS", "Missing URL", null)
                            return@setMethodCallHandler
                        }
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                            result.success(null)
                        } catch (exception: Exception) {
                            result.error("OPEN_URL_FAILED", exception.message, null)
                        }
                    }

                    "installApk" -> {
                        val path = call.argument<String>("path")
                        val expectedSha256 = call.argument<String>("sha256")
                        if (path.isNullOrEmpty()) {
                            result.error("BAD_ARGS", "Missing APK path", null)
                            return@setMethodCallHandler
                        }
                        if (!canInstallPackages()) {
                            result.error(
                                "PERMISSION_REQUIRED",
                                "Install permission required",
                                null,
                            )
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                installApkFromPath(File(path), expectedSha256)
                                mainHandler.post { result.success(true) }
                            } catch (exception: Exception) {
                                mainHandler.post {
                                    result.error(
                                        "INSTALL_FAILED",
                                        exception.message,
                                        null,
                                    )
                                }
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun canInstallPackages(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            packageManager.canRequestPackageInstalls()

    private fun registerInstallResultReceiver() {
        if (installResultReceiver != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action != ACTION_INSTALL_RESULT) return
                val status = intent.getIntExtra(
                    PackageInstaller.EXTRA_STATUS,
                    PackageInstaller.STATUS_FAILURE,
                )
                val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
                when (status) {
                    PackageInstaller.STATUS_SUCCESS -> {
                        Log.i(TAG, "APK update installed")
                        notifyDartInstallResult(true, status, message)
                    }

                    PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                        val confirmationIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                        } else {
                            @Suppress("DEPRECATION")
                            intent.getParcelableExtra(Intent.EXTRA_INTENT)
                        }
                        if (confirmationIntent == null) {
                            Log.e(TAG, "Installer confirmation intent is missing")
                            notifyDartInstallResult(
                                false,
                                status,
                                "Installer confirmation intent is missing",
                            )
                            return
                        }
                        mainHandler.post {
                            try {
                                confirmationIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(confirmationIntent)
                            } catch (exception: Exception) {
                                Log.e(TAG, "Unable to open installer confirmation", exception)
                                notifyDartInstallResult(
                                    false,
                                    status,
                                    exception.message ?: "Unable to open installer confirmation",
                                )
                            }
                        }
                    }

                    else -> {
                        Log.e(TAG, "APK update failed ($status): $message")
                        notifyDartInstallResult(false, status, message)
                    }
                }
            }
        }
        installResultReceiver = receiver
        val filter = IntentFilter(ACTION_INSTALL_RESULT)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, filter)
        }
    }

    private fun notifyDartInstallResult(success: Boolean, status: Int, message: String?) {
        mainHandler.post {
            mediaChannel?.invokeMethod(
                "updateInstallResult",
                mapOf(
                    "success" to success,
                    "status" to status,
                    "message" to message,
                ),
            )
        }
    }

    private fun installApkFromPath(file: File, expectedSha256: String?) {
        if (!file.isFile || file.length() == 0L) {
            throw IllegalStateException("APK file not found")
        }
        if (!expectedSha256.isNullOrBlank()) {
            val digest = MessageDigest.getInstance("SHA-256")
            file.inputStream().use { input ->
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val read = input.read(buffer)
                    if (read <= 0) break
                    digest.update(buffer, 0, read)
                }
            }
            val actual = digest.digest().joinToString("") { "%02x".format(it) }
            if (!actual.equals(expectedSha256, ignoreCase = true)) {
                throw SecurityException("APK checksum mismatch")
            }
        }

        val installer = packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(
            PackageInstaller.SessionParams.MODE_FULL_INSTALL,
        ).apply {
            setAppPackageName(packageName)
            setSize(file.length())
        }
        val sessionId = installer.createSession(params)
        try {
            val session = installer.openSession(sessionId)
            try {
                session.openWrite("huda-update.apk", 0, file.length()).use { output ->
                    file.inputStream().use { input -> input.copyTo(output) }
                    session.fsync(output)
                }
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        PendingIntent.FLAG_MUTABLE
                    } else {
                        0
                    }
                val pendingIntent = PendingIntent.getBroadcast(
                    this,
                    0,
                    Intent(ACTION_INSTALL_RESULT).setPackage(packageName),
                    flags,
                )
                session.commit(pendingIntent.intentSender)
            } finally {
                session.close()
            }
        } catch (exception: Exception) {
            try {
                installer.abandonSession(sessionId)
            } catch (_: Exception) {
            }
            throw exception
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
                .putString(KEY_APP_TREE, treeUri.toString())
                .putBoolean(KEY_USE_SUBDIR, false)
                .apply()

            ioExecutor.execute {
                val draft = inspectPickedTree(treeUri)
                mainHandler.post { pending?.success(draft) }
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun inspectPickedTree(treeUri: Uri): Map<String, Any> {
        val rootId = DocumentsContract.getTreeDocumentId(treeUri)
        val rel = rootId.substringAfter(':', "").trim('/')
        val lastSeg = rel.substringAfterLast('/', rel).lowercase()

        val alreadyStructured = hasChildDir(treeUri, rootId, DIR_NOTES) ||
            hasChildDir(treeUri, rootId, DIR_LEGACY_BACKUP) ||
            hasChildDir(treeUri, rootId, DIR_DOWNLOADS) ||
            hasChildDir(treeUri, rootId, DIR_LOCAL)
        val nestedDirId = findChildDir(treeUri, rootId, APP_FOLDER_NAME)
        val hasNestedAppDir = nestedDirId != null
        val isAppNamed = lastSeg in setOf("هدى_للناس", "huda", "huda_reader")
        val isGenericRoot = rel.isEmpty() || lastSeg in GENERIC_FOLDERS

        val needsChoice = !alreadyStructured && !hasNestedAppDir && !isAppNamed && !isGenericRoot
        return mapOf(
            "uri" to treeUri.toString(),
            "displayPath" to formatDocIdPath(rootId, treeUri),
            "needsSubdirChoice" to needsChoice,
            "hasNestedAppDir" to (hasNestedAppDir || isGenericRoot),
        )
    }

    private fun savedTreeUri(): Uri? {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        val raw = prefs.getString(KEY_APP_TREE, null)
            ?: prefs.getString(KEY_LEGACY_AUDIO, null)
            ?: prefs.getString(KEY_LEGACY_NOTES, null)
            ?: return null
        val uri = Uri.parse(raw)
        val stillGranted = contentResolver.persistedUriPermissions.any {
            it.uri == uri && it.isReadPermission
        }
        if (!stillGranted) {
            prefs.edit()
                .remove(KEY_APP_TREE)
                .remove(KEY_USE_SUBDIR)
                .remove(KEY_LEGACY_AUDIO)
                .remove(KEY_LEGACY_NOTES)
                .apply()
            return null
        }
        if (prefs.getString(KEY_APP_TREE, null) == null) {
            prefs.edit().putString(KEY_APP_TREE, raw).apply()
        }
        return uri
    }

    private fun ensureAppStructure(treeUri: Uri, createDirs: Boolean): Map<String, String> {
        val rootDocId = resolveAppRootDocId(treeUri, createIfNeeded = createDirs)
        if (createDirs) {
            findOrCreateSubdir(treeUri, rootDocId, DIR_NOTES)
            findOrCreateSubdir(treeUri, rootDocId, DIR_DOWNLOADS)
            findOrCreateSubdir(treeUri, rootDocId, DIR_LOCAL)
        }
        return mapOf(
            "uri" to treeUri.toString(),
            "displayPath" to formatDocIdPath(rootDocId, treeUri),
        )
    }

    private fun resolveAppRootDocId(treeUri: Uri, createIfNeeded: Boolean): String {
        val rootId = DocumentsContract.getTreeDocumentId(treeUri)
        val useSubdir = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getBoolean(KEY_USE_SUBDIR, false)
        if (!useSubdir) return rootId

        val existing = findChildDir(treeUri, rootId, APP_FOLDER_NAME)
        if (existing != null) return existing
        if (!createIfNeeded) return rootId
        return findOrCreateSubdir(treeUri, rootId, APP_FOLDER_NAME) ?: rootId
    }

    private fun hasChildDir(treeUri: Uri, parentDocId: String, name: String): Boolean =
        findChildDir(treeUri, parentDocId, name) != null

    private fun findChildDir(treeUri: Uri, parentDocId: String, name: String): String? {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
        )
        try {
            contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
                while (cursor.moveToNext()) {
                    val docId = cursor.getString(0) ?: continue
                    val disp = cursor.getString(1) ?: continue
                    val mime = cursor.getString(2) ?: ""
                    if (disp == name && mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                        return docId
                    }
                }
            }
        } catch (_: Exception) {
        }
        return null
    }

    private fun findOrCreateSubdir(
        treeUri: Uri,
        parentDocId: String,
        name: String,
    ): String? {
        findChildDir(treeUri, parentDocId, name)?.let { return it }
        return try {
            val parentUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId)
            val created = DocumentsContract.createDocument(
                contentResolver,
                parentUri,
                DocumentsContract.Document.MIME_TYPE_DIR,
                name,
            ) ?: return null
            DocumentsContract.getDocumentId(created)
        } catch (_: Exception) {
            null
        }
    }

    private fun formatDocIdPath(docId: String, fallback: Uri): String {
        val parts = docId.split(":", limit = 2)
        if (parts.size == 2) {
            val volume = parts[0]
            val rel = parts[1].trimStart('/')
            if (volume == "primary") {
                return if (rel.isEmpty()) "/storage/emulated/0" else "/storage/emulated/0/$rel"
            }
            return if (rel.isEmpty()) "/storage/$volume" else "/storage/$volume/$rel"
        }
        return fallback.lastPathSegment ?: fallback.toString()
    }

    private fun findChildDocumentUri(
        treeUri: Uri,
        parentDocId: String,
        displayName: String,
    ): Uri? {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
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

    private fun writeDocText(
        treeUri: Uri,
        parentDocId: String,
        displayName: String,
        mimeType: String,
        content: String,
    ): Boolean {
        val existing = findChildDocumentUri(treeUri, parentDocId, displayName)
        val targetUri = existing ?: DocumentsContract.createDocument(
            contentResolver,
            DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId),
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
        return true
    }

    private fun syncNotesDirectory(
        treeUri: Uri,
        jsonContent: String,
        mdFiles: Map<String, String>,
    ): Boolean {
        return try {
            val appRoot = resolveAppRootDocId(treeUri, createIfNeeded = true)
            val notesDirId = findOrCreateSubdir(treeUri, appRoot, DIR_NOTES) ?: return false

            val jsonOk = writeDocText(
                treeUri,
                notesDirId,
                "annotations.json",
                "application/json",
                jsonContent,
            )

            for ((fileName, body) in mdFiles) {
                writeDocText(treeUri, notesDirId, fileName, "text/markdown", body)
            }

            // Delete stale per-surah .md files when all notes for a surah were removed.
            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, notesDirId)
            val projection = arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            )
            contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
                while (cursor.moveToNext()) {
                    val docId = cursor.getString(0) ?: continue
                    val name = cursor.getString(1) ?: continue
                    if (SURAH_MD_REGEX.matches(name) && !mdFiles.containsKey(name)) {
                        val staleUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                        try {
                            DocumentsContract.deleteDocument(contentResolver, staleUri)
                        } catch (_: Exception) {
                        }
                    }
                }
            }
            jsonOk
        } catch (_: Exception) {
            false
        }
    }

    private fun readNotesFile(treeUri: Uri, displayName: String): String? {
        return try {
            val appRoot = resolveAppRootDocId(treeUri, createIfNeeded = false)
            val notesDirId = findChildDir(treeUri, appRoot, DIR_NOTES)
            val legacyDirId = findChildDir(treeUri, appRoot, DIR_LEGACY_BACKUP)
            val docUri = (notesDirId?.let { findChildDocumentUri(treeUri, it, displayName) })
                ?: (legacyDirId?.let { findChildDocumentUri(treeUri, it, displayName) })
                ?: findChildDocumentUri(treeUri, appRoot, displayName)
                ?: return null
            contentResolver.openInputStream(docUri)?.bufferedReader(Charsets.UTF_8)?.use {
                it.readText()
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun saveFileToDownloads(
        treeUri: Uri,
        surahId: String,
        fileName: String,
        mimeType: String,
        tempFile: File,
    ): String? {
        return try {
            val appRoot = resolveAppRootDocId(treeUri, createIfNeeded = true)
            val downloadsId = findOrCreateSubdir(treeUri, appRoot, DIR_DOWNLOADS) ?: return null
            val surahDirId = findOrCreateSubdir(treeUri, downloadsId, surahId) ?: return null
            val baseStem = fileName.substringBeforeLast('.')

            val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, surahDirId)
            val projection = arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            )
            contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
                while (cursor.moveToNext()) {
                    val docId = cursor.getString(0) ?: continue
                    val name = cursor.getString(1) ?: continue
                    if (name.substringBeforeLast('.') == baseStem && name != fileName) {
                        val oldUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                        try {
                            DocumentsContract.deleteDocument(contentResolver, oldUri)
                        } catch (_: Exception) {
                        }
                    }
                }
            }

            val existing = findChildDocumentUri(treeUri, surahDirId, fileName)
            val targetUri = existing ?: DocumentsContract.createDocument(
                contentResolver,
                DocumentsContract.buildDocumentUriUsingTree(treeUri, surahDirId),
                mimeType,
                fileName,
            ) ?: return null

            val out = try {
                contentResolver.openOutputStream(targetUri, "wt")
            } catch (_: Exception) {
                contentResolver.openOutputStream(targetUri, "rwt")
            } ?: return null

            out.use { output ->
                tempFile.inputStream().use { input ->
                    input.copyTo(output)
                }
                output.flush()
            }
            targetUri.toString()
        } catch (_: Exception) {
            null
        }
    }

    private fun listTreeFiles(treeUri: Uri, rootId: String): List<Map<String, String>> {
        val result = mutableListOf<Map<String, String>>()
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
                            if (node.depth < 4 &&
                                !name.startsWith(".") &&
                                name != "Android" &&
                                name != DIR_NOTES &&
                                name != DIR_LEGACY_BACKUP
                            ) {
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
        mediaChannel = null
        installResultReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (_: Exception) {
            }
        }
        installResultReceiver = null
        ioExecutor.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val TAG = "HudaReader"
        private const val ACTION_INSTALL_RESULT = "com.huda.reader.INSTALL_RESULT"
        private const val REQUEST_OPEN_TREE = 4102
        private const val PREFS_NAME = "huda_saf_prefs"
        private const val KEY_APP_TREE = "app_tree_uri"
        private const val KEY_USE_SUBDIR = "use_app_subdir"
        private const val KEY_LEGACY_AUDIO = "audio_tree_uri"
        private const val KEY_LEGACY_NOTES = "notes_tree_uri"

        private const val APP_FOLDER_NAME = "هدى_للناس"
        private const val DIR_NOTES = "notes"
        private const val DIR_LEGACY_BACKUP = "autobackup"
        private const val DIR_DOWNLOADS = "downloads"
        private const val DIR_LOCAL = "local"

        private val SURAH_MD_REGEX = Regex("^\\d+-[a-z0-9-]+\\.md$")
        private val GENERIC_FOLDERS = setOf(
            "download",
            "downloads",
            "documents",
            "music",
            "audio",
            "audiobooks",
        )

        @Volatile
        private var crashHandlerInstalled = false
    }
}
