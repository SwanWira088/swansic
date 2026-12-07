package com.swan.swansic

import android.content.Intent
import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class SwansicActivity : AudioServiceActivity() {
    private val providers = mapOf(
        "com.google.android.apps.youtube.music" to "YouTube Music",
        "com.apple.android.music" to "Apple Music",
        "com.jio.media.jiobeats" to "JioSaavn",
        "com.spotify.music" to "Spotify"
    )
    private fun sessions() = (getSystemService(Context.MEDIA_SESSION_SERVICE) as MediaSessionManager)
        .getActiveSessions(ComponentName(this, SwansicMediaAccess::class.java))
        .filter { providers.containsKey(it.packageName) }
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.swan.swansic/updater").setMethodCallHandler { call, result ->
            try {
                val file = File(File(cacheDir, "swansic-updates"), "app-release.apk")
                when (call.method) {
                    "mediaPermission" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(null)
                    }
                    "sessions" -> {
                        result.success(sessions().map { c ->
                            val state = c.playbackState
                            mapOf("package" to c.packageName, "provider" to providers[c.packageName],
                                "title" to (c.metadata?.getString(MediaMetadata.METADATA_KEY_TITLE) ?: ""),
                                "artist" to (c.metadata?.getString(MediaMetadata.METADATA_KEY_ARTIST) ?: ""),
                                "playing" to (state?.state == PlaybackState.STATE_PLAYING),
                                "actions" to (state?.actions ?: 0L))
                        })
                    }
                    "control" -> {
                        val pkg = call.argument<String>("package")
                        val command = call.argument<String>("command")
                        val c = sessions().firstOrNull { it.packageName == pkg } ?: throw IllegalStateException("Sesi musik tidak tersedia")
                        val flag = when(command) {
                            "play" -> PlaybackState.ACTION_PLAY
                            "pause" -> PlaybackState.ACTION_PAUSE
                            "next" -> PlaybackState.ACTION_SKIP_TO_NEXT
                            "previous" -> PlaybackState.ACTION_SKIP_TO_PREVIOUS
                            else -> throw IllegalArgumentException("Kontrol tidak dikenal")
                        }
                        val actions = c.playbackState?.actions ?: 0L
                        if ((actions and flag) == 0L && !((command == "play" || command == "pause") && (actions and PlaybackState.ACTION_PLAY_PAUSE) != 0L)) throw IllegalStateException("Kontrol tidak didukung penyedia")
                        when(command) {
                            "play" -> c.transportControls.play()
                            "pause" -> c.transportControls.pause()
                            "next" -> c.transportControls.skipToNext()
                            "previous" -> c.transportControls.skipToPrevious()
                        }
                        result.success(null)
                    }
                    "path" -> { file.parentFile!!.mkdirs(); result.success(file.absolutePath) }
                    "install" -> {
                        if (!file.isFile) throw IllegalStateException("APK belum tersedia")
                        @Suppress("DEPRECATION")
                        val candidate = packageManager.getPackageArchiveInfo(file.absolutePath, 0)
                            ?: throw IllegalArgumentException("APK tidak valid")
                        @Suppress("DEPRECATION")
                        val installed = packageManager.getPackageInfo(packageName, 0)
                        @Suppress("DEPRECATION")
                        val newer = if (Build.VERSION.SDK_INT >= 28) candidate.longVersionCode > installed.longVersionCode else candidate.versionCode > installed.versionCode
                        if (candidate.packageName != packageName || !newer) throw IllegalArgumentException("Identitas atau versionCode APK tidak sesuai")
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
