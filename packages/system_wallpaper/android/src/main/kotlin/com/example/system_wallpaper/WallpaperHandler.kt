package com.example.system_wallpaper

import android.app.Activity
import android.app.WallpaperManager
import android.content.ClipData
import android.graphics.BitmapFactory
import android.graphics.Rect
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileInputStream
import java.io.FileNotFoundException
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

object WallpaperHandler {
    suspend fun setWallpaper(
        context: Context,
        path: String,
        flags: Int,
        focalX: Double = 0.5,
        focalY: Double = 0.5,
    ): Result<Unit> = withContext(Dispatchers.IO) {
        val file = File(path)
        if (!file.exists()) {
            return@withContext Result.failure(FileNotFoundException("File not found: $path"))
        }
        try {
            val wm = WallpaperManager.getInstance(context)
            // Visible-crop hint from the user's reframed focal point.
            // (A hint, not a guarantee: launchers with parallax may
            // still shift it; the static wallpaper honours it.)
            val visibleHint = visibleCropRect(context, wm, file, focalX, focalY)
            // Use buffered stream and allowBackup=false to avoid BackupManager
            // work that can trigger ANR/restarts on some OEMs.
            FileInputStream(file).buffered().use { ins ->
                // minSdk 29 → FLAG_LOCK / FLAG_SYSTEM always available.
                @Suppress("DEPRECATION")
                wm.setStream(ins, visibleHint, false, flags)
            }
            Result.success(Unit)
        } catch (e: SecurityException) {
            Result.failure(e)
        } catch (e: IOException) {
            Result.failure(e)
        } catch (e: IllegalArgumentException) {
            // Bad bitmap / decode failure.
            Result.failure(IOException("Failed to decode wallpaper: ${e.message}", e))
        } catch (e: OutOfMemoryError) {
            Result.failure(IOException("Wallpaper too large: ${e.message}", e))
        }
    }

    /**
     * Largest rect of the bitmap at the device wallpaper aspect, placed
     * by [focalX]/[focalY] (0..1 across the overflow on each axis).
     * Bounds-only decode (no pixels), so a 4K file costs ~nothing.
     * Null when bounds are unreadable; the system then centre-crops.
     */
    private fun visibleCropRect(
        context: Context,
        wm: WallpaperManager,
        file: File,
        focalX: Double,
        focalY: Double,
    ): Rect? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        val bw = bounds.outWidth
        val bh = bounds.outHeight
        if (bw <= 0 || bh <= 0) return null

        var desiredW = wm.desiredMinimumWidth
        var desiredH = wm.desiredMinimumHeight
        if (desiredW <= 0 || desiredH <= 0) {
            desiredW = context.resources.displayMetrics.widthPixels
            desiredH = context.resources.displayMetrics.heightPixels
        }
        if (desiredW <= 0 || desiredH <= 0) return null
        val aspect = desiredW.toDouble() / desiredH.toDouble()

        val cropW: Int
        val cropH: Int
        if (bw.toDouble() / bh > aspect) {
            cropH = bh
            cropW = (bh * aspect).toInt().coerceIn(1, bw)
        } else {
            cropW = bw
            cropH = (bw / aspect).toInt().coerceIn(1, bh)
        }
        val left = ((bw - cropW) * focalX.coerceIn(0.0, 1.0)).toInt()
        val top = ((bh - cropH) * focalY.coerceIn(0.0, 1.0)).toInt()
        return Rect(left, top, left + cropW, top + cropH)
    }

    /**
     * Launches the system crop/set UI for [path] from [activity].
     *
     * Launching from the attached activity without `FLAG_ACTIVITY_NEW_TASK`
     * keeps the handler in this task, so finishing it reveals this app. The
     * handler owns its own finish behaviour; a successful launch is not proof
     * that a wallpaper was set.
     *
     * Returns whether a handler was launched.
     */
    fun setWithSystemPicker(
        activity: Activity,
        path: String,
    ): Boolean {
        val context: Context = activity
        val rawFile = File(path)
        if (!rawFile.exists()) return false

        var resolvedFile: File = rawFile
        val uri = try {
            FileProvider.getUriForFile(
                context,
                "${context.packageName}.system_wallpaper.fileprovider",
                resolvedFile,
            )
        } catch (e: IllegalArgumentException) {
            try {
                val fallbackDir = File(context.cacheDir, "wallpaper_share").apply { mkdirs() }
                val fallback = File(fallbackDir, rawFile.name)
                rawFile.copyTo(fallback, overwrite = true)
                resolvedFile = fallback
                FileProvider.getUriForFile(
                    context,
                    "${context.packageName}.system_wallpaper.fileprovider",
                    resolvedFile,
                )
            } catch (_: Exception) {
                return false
            }
        }

        val pm = context.packageManager

        fun isResolvable(intent: Intent): Boolean {
            return try {
                pm.queryIntentActivities(intent, PackageManager.MATCH_DEFAULT_ONLY).isNotEmpty()
            } catch (_: Exception) {
                false
            }
        }

        // Build candidates in priority order.
        // Direct crop intent first — avoids MagicPortrait live-wallpaper path
        // that triggers RRO overlay recreation (see log: MagicPortraitWallpaperService → as.24→as.25)
        // ATTACH_DATA via Photos → Wallpaper picker → MagicPortrait causes restart.
        val candidates = mutableListOf<Intent>()

        // 1. WallpaperManager.getCropAndSetWallpaperIntent (ImageWallpaper, no live service)
        try {
            val cropIntent = WallpaperManager.getInstance(context).getCropAndSetWallpaperIntent(uri).apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                clipData = ClipData.newRawUri(null, uri)
            }
            candidates.add(cropIntent)
        } catch (_: Exception) {
        }

        // 2. Google Photos-style ATTACH_DATA (fallback, may trigger MagicPortrait)
        candidates.add(
            Intent(Intent.ACTION_ATTACH_DATA).apply {
                addCategory(Intent.CATEGORY_DEFAULT)
                setDataAndType(uri, "image/*")
                putExtra("mimeType", "image/*")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                clipData = ClipData.newRawUri(null, uri)
            }
        )

        // 3. ACTION_SET_WALLPAPER (generic)
        candidates.add(
            Intent(Intent.ACTION_SET_WALLPAPER).apply {
                setDataAndType(uri, "image/*")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                clipData = ClipData.newRawUri(null, uri)
            }
        )

        // 4. ACTION_VIEW fallback (any image viewer that can set as wallpaper)
        candidates.add(
            Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "image/*")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                clipData = ClipData.newRawUri(null, uri)
            }
        )

        // Try each resolvable candidate in priority order. A candidate that
        // resolves but cannot actually launch falls through to the next one
        // instead of ending the whole attempt.
        for (toLaunch in candidates) {
            if (!isResolvable(toLaunch)) continue

            // Read access travels with the intent (and through the chooser) and
            // is revoked when the receiving task ends. No blanket grants are
            // issued to every resolved package, which would outlive this
            // interaction.
            val launchIntent = try {
                val count = pm.queryIntentActivities(toLaunch, PackageManager.MATCH_DEFAULT_ONLY).size
                if (count > 1) {
                    Intent.createChooser(toLaunch, "Set wallpaper with").apply {
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        clipData = ClipData.newRawUri(null, uri)
                    }
                } else {
                    toLaunch
                }
            } catch (_: Exception) {
                toLaunch
            }

            if (startActivity(activity, launchIntent)) return true
            // A chooser launch can fail (e.g. no launcher activity); the single
            // handler is still worth trying directly before moving on.
            if (launchIntent !== toLaunch && startActivity(activity, toLaunch)) return true
        }

        return false
    }

    private fun startActivity(
        activity: Activity,
        intent: Intent,
    ): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: Exception) {
        false
    }
}
