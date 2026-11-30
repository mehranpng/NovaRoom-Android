package co.novaroom.novaroom_android

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Size
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.lang.ref.WeakReference
import java.util.concurrent.Executors

object NovaMediaBridge {
    private const val CHANNEL_NAME = "co.novaroom.novaroom_android/media"
    private const val PERMISSION_REQUEST_CODE = 42071
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newFixedThreadPool(4)
    private var activityRef: WeakReference<Activity>? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    fun attachActivity(activity: Activity) {
        activityRef = WeakReference(activity)
    }

    fun detachActivity(activity: Activity) {
        if (activityRef?.get() === activity) {
            activityRef = null
        }
    }

    fun onPermissionResult(requestCode: Int) {
        if (requestCode != PERMISSION_REQUEST_CODE) return
        val res = pendingPermissionResult
        pendingPermissionResult = null
        val act = activityRef?.get()
        if (res != null && act != null) {
            res.success(hasMediaPermission(act))
        } else {
            res?.success(false)
        }
    }

    fun register(context: Context, engine: FlutterEngine) {
        val appCtx = context.applicationContext
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "saveImageToGallery" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "novaroom_${System.currentTimeMillis()}.jpg"
                    if (bytes == null || bytes.isEmpty()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        val ok = saveImage(appCtx, bytes, fileName)
                        mainHandler.post { result.success(ok) }
                    }
                }
                "hasMediaPermission" -> {
                    result.success(hasMediaPermission(appCtx))
                }
                "requestMediaPermissions" -> {
                    if (hasMediaPermission(appCtx)) {
                        result.success(true)
                        return@setMethodCallHandler
                    }
                    val act = activityRef?.get()
                    if (act == null) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    pendingPermissionResult?.success(false)
                    pendingPermissionResult = result
                    val perms = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        arrayOf(
                            Manifest.permission.READ_MEDIA_IMAGES,
                            Manifest.permission.READ_MEDIA_VIDEO,
                            Manifest.permission.READ_MEDIA_AUDIO
                        )
                    } else {
                        arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
                    }
                    ActivityCompat.requestPermissions(act, perms, PERMISSION_REQUEST_CODE)
                }
                "queryGalleryAlbums" -> {
                    executor.execute {
                        val albums = queryAlbums(appCtx)
                        mainHandler.post { result.success(albums) }
                    }
                }
                "queryGalleryMedia" -> {
                    val limit = call.argument<Int>("limit") ?: 60
                    val offset = call.argument<Int>("offset") ?: 0
                    val filter = call.argument<String>("filter") ?: "all"
                    val bucketId = call.argument<String>("bucketId")
                    executor.execute {
                        val items = queryMedia(appCtx, limit, offset, filter, bucketId)
                        mainHandler.post { result.success(items) }
                    }
                }
                "getMediaThumbnail" -> {
                    val uriStr = call.argument<String>("uri") ?: ""
                    val isVideo = call.argument<Boolean>("isVideo") ?: false
                    val size = call.argument<Int>("size") ?: 280
                    if (uriStr.isEmpty()) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        val thumb = loadThumbnailBytes(appCtx, uriStr, isVideo, size)
                        mainHandler.post { result.success(thumb) }
                    }
                }
                "queryAudioFiles" -> {
                    val limit = call.argument<Int>("limit") ?: 60
                    val offset = call.argument<Int>("offset") ?: 0
                    val query = call.argument<String>("query") ?: ""
                    executor.execute {
                        val list = queryAudio(appCtx, limit, offset, query)
                        mainHandler.post { result.success(list) }
                    }
                }
                "readContentUriBytes" -> {
                    val uriStr = call.argument<String>("uri") ?: ""
                    val maxBytes = call.argument<Int>("maxBytes") ?: (20 * 1024 * 1024)
                    if (uriStr.isEmpty()) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        val bytes = readUriBytes(appCtx, uriStr, maxBytes)
                        mainHandler.post { result.success(bytes) }
                    }
                }
                "copyContentUriToTempFile" -> {
                    val uriStr = call.argument<String>("uri") ?: ""
                    if (uriStr.isEmpty()) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        val path = NovaVideoProcessor.copyUriToTempFile(appCtx, uriStr)
                        mainHandler.post { result.success(path) }
                    }
                }
                "getVideoTimelineFrames" -> {
                    val uriStr = call.argument<String>("uri") ?: ""
                    val count = call.argument<Int>("count") ?: 8
                    val width = call.argument<Int>("width") ?: 64
                    val height = call.argument<Int>("height") ?: 84
                    if (uriStr.isEmpty()) {
                        result.success(emptyList<ByteArray>())
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        val frames = NovaVideoProcessor.getVideoTimelineFrames(appCtx, uriStr, count, width, height)
                        mainHandler.post { result.success(frames) }
                    }
                }
                "exportEditedVideo" -> {
                    val inputPath = call.argument<String>("inputPath") ?: ""
                    val startMs = (call.argument<Number>("startMs") ?: 0L).toLong()
                    val endMs = (call.argument<Number>("endMs") ?: 0L).toLong()
                    val cropLeft = (call.argument<Number>("cropLeft") ?: 0.0).toFloat()
                    val cropTop = (call.argument<Number>("cropTop") ?: 0.0).toFloat()
                    val cropRight = (call.argument<Number>("cropRight") ?: 1.0).toFloat()
                    val cropBottom = (call.argument<Number>("cropBottom") ?: 1.0).toFloat()
                    if (inputPath.isEmpty()) {
                        result.error("INVALID_ARGS", "inputPath is empty", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        try {
                            val res = NovaVideoProcessor.exportEditedVideo(
                                context = appCtx,
                                inputPath = inputPath,
                                startMs = startMs,
                                endMs = endMs,
                                cropLeft = cropLeft,
                                cropTop = cropTop,
                                cropRight = cropRight,
                                cropBottom = cropBottom
                            )
                            mainHandler.post { result.success(res) }
                        } catch (t: Throwable) {
                            mainHandler.post {
                                result.error("EXPORT_FAILED", t.message ?: "Video export failed", null)
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun hasMediaPermission(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(context, Manifest.permission.READ_MEDIA_IMAGES) == PackageManager.PERMISSION_GRANTED ||
                ContextCompat.checkSelfPermission(context, Manifest.permission.READ_MEDIA_VIDEO) == PackageManager.PERMISSION_GRANTED
        } else {
            ContextCompat.checkSelfPermission(context, Manifest.permission.READ_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED
        }
    }

    private fun queryAlbums(context: Context): List<Map<String, Any>> {
        val out = LinkedHashMap<String, MutableMap<String, Any>>()
        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(
            MediaStore.Files.FileColumns._ID,
            MediaStore.Files.FileColumns.MEDIA_TYPE,
            MediaStore.Images.Media.BUCKET_ID,
            MediaStore.Images.Media.BUCKET_DISPLAY_NAME
        )
        val selection = "${MediaStore.Files.FileColumns.MEDIA_TYPE}=? OR ${MediaStore.Files.FileColumns.MEDIA_TYPE}=?"
        val args = arrayOf(
            MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE.toString(),
            MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO.toString()
        )
        val sort = "${MediaStore.Files.FileColumns.DATE_MODIFIED} DESC"
        try {
            context.contentResolver.query(uri, projection, selection, args, sort)?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns._ID)
                val typeCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MEDIA_TYPE)
                val bucketIdCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.BUCKET_ID)
                val bucketNameCol = cursor.getColumnIndexOrThrow(MediaStore.Images.Media.BUCKET_DISPLAY_NAME)
                while (cursor.moveToNext()) {
                    val id = cursor.getLong(idCol)
                    val mediaType = cursor.getInt(typeCol)
                    val bId = cursor.getString(bucketIdCol) ?: continue
                    val bName = cursor.getString(bucketNameCol) ?: "Album"
                    val isVideo = mediaType == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO
                    val itemUri = if (isVideo) {
                        ContentUris.withAppendedId(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id).toString()
                    } else {
                        ContentUris.withAppendedId(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id).toString()
                    }
                    val existing = out[bId]
                    if (existing == null) {
                        out[bId] = hashMapOf(
                            "id" to bId,
                            "name" to bName,
                            "count" to 1,
                            "coverUri" to itemUri,
                            "isVideo" to isVideo
                        )
                    } else {
                        existing["count"] = (existing["count"] as Int) + 1
                    }
                }
            }
        } catch (_: Throwable) {
        }
        return out.values.sortedByDescending { it["count"] as Int }
    }

    private fun queryMedia(
        context: Context,
        limit: Int,
        offset: Int,
        filter: String,
        bucketId: String?
    ): List<Map<String, Any>> {
        val list = ArrayList<Map<String, Any>>()
        val uri = MediaStore.Files.getContentUri("external")
        val projection = arrayOf(
            MediaStore.Files.FileColumns._ID,
            MediaStore.Files.FileColumns.MEDIA_TYPE,
            MediaStore.Files.FileColumns.DISPLAY_NAME,
            MediaStore.Files.FileColumns.MIME_TYPE,
            MediaStore.Files.FileColumns.SIZE,
            MediaStore.Video.Media.DURATION,
            MediaStore.Files.FileColumns.WIDTH,
            MediaStore.Files.FileColumns.HEIGHT,
            MediaStore.Images.Media.BUCKET_ID,
            MediaStore.Images.Media.BUCKET_DISPLAY_NAME
        )
        val typeCond = when (filter) {
            "image" -> "${MediaStore.Files.FileColumns.MEDIA_TYPE}=${MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE}"
            "video" -> "${MediaStore.Files.FileColumns.MEDIA_TYPE}=${MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO}"
            else -> "(${MediaStore.Files.FileColumns.MEDIA_TYPE}=${MediaStore.Files.FileColumns.MEDIA_TYPE_IMAGE} OR ${MediaStore.Files.FileColumns.MEDIA_TYPE}=${MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO})"
        }
        val selection: String
        val args: Array<String>?
        if (!bucketId.isNullOrEmpty()) {
            selection = "$typeCond AND ${MediaStore.Images.Media.BUCKET_ID}=?"
            args = arrayOf(bucketId)
        } else {
            selection = typeCond
            args = null
        }
        val sort = "${MediaStore.Files.FileColumns.DATE_MODIFIED} DESC"
        try {
            context.contentResolver.query(uri, projection, selection, args, sort)?.use { cursor ->
                if (offset > 0 && !cursor.moveToPosition(offset - 1)) {
                    return list
                }
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns._ID)
                val typeCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MEDIA_TYPE)
                val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.DISPLAY_NAME)
                val mimeCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.MIME_TYPE)
                val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Files.FileColumns.SIZE)
                val durCol = cursor.getColumnIndex(MediaStore.Video.Media.DURATION)
                val wCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.WIDTH)
                val hCol = cursor.getColumnIndex(MediaStore.Files.FileColumns.HEIGHT)
                val bIdCol = cursor.getColumnIndex(MediaStore.Images.Media.BUCKET_ID)
                val bNameCol = cursor.getColumnIndex(MediaStore.Images.Media.BUCKET_DISPLAY_NAME)

                var count = 0
                while (count < limit && cursor.moveToNext()) {
                    val id = cursor.getLong(idCol)
                    val mediaType = cursor.getInt(typeCol)
                    val isVideo = mediaType == MediaStore.Files.FileColumns.MEDIA_TYPE_VIDEO
                    val itemUri = if (isVideo) {
                        ContentUris.withAppendedId(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, id).toString()
                    } else {
                        ContentUris.withAppendedId(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, id).toString()
                    }
                    val displayName = cursor.getString(nameCol) ?: if (isVideo) "video_$id.mp4" else "image_$id.jpg"
                    val mime = cursor.getString(mimeCol) ?: if (isVideo) "video/mp4" else "image/jpeg"
                    val size = cursor.getLong(sizeCol)
                    val durMs = if (durCol >= 0) cursor.getLong(durCol) else 0L
                    val w = if (wCol >= 0) cursor.getInt(wCol) else 0
                    val h = if (hCol >= 0) cursor.getInt(hCol) else 0
                    val bId = if (bIdCol >= 0) (cursor.getString(bIdCol) ?: "") else ""
                    val bName = if (bNameCol >= 0) (cursor.getString(bNameCol) ?: "") else ""

                    list.add(
                        hashMapOf(
                            "id" to id.toString(),
                            "uri" to itemUri,
                            "displayName" to displayName,
                            "mimeType" to mime,
                            "size" to size,
                            "durationMs" to durMs,
                            "width" to w,
                            "height" to h,
                            "bucketId" to bId,
                            "bucketName" to bName,
                            "isVideo" to isVideo
                        )
                    )
                    count++
                }
            }
        } catch (_: Throwable) {
        }
        return list
    }

    private fun loadThumbnailBytes(context: Context, uriStr: String, isVideo: Boolean, size: Int): ByteArray? {
        var bmp: Bitmap? = null
        return try {
            val uri = Uri.parse(uriStr)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                bmp = context.contentResolver.loadThumbnail(uri, Size(size, size), null)
            } else {
                val id = ContentUris.parseId(uri)
                @Suppress("DEPRECATION")
                bmp = if (isVideo) {
                    MediaStore.Video.Thumbnails.getThumbnail(
                        context.contentResolver,
                        id,
                        MediaStore.Video.Thumbnails.MINI_KIND,
                        null
                    )
                } else {
                    MediaStore.Images.Thumbnails.getThumbnail(
                        context.contentResolver,
                        id,
                        MediaStore.Images.Thumbnails.MINI_KIND,
                        null
                    )
                }
            }
            if (bmp == null) return null
            val baos = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.JPEG, 76, baos)
            baos.toByteArray()
        } catch (_: Throwable) {
            null
        } finally {
            try {
                bmp?.recycle()
            } catch (_: Throwable) {
            }
        }
    }

    private fun queryAudio(context: Context, limit: Int, offset: Int, query: String): List<Map<String, Any>> {
        val list = ArrayList<Map<String, Any>>()
        val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.MIME_TYPE
        )
        val trimmed = query.trim().lowercase()
        val sort = "${MediaStore.Audio.Media.DATE_ADDED} DESC"
        try {
            context.contentResolver.query(uri, projection, "${MediaStore.Audio.Media.IS_MUSIC}!=0", null, sort)?.use { cursor ->
                val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                val titleCol = cursor.getColumnIndex(MediaStore.Audio.Media.TITLE)
                val artistCol = cursor.getColumnIndex(MediaStore.Audio.Media.ARTIST)
                val durCol = cursor.getColumnIndex(MediaStore.Audio.Media.DURATION)
                val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
                val mimeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.MIME_TYPE)

                var skipped = 0
                while (list.size < limit && cursor.moveToNext()) {
                    val id = cursor.getLong(idCol)
                    val displayName = cursor.getString(nameCol) ?: "audio_$id.mp3"
                    val title = if (titleCol >= 0) (cursor.getString(titleCol) ?: "") else ""
                    val artist = if (artistCol >= 0) (cursor.getString(artistCol) ?: "") else ""
                    if (trimmed.isNotEmpty()) {
                        val hay = "$displayName $title $artist".lowercase()
                        if (!hay.contains(trimmed)) continue
                    }
                    if (skipped < offset) {
                        skipped++
                        continue
                    }
                    val itemUri = ContentUris.withAppendedId(uri, id).toString()
                    val durMs = if (durCol >= 0) cursor.getLong(durCol) else 0L
                    val size = cursor.getLong(sizeCol)
                    val mime = cursor.getString(mimeCol) ?: "audio/mpeg"
                    list.add(
                        hashMapOf(
                            "id" to id.toString(),
                            "uri" to itemUri,
                            "displayName" to displayName,
                            "title" to title,
                            "artist" to artist,
                            "durationMs" to durMs,
                            "size" to size,
                            "mimeType" to mime
                        )
                    )
                }
            }
        } catch (_: Throwable) {
        }
        return list
    }

    private fun readUriBytes(context: Context, uriStr: String, maxBytes: Int): ByteArray? {
        return try {
            val uri = Uri.parse(uriStr)
            context.contentResolver.openInputStream(uri)?.use { input ->
                val baos = ByteArrayOutputStream()
                val buf = ByteArray(16384)
                var total = 0
                while (true) {
                    val n = input.read(buf)
                    if (n <= 0) break
                    total += n
                    if (total > maxBytes) return null
                    baos.write(buf, 0, n)
                }
                baos.toByteArray()
            }
        } catch (_: Throwable) {
            null
        }
    }

    private fun saveImage(context: Context, bytes: ByteArray, fileName: String): Boolean {
        return try {
            val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, safeName)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
                    put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/NovaRoom")
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
                val resolver = context.contentResolver
                val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values) ?: return false
                resolver.openOutputStream(uri)?.use { out ->
                    out.write(bytes)
                    out.flush()
                } ?: return false
                values.clear()
                values.put(MediaStore.Images.Media.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
                true
            } else {
                @Suppress("DEPRECATION")
                val picturesDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES)
                val targetDir = File(picturesDir, "NovaRoom")
                if (!targetDir.exists()) {
                    targetDir.mkdirs()
                }
                val file = File(targetDir, safeName)
                FileOutputStream(file).use { out ->
                    out.write(bytes)
                    out.flush()
                }
                MediaScannerConnection.scanFile(context, arrayOf(file.absolutePath), arrayOf("image/jpeg"), null)
                true
            }
        } catch (_: Throwable) {
            false
        }
    }
}
