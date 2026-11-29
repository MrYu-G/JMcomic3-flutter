package com.jmcomic3.yee

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class UpdateFileProvider : FileProvider()

/** User-initiated update installation, independent of Rust and broad storage access. */
class UpdateInstaller(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "jmcomic3/update_installer")
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var permissionResult: MethodChannel.Result? = null
    private var installResult: MethodChannel.Result? = null
    private var destroyed = false

    init {
        channel.setMethodCallHandler(this::handle)
    }

    private fun canInstall(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            activity.packageManager.canRequestPackageInstalls()

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestInstallPermission" -> requestPermission(result)
            "installVerifiedApk" -> install(call, result)
            else -> result.notImplemented()
        }
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (canInstall()) {
            result.success(true)
            return
        }
        if (permissionResult != null) {
            result.error("install_busy", "An installation permission request is pending", null)
            return
        }
        permissionResult = result
        try {
            // This setting has no meaningful result code. Re-check the permission
            // after returning, including Back/cancel, instead of trusting RESULT_OK.
            @Suppress("DEPRECATION")
            activity.startActivityForResult(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activity.packageName}")),
                PERMISSION_REQUEST,
            )
        } catch (_: Exception) {
            permissionResult = null
            result.error("install_settings_unavailable", "Unable to open install permission settings", null)
        }
    }

    fun onActivityResult(requestCode: Int): Boolean {
        if (requestCode != PERMISSION_REQUEST) return false
        val result = permissionResult
        permissionResult = null
        result?.success(canInstall())
        return true
    }

    private fun install(call: MethodCall, result: MethodChannel.Result) {
        if (!canInstall()) {
            result.error("install_permission_required", "Install permission is required", null)
            return
        }
        if (installResult != null) {
            result.error("install_busy", "An installer handoff is pending", null)
            return
        }
        val path = call.argument<String>("path")
        val hash = call.argument<String>("sha256")
        if (path == null || hash == null || !hash.matches(Regex("[a-f0-9]{64}"))) {
            result.error("invalid_update_package", "Missing verified update package", null)
            return
        }
        installResult = result
        worker.execute {
            var staged: File? = null
            try {
                val apk = stageVerifiedPackage(path, hash)
                staged = apk
                main.post {
                    if (destroyed) {
                        apk.delete()
                        return@post
                    }
                    try {
                        if (!canInstall()) throw SecurityException("Install permission changed")
                        val uri = FileProvider.getUriForFile(
                            activity, "${activity.packageName}.update_files", apk,
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            clipData = ClipData.newRawUri("Update package", uri)
                        }
                        activity.startActivity(intent)
                        installResult?.success(null)
                    } catch (_: Exception) {
                        apk.delete()
                        installResult?.error("installer_unavailable", "Unable to open the Android installer", null)
                    } finally {
                        installResult = null
                    }
                }
            } catch (_: Exception) {
                staged?.delete()
                main.post {
                    installResult?.error("invalid_update_package", "Unable to prepare a verified update package", null)
                    installResult = null
                }
            }
        }
    }

    private fun stageVerifiedPackage(path: String, expectedHash: String): File {
        val source = File(path).canonicalFile
        val cache = activity.cacheDir.canonicalFile
        // Flutter's PathUtils uses codeCacheDir for Directory.systemTemp,
        // falling back to cacheDir. Neither root is exposed by the provider.
        val temporaryRoots = listOfNotNull(activity.codeCacheDir, activity.cacheDir)
            .map { it.canonicalFile }
        require(temporaryRoots.any { source.path.startsWith(it.path + File.separator) } &&
            source.parentFile?.name?.startsWith("jmcomic3-update-") == true &&
            source.name.endsWith(".apk") && source.isFile) { "Invalid update source" }
        val directory = File(cache, "update-installer")
        check(directory.isDirectory || directory.mkdirs()) { "Unable to create update cache" }
        // Retain handed-off files while Android can still read them. Old cache
        // copies are reclaimed only on a later install attempt after seven days.
        val expiresBefore = System.currentTimeMillis() - TimeUnit.DAYS.toMillis(7)
        directory.listFiles()?.filter { it.isFile && it.lastModified() < expiresBefore }
            ?.forEach { it.delete() }
        val destination = File.createTempFile("verified-", ".apk", directory)
        try {
            val digest = MessageDigest.getInstance("SHA-256")
            source.inputStream().use { input ->
                destination.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        digest.update(buffer, 0, count)
                        output.write(buffer, 0, count)
                    }
                }
            }
            val actualHash = digest.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
            require(actualHash == expectedHash) { "Update integrity mismatch" }
            @Suppress("DEPRECATION")
            val info = activity.packageManager.getPackageArchiveInfo(destination.path, 0)
            require(info?.packageName == activity.packageName) { "Not an update for this application" }
            return destination
        } catch (error: Exception) {
            destination.delete()
            throw error
        }
    }

    fun dispose() {
        destroyed = true
        channel.setMethodCallHandler(null)
        permissionResult?.error("activity_closed", "Update activity closed", null)
        permissionResult = null
        installResult?.error("activity_closed", "Update activity closed", null)
        installResult = null
        worker.shutdown()
    }

    companion object {
        private const val PERMISSION_REQUEST = 7614
    }
}
