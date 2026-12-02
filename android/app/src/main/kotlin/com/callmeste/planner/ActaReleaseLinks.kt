package com.callmeste.planner

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.net.URL
import java.security.MessageDigest
import javax.net.ssl.HttpsURLConnection
import kotlin.concurrent.thread

class ActaUpdateProvider : FileProvider()

internal class ActaReleaseLinks(private val activity: Activity) {
    private val tagPattern = Regex("v[0-9]{1,4}\\.[0-9]{1,4}\\.[0-9]{1,4}-build\\.([1-9][0-9]{0,9})")
    private val digestPattern = Regex("[0-9a-f]{64}")
    private val pm get() = activity.packageManager
    private val apk get() = File(activity.cacheDir, "acta-updates/update.apk")
    private var ready: String? = null
    private var downloading = false
    private var waitingForPermission: MethodChannel.Result? = null

    @Suppress("DEPRECATION")
    private fun canCheck(): Boolean {
        if (activity.packageName != "com.callmeste.planner" ||
            !Build.SUPPORTED_ABIS.contains("arm64-v8a")) return false
        val installer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            pm.getInstallSourceInfo(activity.packageName).installingPackageName
        } else {
            pm.getInstallerPackageName(activity.packageName)
        }
        return installer != "com.android.vending" &&
            pm.getPackageInfo(activity.packageName, PackageManager.GET_PERMISSIONS)
                .requestedPermissions?.contains(Manifest.permission.REQUEST_INSTALL_PACKAGES) == true
    }

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "planner/updates").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "canCheck" -> result.success(canCheck())
                    "downloadUpdate" -> download(
                        call.argument("tag"), call.argument<Number>("size")?.toLong(),
                        call.argument("sha256"), result,
                    )
                    "installUpdate" -> install(call.arguments as? String, result)
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("installer", null, null)
            }
        }
    }

    private fun download(tag: String?, size: Long?, sha: String?, result: MethodChannel.Result) {
        val version = tag?.let { tagPattern.matchEntire(it)?.groupValues?.get(1)?.toLongOrNull() }
        if (!canCheck() || tag == null || version == null || version > 2100000000L ||
            size == null || size <= 0 || size >= 250L * 1024 * 1024 ||
            sha == null || !digestPattern.matches(sha) || downloading ||
            waitingForPermission != null) {
            result.error("integrity", null, null)
            return
        }
        downloading = true
        ready = null
        val output = apk
        thread(name = "Acta release download") {
            val error = try {
                if (!output.parentFile.isDirectory && !output.parentFile.mkdirs()) {
                    throw IOException()
                }
                output.parentFile.listFiles()?.filter {
                    it.name.startsWith("acta") && it.name.endsWith(".part")
                }?.forEach { it.delete() }
                if (!matchesFile(output, size, sha)) {
                    fetch(tag, size, sha, output)
                }
                verifyPackage(output, version)
                null
            } catch (_: SecurityException) {
                output.delete()
                "integrity"
            } catch (_: Exception) {
                output.delete()
                "download"
            }
            activity.runOnUiThread {
                downloading = false
                if (error == null) {
                    ready = tag
                    result.success(null)
                } else {
                    result.error(error, null, null)
                }
            }
        }
    }

    private fun matchesFile(file: File, size: Long, sha: String): Boolean {
        if (!file.isFile || file.length() != size) return false
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { stream ->
            val bytes = ByteArray(64 * 1024)
            while (true) {
                val read = stream.read(bytes)
                if (read < 0) break
                digest.update(bytes, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) } == sha
    }

    private fun fetch(tag: String, size: Long, sha: String, output: File) {
        var url = URL("https://github.com/Call-me-ste/Acta/releases/download/$tag/acta-$tag-android-arm64.apk")
        val partial = File.createTempFile("acta", ".part", output.parentFile)
        val deadline = SystemClock.elapsedRealtime() + 300000
        try {
            repeat(5) {
                val conn = url.openConnection() as HttpsURLConnection
                conn.instanceFollowRedirects = false
                conn.connectTimeout = 8000
                conn.readTimeout = 15000
                try {
                    if (conn.responseCode in listOf(301, 302, 303, 307, 308)) {
                        val redirect = URL(conn.getHeaderField("Location") ?: throw IOException())
                        if (redirect.protocol != "https" || redirect.userInfo != null ||
                            redirect.port !in listOf(-1, 443) ||
                            redirect.host !in listOf("release-assets.githubusercontent.com", "objects.githubusercontent.com")) {
                            throw SecurityException()
                        }
                        url = redirect
                        return@repeat
                    }
                    if (conn.responseCode != 200) throw IOException()
                    conn.inputStream.use { input ->
                        partial.outputStream().use { file ->
                            val bytes = ByteArray(64 * 1024)
                            var received = 0L
                            while (true) {
                                if (SystemClock.elapsedRealtime() >= deadline) throw IOException()
                                val count = input.read(bytes)
                                if (count < 0) break
                                received += count
                                if (received > size) throw SecurityException()
                                file.write(bytes, 0, count)
                            }
                        }
                    }
                    if (!matchesFile(partial, size, sha)) throw SecurityException()
                    if (output.exists() && !output.delete()) throw IOException()
                    if (!partial.renameTo(output)) throw IOException()
                    return
                } finally {
                    conn.disconnect()
                }
            }
            throw IOException()
        } finally {
            partial.delete()
        }
    }

    @Suppress("DEPRECATION")
    private fun verifyPackage(file: File, version: Long) {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }
        val installed = pm.getPackageInfo(activity.packageName, flags)
        val candidate = pm.getPackageArchiveInfo(file.absolutePath, flags) ?: throw SecurityException()
        fun versionCode(info: PackageInfo): Long =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else info.versionCode.toLong()
        fun signers(info: PackageInfo): Set<String> =
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.signingInfo?.apkContentsSigners
            else info.signatures)?.map { it.toCharsString() }?.toSet().orEmpty()
        val expected = signers(installed)
        if (candidate.packageName != activity.packageName || versionCode(candidate) != version ||
            version <= versionCode(installed) || expected.isEmpty() || signers(candidate) != expected) {
            throw SecurityException()
        }
    }

    @Suppress("DEPRECATION")
    private fun install(tag: String?, result: MethodChannel.Result) {
        if (tag == null || tag != ready || !canCheck() || !apk.isFile ||
            waitingForPermission != null) {
            result.error("integrity", null, null)
            return
        }
        if (!activity.hasWindowFocus()) {
            result.error("installer", null, null)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !pm.canRequestPackageInstalls()) {
            activity.startActivityForResult(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${activity.packageName}")),
                permissionRequest,
            )
            waitingForPermission = result
        } else {
            launchInstaller(result)
        }
    }

    fun onActivityResult(request: Int) {
        if (request != permissionRequest) return
        val result = waitingForPermission ?: return
        waitingForPermission = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !pm.canRequestPackageInstalls()) {
            result.error("permission", null, null)
            return
        }
        launchInstaller(result)
    }

    @Suppress("DEPRECATION")
    private fun launchInstaller(result: MethodChannel.Result) {
        try {
            if (activity.isFinishing || activity.isDestroyed) throw IllegalStateException()
            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.acta_updates", apk)
            activity.startActivity(Intent(Intent.ACTION_INSTALL_PACKAGE, uri).apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            })
            result.success(null)
        } catch (_: ActivityNotFoundException) {
            result.error("installer", null, null)
        } catch (_: Exception) {
            result.error("installer", null, null)
        }
    }

    private companion object {
        const val permissionRequest = 18742
    }
}
