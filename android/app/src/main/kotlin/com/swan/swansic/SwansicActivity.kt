package com.swan.swansic

import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.util.Base64
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class SwansicActivity : AudioServiceActivity() {
    @Suppress("DEPRECATION")
    private fun signingCertificates(info: PackageInfo): Set<String> {
        val signers = if (Build.VERSION.SDK_INT >= 28) info.signingInfo?.apkContentsSigners else info.signatures
        return signers?.map { Base64.encodeToString(it.toByteArray(), Base64.NO_WRAP) }?.toSet() ?: emptySet()
    }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.swan.swansic/updater").setMethodCallHandler { call, result ->
            try {
                val file = File(File(cacheDir, "swansic-updates"), "app-release.apk")
                when (call.method) {
                    "path" -> { file.parentFile!!.mkdirs(); result.success(file.absolutePath) }
                    "install" -> {
                        if (!file.isFile) throw IllegalStateException("APK belum tersedia")
                        @Suppress("DEPRECATION")
                        val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
                        @Suppress("DEPRECATION")
                        val candidate = packageManager.getPackageArchiveInfo(file.absolutePath, flags)
                            ?: throw IllegalArgumentException("APK tidak valid")
                        @Suppress("DEPRECATION")
                        val installed = packageManager.getPackageInfo(packageName, flags)
                        @Suppress("DEPRECATION")
                        val newer = if (Build.VERSION.SDK_INT >= 28) candidate.longVersionCode > installed.longVersionCode else candidate.versionCode > installed.versionCode
                        if (candidate.packageName != packageName || !newer) throw IllegalArgumentException("Identitas atau versionCode APK tidak sesuai")
                        val installedSigners = signingCertificates(installed)
                        if (installedSigners.isEmpty() || signingCertificates(candidate) != installedSigners) {
                            throw IllegalArgumentException("Signing key berbeda dari SWANSIC yang terpasang. APK ditolak.")
                        }
                        if (Build.VERSION.SDK_INT >= 26 && !packageManager.canRequestPackageInstalls()) {
                            startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
                            result.success("permission")
                        } else {
                            val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
                            startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                            result.success("installer")
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) { result.error("UPDATE", e.message, null) }
        }
    }
}
