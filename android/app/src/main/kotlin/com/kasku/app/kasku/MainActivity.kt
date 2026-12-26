package com.kasku.app.kasku

import android.Manifest
import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channel = "com.kasku.app/settings"
    private val restoreRequestCode = 9042
    private var pendingRestoreResult: MethodChannel.Result? = null
    private var pendingRestoreTargetPath: String? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openVoiceSettings" -> {
                        openVoiceSettings()
                        result.success(null)
                    }
                    "checkIndonesianVoiceSupport" -> {
                        checkIndonesianVoiceSupport(result)
                    }
                    "downloadIndonesianVoiceModel" -> {
                        downloadIndonesianVoiceModel(result)
                    }
                    "shareCsvFile" -> {
                        val fileName = call.argument<String>("fileName") ?: "laporan_kasku.csv"
                        val content = call.argument<String>("content") ?: ""
                        val title = call.argument<String>("title") ?: "Bagikan Laporan Kasku"
                        shareCsvFile(fileName, content, title, result)
                    }
                    "backupDatabase" -> {
                        val dbPath = call.argument<String>("dbPath") ?: ""
                        val backupName = call.argument<String>("fileName") ?: "kasku_backup.db"
                        backupDatabase(dbPath, backupName, result)
                    }
                    "restoreDatabase" -> {
                        val dbPath = call.argument<String>("dbPath") ?: ""
                        startRestoreDatabase(dbPath, result)
                    }
                    "scheduleDailyReminder" -> {
                        val hour = call.argument<Int>("hour") ?: 20
                        val minute = call.argument<Int>("minute") ?: 0
                        DailyReminderReceiver.scheduleNext(this, hour, minute)
                        result.success(true)
                    }
                    "cancelDailyReminder" -> {
                        DailyReminderReceiver.cancel(this)
                        result.success(true)
                    }
                    "speakText" -> {
                        val text = call.argument<String>("text") ?: ""
                        speakText(text, result)
                    }
                    "stopSpeaking" -> {
                        tts?.stop()
                        result.success(true)
                    }
                    "generatePdfReport" -> {
                        handleGeneratePdf(call, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isIndonesianTag(tag: String): Boolean {
        val lower = tag.lowercase()
        return lower == "id-id" ||
            lower == "id_id" ||
            lower == "in-id" ||
            lower == "in_id" ||
            lower.startsWith("id-") ||
            lower.startsWith("id_") ||
            lower.startsWith("in-") ||
            lower.startsWith("in_")
    }

    private fun checkIndonesianVoiceSupport(result: MethodChannel.Result) {
        val isAvailable = SpeechRecognizer.isRecognitionAvailable(this)
        if (!isAvailable) {
            result.success(
                mapOf(
                    "isAvailable" to false,
                    "isOnDeviceApiSupported" to false,
                    "isIndonesianInstalled" to false,
                    "isIndonesianSupported" to false,
                    "isIndonesianPending" to false,
                    "installedLocales" to emptyList<String>(),
                    "supportedLocales" to emptyList<String>(),
                    "message" to "Layanan Speech Recognition tidak tersedia di perangkat ini."
                )
            )
            return
        }

        val hasPermission = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            hasPermission &&
            SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
        ) {
            var responded = false
            val recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)

            try {
                recognizer.checkRecognitionSupport(
                    intent,
                    Executors.newSingleThreadExecutor(),
                    object : RecognitionSupportCallback {
                        override fun onSupportResult(support: RecognitionSupport) {
                            if (responded) return
                            responded = true
                            val installed = support.installedOnDeviceLanguages
                            val supported = support.supportedOnDeviceLanguages
                            val pending = support.pendingOnDeviceLanguages

                            val isInstalled = installed.any { isIndonesianTag(it) }
                            val isPending = pending.any { isIndonesianTag(it) }
                            val isSupported = supported.any { isIndonesianTag(it) } || isInstalled

                            val message = when {
                                isInstalled ->
                                    "Paket suara offline Bahasa Indonesia (id-ID) sudah terpasang."
                                isPending ->
                                    "Paket suara offline Bahasa Indonesia (id-ID) sedang diunduh."
                                isSupported ->
                                    "Bahasa Indonesia (id-ID) tersedia untuk diunduh dan dipasang."
                                else ->
                                    "Paket offline Bahasa Indonesia (id-ID) tidak tersedia di engine perangkat. Anda masih bisa menggunakan mode online atau mode ketik."
                            }

                            runOnUiThread {
                                recognizer.destroy()
                                result.success(
                                    mapOf(
                                        "isAvailable" to true,
                                        "isOnDeviceApiSupported" to true,
                                        "isIndonesianInstalled" to isInstalled,
                                        "isIndonesianSupported" to isSupported,
                                        "isIndonesianPending" to isPending,
                                        "installedLocales" to installed,
                                        "supportedLocales" to supported,
                                        "message" to message
                                    )
                                )
                            }
                        }

                        override fun onError(error: Int) {
                            if (responded) return
                            responded = true
                            runOnUiThread {
                                recognizer.destroy()
                                result.success(
                                    mapOf(
                                        "isAvailable" to true,
                                        "isOnDeviceApiSupported" to false,
                                        "isIndonesianInstalled" to false,
                                        "isIndonesianSupported" to false,
                                        "isIndonesianPending" to false,
                                        "installedLocales" to emptyList<String>(),
                                        "supportedLocales" to emptyList<String>(),
                                        "message" to "Tidak dapat memeriksa paket offline secara otomatis. Anda dapat mengecek di Pengaturan Suara HP."
                                    )
                                )
                            }
                        }
                    }
                )
            } catch (e: Exception) {
                if (!responded) {
                    responded = true
                    recognizer.destroy()
                    result.success(
                        mapOf(
                            "isAvailable" to true,
                            "isOnDeviceApiSupported" to false,
                            "isIndonesianInstalled" to false,
                            "isIndonesianSupported" to false,
                            "isIndonesianPending" to false,
                            "installedLocales" to emptyList<String>(),
                            "supportedLocales" to emptyList<String>(),
                            "message" to "Tidak dapat memeriksa paket offline (${e.localizedMessage ?: "error"})."
                        )
                    )
                }
            }
        } else {
            val msg = if (!hasPermission) {
                "Izin mikrofon diperlukan untuk mengecek status paket bahasa offline."
            } else {
                "Pengecekan paket offline otomatis hanya tersedia di Android 13+. Anda tetap bisa mengatur Bahasa Indonesia di Pengaturan Suara HP."
            }
            result.success(
                mapOf(
                    "isAvailable" to true,
                    "isOnDeviceApiSupported" to false,
                    "isIndonesianInstalled" to false,
                    "isIndonesianSupported" to false,
                    "isIndonesianPending" to false,
                    "installedLocales" to emptyList<String>(),
                    "supportedLocales" to emptyList<String>(),
                    "message" to msg
                )
            )
        }
    }

    private fun downloadIndonesianVoiceModel(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
        ) {
            try {
                val recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, "id-ID")
                }
                recognizer.triggerModelDownload(intent)
                result.success(true)
                return
            } catch (_: Exception) {
                // Fall back to opening settings
            }
        }
        openVoiceSettings()
        result.success(false)
    }

    private fun shareCsvFile(
        fileName: String,
        content: String,
        title: String,
        result: MethodChannel.Result
    ) {
        try {
            val exportDir = File(cacheDir, "exports")
            if (!exportDir.exists()) {
                exportDir.mkdirs()
            }
            val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val file = File(exportDir, safeName)
            // Write UTF-8 with BOM so Microsoft Excel & Google Sheets open columns cleanly
            val bom = byteArrayOf(0xEF.toByte(), 0xBB.toByte(), 0xBF.toByte())
            file.writeBytes(bom + content.toByteArray(Charsets.UTF_8))

            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )

            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "text/csv"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, title)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val chooser = Intent.createChooser(shareIntent, title).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(chooser)
            result.success(file.absolutePath)
        } catch (e: Exception) {
            result.error("SHARE_ERROR", e.localizedMessage ?: "Gagal membagikan file CSV", null)
        }
    }

    private fun backupDatabase(
        dbPath: String,
        backupName: String,
        result: MethodChannel.Result
    ) {
        try {
            val srcFile = File(dbPath)
            if (!srcFile.exists()) {
                result.error("DB_NOT_FOUND", "Database tidak ditemukan.", null)
                return
            }

            val exportDir = File(cacheDir, "exports")
            if (!exportDir.exists()) {
                exportDir.mkdirs()
            }
            val safeName = backupName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val destFile = File(exportDir, safeName)
            srcFile.copyTo(destFile, overwrite = true)

            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                destFile
            )

            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "application/octet-stream"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, "Backup Database Kasku")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val chooser = Intent.createChooser(shareIntent, "Simpan / Bagikan Backup SQLite").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(chooser)
            result.success(destFile.absolutePath)
        } catch (e: Exception) {
            result.error("BACKUP_ERROR", e.localizedMessage ?: "Gagal membuat backup database", null)
        }
    }

    private fun startRestoreDatabase(dbPath: String, result: MethodChannel.Result) {
        if (pendingRestoreResult != null) {
            result.error("BUSY", "Proses pilih file sedang berjalan.", null)
            return
        }
        pendingRestoreResult = result
        pendingRestoreTargetPath = dbPath

        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, restoreRequestCode)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode == restoreRequestCode) {
            val result = pendingRestoreResult
            val targetPath = pendingRestoreTargetPath
            pendingRestoreResult = null
            pendingRestoreTargetPath = null

            if (result == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null || targetPath == null) {
                result.success(false)
                return
            }

            try {
                val uri: Uri = data.data!!
                val inputBytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                if (inputBytes == null || inputBytes.size < 16) {
                    result.error("INVALID_FILE", "File backup tidak valid atau kosong.", null)
                    return
                }
                val header = String(inputBytes, 0, 15, Charsets.US_ASCII)
                if (header != "SQLite format 3") {
                    result.error(
                        "INVALID_SQLITE",
                        "File yang dipilih bukan file database SQLite Kasku (.db).",
                        null
                    )
                    return
                }

                val targetFile = File(targetPath)
                targetFile.parentFile?.mkdirs()
                targetFile.writeBytes(inputBytes)
                // Remove old WAL/SHM journal files if present so SQLite reads the restored file cleanly
                File("$targetPath-wal").delete()
                File("$targetPath-shm").delete()
                result.success(true)
            } catch (e: Exception) {
                result.error("RESTORE_ERROR", e.localizedMessage ?: "Gagal memulihkan database", null)
            }
        }
    }

    private fun speakText(text: String, result: MethodChannel.Result) {
        if (text.isBlank()) {
            result.success(false)
            return
        }
        if (tts != null && ttsReady) {
            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "kasku_tts")
            result.success(true)
            return
        }
        tts = TextToSpeech(this) { status ->
            if (status == TextToSpeech.SUCCESS) {
                val idLocale = Locale("id", "ID")
                val langRes = tts?.setLanguage(idLocale)
                ttsReady = langRes != TextToSpeech.LANG_MISSING_DATA &&
                    langRes != TextToSpeech.LANG_NOT_SUPPORTED
                if (ttsReady) {
                    tts?.setSpeechRate(0.95f)
                    tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "kasku_tts")
                }
                runOnUiThread { result.success(ttsReady) }
            } else {
                ttsReady = false
                runOnUiThread { result.success(false) }
            }
        }
    }

    override fun onDestroy() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        super.onDestroy()
    }

    private fun handleGeneratePdf(
        call: io.flutter.plugin.common.MethodCall,
        result: MethodChannel.Result
    ) {
        try {
            val fileName = (call.argument<String>("fileName") ?: "laporan_kasku.pdf")
                .replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val action = call.argument<String>("action") ?: "share" // "share" or "save"
            val title = call.argument<String>("title") ?: "Laporan Kas"
            val profileName = call.argument<String>("profileName") ?: "Kas Pribadi"
            val periodLabel = call.argument<String>("periodLabel") ?: "-"
            val generatedAt = call.argument<String>("generatedAt") ?: "-"

            @Suppress("UNCHECKED_CAST")
            val summaryRaw = call.argument<List<Map<String, String>>>("summary") ?: emptyList()
            val summaryLines = summaryRaw.map {
                Pair(it["label"] ?: "", it["value"] ?: "")
            }
            val headers = call.argument<List<String>>("headers") ?: emptyList()
            val rows = call.argument<List<List<String>>>("rows") ?: emptyList()
            val weights = (call.argument<List<Double>>("columnWeights") ?: emptyList())
                .map { it.toFloat() }

            val pdfBytes = PdfReportGenerator.generate(
                context = this,
                title = title,
                profileName = profileName,
                periodLabel = periodLabel,
                generatedAt = generatedAt,
                summaryLines = summaryLines,
                headers = headers,
                rows = rows,
                columnWeights = weights
            )

            if (action == "save") {
                val savedPath = savePdfToDownloads(fileName, pdfBytes)
                result.success(savedPath)
            } else {
                val exportDir = File(cacheDir, "exports")
                if (!exportDir.exists()) exportDir.mkdirs()
                val file = File(exportDir, fileName)
                file.writeBytes(pdfBytes)

                val uri = FileProvider.getUriForFile(
                    this,
                    "$packageName.fileprovider",
                    file
                )
                val shareIntent = Intent(Intent.ACTION_SEND).apply {
                    type = "application/pdf"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    putExtra(Intent.EXTRA_SUBJECT, title)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                val chooser = Intent.createChooser(shareIntent, "Bagikan $title").apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                startActivity(chooser)
                result.success(file.absolutePath)
            }
        } catch (e: Exception) {
            result.error("PDF_ERROR", e.localizedMessage ?: "Gagal membuat PDF", null)
        }
    }

    private fun savePdfToDownloads(fileName: String, bytes: ByteArray): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, "application/pdf")
                put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/Kasku")
            }
            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Tidak dapat membuat file di folder Download.")
            contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("Gagal menulis isi file PDF.")
            return "Download/Kasku/$fileName"
        } else {
            val dir = File(
                getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS),
                "Kasku"
            )
            if (!dir.exists()) dir.mkdirs()
            val file = File(dir, fileName)
            file.writeBytes(bytes)
            return file.absolutePath
        }
    }

    private fun openVoiceSettings() {
        val actions = listOf(
            "android.settings.VOICE_INPUT_SETTINGS",
            Settings.ACTION_LOCALE_SETTINGS,
            Settings.ACTION_SETTINGS
        )
        for (action in actions) {
            try {
                val intent = Intent(action)
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(intent)
                return
            } catch (_: Exception) {
                // Try next fallback settings screen
            }
        }
    }
}
