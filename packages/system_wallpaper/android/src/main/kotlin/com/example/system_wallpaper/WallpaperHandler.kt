package com.example.system_wallpaper

import android.app.Activity
import android.app.WallpaperManager
import android.content.ClipData
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapRegionDecoder
import android.graphics.Rect
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import java.io.File
import java.io.FileInputStream
import java.io.FileNotFoundException
import java.io.FileOutputStream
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
            val viewportRect = visibleCropRect(context, file, focalX, focalY)
            // Physically crop to the reframed viewport when one is needed:
            // launchers reinterpret a crop hint against their own desired
            // size and can zoom far past it. Only the region is decoded.
            var croppedFile: File? = null
            var streamFile = file
            var hint: Rect? = viewportRect
            if (viewportRect != null) {
                croppedFile = writeCroppedRegion(context, file, viewportRect)
                if (croppedFile != null) {
                    streamFile = croppedFile
                    hint = null
                }
            }
            try {
                // Use buffered stream and allowBackup=false to avoid BackupManager
                // work that can trigger ANR/restarts on some OEMs.
                FileInputStream(streamFile).buffered().use { ins ->
                    // minSdk 29 → FLAG_LOCK / FLAG_SYSTEM always available.
                    @Suppress("DEPRECATION")
                    wm.setStream(ins, hint, false, flags)
                }
            } finally {
                croppedFile?.delete()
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
     * Largest rect of the bitmap at the screen aspect, placed by
     * [focalX]/[focalY] (0..1 across the overflow on each axis) — the
     * same viewport the detail preview shows. Screen metrics, not the
     * launcher's desired size, whose aspect may differ. Bounds-only
     * decode (no pixels), so a 4K file costs ~nothing. Null when the
     * rect is the whole image or bounds are unreadable.
     */
    private fun visibleCropRect(
        context: Context,
        file: File,
        focalX: Double,
        focalY: Double,
    ): Rect? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        val bw = bounds.outWidth
        val bh = bounds.outHeight
        if (bw <= 0 || bh <= 0) return null

        val metrics = context.resources.displayMetrics
        val screenW = metrics.widthPixels
        val screenH = metrics.heightPixels
        if (screenW <= 0 || screenH <= 0) return null
        val aspect = screenW.toDouble() / screenH.toDouble()

        val cropW: Int
        val cropH: Int
        if (bw.toDouble() / bh > aspect) {
            cropH = bh
            cropW = (bh * aspect).toInt().coerceIn(1, bw)
        } else {
            cropW = bw
            cropH = (bw / aspect).toInt().coerceIn(1, bh)
        }
        if (cropW >= bw && cropH >= bh) return null
        val left = ((bw - cropW) * focalX.coerceIn(0.0, 1.0)).toInt()
        val top = ((bh - cropH) * focalY.coerceIn(0.0, 1.0)).toInt()
        return Rect(left, top, left + cropW, top + cropH)
    }

    /**
     * Writes exactly [rect] of [file] to a temp image, decoding only
     * that region. Null on any failure; the caller then falls back to
     * the crop-hint path with the original file.
     */
    private fun writeCroppedRegion(context: Context, file: File, rect: Rect): File? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        val isPng = bounds.outMimeType == "image/png"

        var decoder: BitmapRegionDecoder? = null
        var bitmap: Bitmap? = null
        return try {
            decoder = BitmapRegionDecoder.newInstance(file.path, false)
            val options = BitmapFactory.Options().apply {
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            bitmap = decoder.decodeRegion(rect, options)
            if (bitmap == null) return null

            val dir = File(context.cacheDir, "wallpaper_crop").apply { mkdirs() }
            val out = File(dir, "crop_${System.nanoTime()}.${if (isPng) "png" else "jpg"}")
            val format = if (isPng) Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG
            val written = FileOutputStream(out).buffered().use { fos ->
                bitmap.compress(format, 95, fos)
            }
            if (written && out.length() > 0) out else {
                out.delete()
                null
            }
        } catch (_: Exception) {
            null
        } finally {
            bitmap?.recycle()
            decoder?.recycle()
        }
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
