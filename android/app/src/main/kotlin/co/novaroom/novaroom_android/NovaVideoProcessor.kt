package co.novaroom.novaroom_android

import android.content.Context
import android.graphics.Bitmap
import android.graphics.SurfaceTexture
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.net.Uri
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLExt
import android.opengl.EGLSurface
import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.os.Build
import android.view.Surface
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

object NovaVideoProcessor {

    fun copyUriToTempFile(context: Context, uriStr: String): String? {
        return try {
            val uri = Uri.parse(uriStr)
            if (uri.scheme == "file" && !uri.path.isNullOrEmpty()) {
                val f = File(uri.path!!)
                if (f.exists()) return f.absolutePath
            }
            val outFile = File(context.cacheDir, "nova_vid_src_${System.currentTimeMillis()}.mp4")
            context.contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(outFile).use { output ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(buf)
                        if (n <= 0) break
                        output.write(buf, 0, n)
                    }
                    output.flush()
                }
            } ?: return null
            if (outFile.exists() && outFile.length() > 0L) outFile.absolutePath else null
        } catch (_: Throwable) {
            null
        }
    }

    fun getVideoTimelineFrames(
        context: Context,
        sourcePathOrUri: String,
        count: Int,
        targetWidth: Int,
        targetHeight: Int
    ): List<ByteArray> {
        val out = ArrayList<ByteArray>(count)
        val retriever = MediaMetadataRetriever()
        try {
            if (sourcePathOrUri.startsWith("content://") || sourcePathOrUri.startsWith("file://")) {
                retriever.setDataSource(context, Uri.parse(sourcePathOrUri))
            } else {
                retriever.setDataSource(sourcePathOrUri)
            }
            val durationMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull() ?: 0L
            if (durationMs <= 0L || count <= 0) return out

            val safeW = max(24, targetWidth)
            val safeH = max(24, targetHeight)
            val stepUs = (durationMs * 1000L) / count.toLong()

            for (i in 0 until count) {
                val timeUs = min(durationMs * 1000L - 1000L, max(0L, i * stepUs + stepUs / 2L))
                val rawBmp: Bitmap? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                    retriever.getScaledFrameAtTime(
                        timeUs,
                        MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                        safeW * 2,
                        safeH * 2
                    )
                } else {
                    retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                }
                if (rawBmp != null) {
                    val cropped = centerCropBitmap(rawBmp, safeW, safeH)
                    if (cropped !== rawBmp) rawBmp.recycle()
                    val baos = ByteArrayOutputStream()
                    cropped.compress(Bitmap.CompressFormat.JPEG, 72, baos)
                    cropped.recycle()
                    out.add(baos.toByteArray())
                }
            }
        } catch (_: Throwable) {
        } finally {
            try {
                retriever.release()
            } catch (_: Throwable) {
            }
        }
        return out
    }

    fun exportEditedVideo(
        context: Context,
        inputPath: String,
        startMs: Long,
        endMs: Long,
        cropLeft: Float,
        cropTop: Float,
        cropRight: Float,
        cropBottom: Float
    ): Map<String, Any?> {
        val retriever = MediaMetadataRetriever()
        var durationMs = 0L
        var rawWidth = 0
        var rawHeight = 0
        var rotation = 0
        try {
            retriever.setDataSource(inputPath)
            durationMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull() ?: 0L
            rawWidth = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                ?.toIntOrNull() ?: 0
            rawHeight = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                ?.toIntOrNull() ?: 0
            rotation = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)
                ?.toIntOrNull() ?: 0
        } catch (_: Throwable) {
        } finally {
            try {
                retriever.release()
            } catch (_: Throwable) {
            }
        }

        val safeStartMs = max(0L, startMs)
        val safeEndMs = if (durationMs > 0L) min(durationMs, max(safeStartMs + 200L, endMs)) else max(safeStartMs + 200L, endMs)
        val cL = cropLeft.coerceIn(0f, 0.95f)
        val cT = cropTop.coerceIn(0f, 0.95f)
        val cR = cropRight.coerceIn(cL + 0.05f, 1f)
        val cB = cropBottom.coerceIn(cT + 0.05f, 1f)

        val isTrimmed = safeStartMs > 60L || (durationMs > 0L && safeEndMs < durationMs - 60L)
        val isCropped = cL > 0.005f || cT > 0.005f || cR < 0.995f || cB < 0.995f

        val outFile = File(context.cacheDir, "nova_vid_out_${System.currentTimeMillis()}.mp4")

        val exportedPath: String = if (!isTrimmed && !isCropped) {
            inputPath
        } else if (!isCropped) {
            remuxTrimOnly(inputPath, outFile, safeStartMs * 1000L, safeEndMs * 1000L, rotation)
            outFile.absolutePath
        } else {
            val displayW = if (rotation == 90 || rotation == 270) rawHeight else rawWidth
            val displayH = if (rotation == 90 || rotation == 270) rawWidth else rawHeight
            transcodeCropAndTrim(
                inputPath = inputPath,
                outputFile = outFile,
                startUs = safeStartMs * 1000L,
                endUs = safeEndMs * 1000L,
                rotation = rotation,
                displayWidth = max(16, displayW),
                displayHeight = max(16, displayH),
                cropLeft = cL,
                cropTop = cT,
                cropRight = cR,
                cropBottom = cB
            )
            outFile.absolutePath
        }

        val thumbBytes = extractCroppedThumbnail(
            path = exportedPath,
            timeUs = if (exportedPath == inputPath) safeStartMs * 1000L else 0L
        )
        val finalDurationMs = max(200L, safeEndMs - safeStartMs)

        return hashMapOf(
            "path" to exportedPath,
            "durationMs" to finalDurationMs.toInt(),
            "thumbnail" to thumbBytes,
            "wasEdited" to (isTrimmed || isCropped)
        )
    }

    private fun extractCroppedThumbnail(path: String, timeUs: Long): ByteArray? {
        val r = MediaMetadataRetriever()
        return try {
            r.setDataSource(path)
            val bmp = r.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC) ?: return null
            val scaled = centerCropBitmap(bmp, 320, 320)
            if (scaled !== bmp) bmp.recycle()
            val baos = ByteArrayOutputStream()
            scaled.compress(Bitmap.CompressFormat.JPEG, 82, baos)
            scaled.recycle()
            baos.toByteArray()
        } catch (_: Throwable) {
            null
        } finally {
            try {
                r.release()
            } catch (_: Throwable) {
            }
        }
    }

    private fun remuxTrimOnly(
        inputPath: String,
        outputFile: File,
        startUs: Long,
        endUs: Long,
        rotation: Int
    ) {
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        try {
            extractor.setDataSource(inputPath)
            val trackCount = extractor.trackCount
            muxer = MediaMuxer(outputFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            if (rotation != 0) {
                muxer.setOrientationHint(rotation)
            }

            val indexMap = HashMap<Int, Int>(trackCount)
            var maxBufSize = 256 * 1024
            for (i in 0 until trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("video/") || mime.startsWith("audio/")) {
                    extractor.selectTrack(i)
                    val dstIdx = muxer.addTrack(fmt)
                    indexMap[i] = dstIdx
                    if (fmt.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                        maxBufSize = max(maxBufSize, fmt.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE))
                    }
                }
            }
            muxer.start()

            val buf = ByteBuffer.allocate(maxBufSize)
            val info = MediaCodec.BufferInfo()
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            var firstPtsUs = -1L
            while (true) {
                info.offset = 0
                info.size = extractor.readSampleData(buf, 0)
                if (info.size < 0) break
                val sampleTimeUs = extractor.sampleTime
                if (sampleTimeUs > endUs) break
                val srcTrack = extractor.sampleTrackIndex
                val dstTrack = indexMap[srcTrack]
                if (dstTrack != null) {
                    if (firstPtsUs < 0L) {
                        firstPtsUs = min(startUs, sampleTimeUs)
                    }
                    info.presentationTimeUs = max(0L, sampleTimeUs - firstPtsUs)
                    info.flags = extractor.sampleFlags
                    muxer.writeSampleData(dstTrack, buf, info)
                }
                extractor.advance()
            }
        } finally {
            try {
                muxer?.stop()
            } catch (_: Throwable) {
            }
            try {
                muxer?.release()
            } catch (_: Throwable) {
            }
            try {
                extractor.release()
            } catch (_: Throwable) {
            }
        }
    }

    private fun transcodeCropAndTrim(
        inputPath: String,
        outputFile: File,
        startUs: Long,
        endUs: Long,
        rotation: Int,
        displayWidth: Int,
        displayHeight: Int,
        cropLeft: Float,
        cropTop: Float,
        cropRight: Float,
        cropBottom: Float
    ) {
        val rawCropW = (displayWidth * (cropRight - cropLeft)).roundToInt()
        val rawCropH = (displayHeight * (cropBottom - cropTop)).roundToInt()
        var outW = max(16, (rawCropW / 2) * 2)
        var outH = max(16, (rawCropH / 2) * 2)
        val maxDim = 1280
        if (outW > maxDim || outH > maxDim) {
            val scale = min(maxDim.toFloat() / outW, maxDim.toFloat() / outH)
            outW = max(16, ((outW * scale).roundToInt() / 2) * 2)
            outH = max(16, ((outH * scale).roundToInt() / 2) * 2)
        }

        val extractor = MediaExtractor()
        var audioExtractor: MediaExtractor? = null
        var decoder: MediaCodec? = null
        var encoder: MediaCodec? = null
        var muxer: MediaMuxer? = null
        var eglHelper: EglCropRenderer? = null

        try {
            extractor.setDataSource(inputPath)
            var videoTrackIndex = -1
            var audioTrackIndex = -1
            var videoFormat: MediaFormat? = null
            var audioFormat: MediaFormat? = null

            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
                if (videoTrackIndex < 0 && mime.startsWith("video/")) {
                    videoTrackIndex = i
                    videoFormat = fmt
                } else if (audioTrackIndex < 0 && mime.startsWith("audio/")) {
                    audioTrackIndex = i
                    audioFormat = fmt
                }
            }
            if (videoTrackIndex < 0 || videoFormat == null) {
                throw IllegalStateException("No video track found")
            }

            val encFormat = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, outW, outH).apply {
                setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
                val bitrate = max(1_200_000, min(6_000_000, outW * outH * 4))
                setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
                setInteger(MediaFormat.KEY_FRAME_RATE, 30)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
            }

            encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
            encoder.configure(encFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            val encoderInputSurface = encoder.createInputSurface()
            encoder.start()

            eglHelper = EglCropRenderer(
                encoderSurface = encoderInputSurface,
                rotation = rotation,
                cropLeft = cropLeft,
                cropTop = cropTop,
                cropRight = cropRight,
                cropBottom = cropBottom
            )

            val videoMime = videoFormat.getString(MediaFormat.KEY_MIME)!!
            decoder = MediaCodec.createDecoderByType(videoMime)
            decoder.configure(videoFormat, eglHelper.decoderSurface, null, 0)
            decoder.start()

            muxer = MediaMuxer(outputFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            var muxerVideoTrack = -1
            var muxerAudioTrack = -1
            var muxerStarted = false

            extractor.selectTrack(videoTrackIndex)
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            val decInfo = MediaCodec.BufferInfo()
            val encInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var decoderDone = false
            var encoderDone = false
            var basePtsUs = -1L

            while (!encoderDone) {
                if (!inputDone) {
                    val inIdx = decoder.dequeueInputBuffer(10_000)
                    if (inIdx >= 0) {
                        val inBuf = decoder.getInputBuffer(inIdx)!!
                        val sampleSize = extractor.readSampleData(inBuf, 0)
                        if (sampleSize < 0) {
                            decoder.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            val pts = extractor.sampleTime
                            if (pts > endUs) {
                                decoder.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                inputDone = true
                            } else {
                                decoder.queueInputBuffer(inIdx, 0, sampleSize, pts, 0)
                                extractor.advance()
                            }
                        }
                    }
                }

                if (!decoderDone) {
                    val outIdx = decoder.dequeueOutputBuffer(decInfo, 10_000)
                    if (outIdx >= 0) {
                        val doRender = decInfo.size > 0 && decInfo.presentationTimeUs >= startUs
                        decoder.releaseOutputBuffer(outIdx, doRender)
                        if (doRender) {
                            if (basePtsUs < 0L) basePtsUs = decInfo.presentationTimeUs
                            val relPtsUs = max(0L, decInfo.presentationTimeUs - basePtsUs)
                            eglHelper.awaitAndDrawFrame(relPtsUs * 1000L)
                        }
                        if ((decInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            decoderDone = true
                            encoder.signalEndOfInputStream()
                        }
                    }
                }

                while (true) {
                    val encIdx = encoder.dequeueOutputBuffer(encInfo, 5_000)
                    if (encIdx == MediaCodec.INFO_TRY_AGAIN_LATER) {
                        break
                    } else if (encIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        if (!muxerStarted) {
                            muxerVideoTrack = muxer.addTrack(encoder.outputFormat)
                            if (audioTrackIndex >= 0 && audioFormat != null) {
                                muxerAudioTrack = muxer.addTrack(audioFormat)
                            }
                            muxer.start()
                            muxerStarted = true
                        }
                    } else if (encIdx >= 0) {
                        val outBuf = encoder.getOutputBuffer(encIdx)!!
                        if ((encInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                            encInfo.size = 0
                        }
                        if (encInfo.size > 0 && muxerStarted) {
                            outBuf.position(encInfo.offset)
                            outBuf.limit(encInfo.offset + encInfo.size)
                            muxer.writeSampleData(muxerVideoTrack, outBuf, encInfo)
                        }
                        encoder.releaseOutputBuffer(encIdx, false)
                        if ((encInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            encoderDone = true
                            break
                        }
                    }
                }
            }

            if (muxerStarted && muxerAudioTrack >= 0 && audioTrackIndex >= 0) {
                audioExtractor = MediaExtractor()
                audioExtractor.setDataSource(inputPath)
                audioExtractor.selectTrack(audioTrackIndex)
                audioExtractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
                val audioBuf = ByteBuffer.allocate(256 * 1024)
                val audioInfo = MediaCodec.BufferInfo()
                while (true) {
                    audioInfo.offset = 0
                    audioInfo.size = audioExtractor.readSampleData(audioBuf, 0)
                    if (audioInfo.size < 0) break
                    val pts = audioExtractor.sampleTime
                    if (pts > endUs) break
                    if (pts >= startUs) {
                        audioInfo.presentationTimeUs = pts - startUs
                        audioInfo.flags = audioExtractor.sampleFlags
                        muxer.writeSampleData(muxerAudioTrack, audioBuf, audioInfo)
                    }
                    audioExtractor.advance()
                }
            }
        } finally {
            try {
                decoder?.stop()
            } catch (_: Throwable) {
            }
            try {
                decoder?.release()
            } catch (_: Throwable) {
            }
            try {
                encoder?.stop()
            } catch (_: Throwable) {
            }
            try {
                encoder?.release()
            } catch (_: Throwable) {
            }
            try {
                eglHelper?.release()
            } catch (_: Throwable) {
            }
            try {
                muxer?.stop()
            } catch (_: Throwable) {
            }
            try {
                muxer?.release()
            } catch (_: Throwable) {
            }
            try {
                extractor.release()
            } catch (_: Throwable) {
            }
            try {
                audioExtractor?.release()
            } catch (_: Throwable) {
            }
        }
    }

    private fun centerCropBitmap(src: Bitmap, targetW: Int, targetH: Int): Bitmap {
        val sw = src.width
        val sh = src.height
        if (sw <= 0 || sh <= 0) return src
        val scale = max(targetW.toFloat() / sw, targetH.toFloat() / sh)
        val scaledW = max(targetW, (sw * scale).roundToInt())
        val scaledH = max(targetH, (sh * scale).roundToInt())
        val scaled = Bitmap.createScaledBitmap(src, scaledW, scaledH, true)
        val x = max(0, (scaledW - targetW) / 2)
        val y = max(0, (scaledH - targetH) / 2)
        val cropped = Bitmap.createBitmap(
            scaled,
            x,
            y,
            min(targetW, scaledW - x),
            min(targetH, scaledH - y)
        )
        if (scaled !== src && scaled !== cropped) {
            scaled.recycle()
        }
        return cropped
    }

    private class EglCropRenderer(
        private val encoderSurface: Surface,
        rotation: Int,
        cropLeft: Float,
        cropTop: Float,
        cropRight: Float,
        cropBottom: Float
    ) : SurfaceTexture.OnFrameAvailableListener {

        private var eglDisplay: EGLDisplay = EGL14.EGL_NO_DISPLAY
        private var eglContext: EGLContext = EGL14.EGL_NO_CONTEXT
        private var eglSurface: EGLSurface = EGL14.EGL_NO_SURFACE
        private var textureId = 0
        private var program = 0
        private var stMatrixLoc = 0
        private var posLoc = 0
        private var texLoc = 0
        private val stMatrix = FloatArray(16)
        private val surfaceTexture: SurfaceTexture
        val decoderSurface: Surface
        private val frameSync = Object()
        private var frameAvailable = false
        private val vertexBuffer: FloatBuffer

        init {
            eglDisplay = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
            val version = IntArray(2)
            EGL14.eglInitialize(eglDisplay, version, 0, version, 1)

            val attribList = intArrayOf(
                EGL14.EGL_RED_SIZE, 8,
                EGL14.EGL_GREEN_SIZE, 8,
                EGL14.EGL_BLUE_SIZE, 8,
                EGL14.EGL_ALPHA_SIZE, 8,
                EGL14.EGL_RENDERABLE_TYPE, EGL14.EGL_OPENGL_ES2_BIT,
                0x3142, 1,
                EGL14.EGL_NONE
            )
            val configs = arrayOfNulls<EGLConfig>(1)
            val numConfigs = IntArray(1)
            EGL14.eglChooseConfig(eglDisplay, attribList, 0, configs, 0, 1, numConfigs, 0)
            val ctxAttribs = intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, EGL14.EGL_NONE)
            eglContext = EGL14.eglCreateContext(eglDisplay, configs[0], EGL14.EGL_NO_CONTEXT, ctxAttribs, 0)
            val surfAttribs = intArrayOf(EGL14.EGL_NONE)
            eglSurface = EGL14.eglCreateWindowSurface(eglDisplay, configs[0], encoderSurface, surfAttribs, 0)
            EGL14.eglMakeCurrent(eglDisplay, eglSurface, eglSurface, eglContext)

            val texIds = IntArray(1)
            GLES20.glGenTextures(1, texIds, 0)
            textureId = texIds[0]
            GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, textureId)
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_LINEAR)
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_MAG_FILTER, GLES20.GL_LINEAR)
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_CLAMP_TO_EDGE)
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES20.GL_TEXTURE_WRAP_T, GLES20.GL_CLAMP_TO_EDGE)

            val vShader = """
                attribute vec4 aPosition;
                attribute vec4 aTextureCoord;
                uniform mat4 uSTMatrix;
                varying vec2 vTextureCoord;
                void main() {
                    gl_Position = aPosition;
                    vTextureCoord = (uSTMatrix * aTextureCoord).xy;
                }
            """.trimIndent()
            val fShader = """
                #extension GL_OES_EGL_image_external : require
                precision mediump float;
                varying vec2 vTextureCoord;
                uniform samplerExternalOES sTexture;
                void main() {
                    gl_FragColor = texture2D(sTexture, vTextureCoord);
                }
            """.trimIndent()
            program = createProgram(vShader, fShader)
            posLoc = GLES20.glGetAttribLocation(program, "aPosition")
            texLoc = GLES20.glGetAttribLocation(program, "aTextureCoord")
            stMatrixLoc = GLES20.glGetUniformLocation(program, "uSTMatrix")

            val verts = buildVertices(rotation, cropLeft, cropTop, cropRight, cropBottom)
            vertexBuffer = ByteBuffer.allocateDirect(verts.size * 4)
                .order(ByteOrder.nativeOrder())
                .asFloatBuffer()
                .apply {
                    put(verts)
                    position(0)
                }

            surfaceTexture = SurfaceTexture(textureId)
            surfaceTexture.setOnFrameAvailableListener(this)
            decoderSurface = Surface(surfaceTexture)
        }

        private fun buildVertices(
            rotation: Int,
            cropL: Float,
            cropT: Float,
            cropR: Float,
            cropB: Float
        ): FloatArray {
            fun toNdcX(dx: Float): Float = ((dx - cropL) / (cropR - cropL)) * 2f - 1f
            fun toNdcY(dy: Float): Float = 1f - ((dy - cropT) / (cropB - cropT)) * 2f

            fun mapCorner(u: Float, v: Float): Pair<Float, Float> {
                val rawX = u
                val rawY = 1f - v
                val (dx, dy) = when ((rotation % 360 + 360) % 360) {
                    90 -> Pair(1f - rawY, rawX)
                    180 -> Pair(1f - rawX, 1f - rawY)
                    270 -> Pair(rawY, 1f - rawX)
                    else -> Pair(rawX, rawY)
                }
                return Pair(toNdcX(dx), toNdcY(dy))
            }

            val bl = mapCorner(0f, 0f)
            val br = mapCorner(1f, 0f)
            val tl = mapCorner(0f, 1f)
            val tr = mapCorner(1f, 1f)

            return floatArrayOf(
                bl.first, bl.second, 0f, 0f,
                br.first, br.second, 1f, 0f,
                tl.first, tl.second, 0f, 1f,
                tr.first, tr.second, 1f, 1f
            )
        }

        override fun onFrameAvailable(st: SurfaceTexture?) {
            synchronized(frameSync) {
                frameAvailable = true
                frameSync.notifyAll()
            }
        }

        fun awaitAndDrawFrame(ptsNs: Long) {
            synchronized(frameSync) {
                var attempts = 0
                while (!frameAvailable && attempts < 20) {
                    frameSync.wait(100)
                    attempts++
                }
                frameAvailable = false
            }
            surfaceTexture.updateTexImage()
            surfaceTexture.getTransformMatrix(stMatrix)

            GLES20.glClearColor(0f, 0f, 0f, 1f)
            GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)
            GLES20.glUseProgram(program)

            vertexBuffer.position(0)
            GLES20.glVertexAttribPointer(posLoc, 2, GLES20.GL_FLOAT, false, 16, vertexBuffer)
            GLES20.glEnableVertexAttribArray(posLoc)

            vertexBuffer.position(2)
            GLES20.glVertexAttribPointer(texLoc, 2, GLES20.GL_FLOAT, false, 16, vertexBuffer)
            GLES20.glEnableVertexAttribArray(texLoc)

            GLES20.glUniformMatrix4fv(stMatrixLoc, 1, false, stMatrix, 0)
            GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
            GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, textureId)
            GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)

            EGLExt.eglPresentationTimeANDROID(eglDisplay, eglSurface, ptsNs)
            EGL14.eglSwapBuffers(eglDisplay, eglSurface)
        }

        fun release() {
            try {
                decoderSurface.release()
                surfaceTexture.release()
            } catch (_: Throwable) {
            }
            if (eglDisplay !== EGL14.EGL_NO_DISPLAY) {
                EGL14.eglMakeCurrent(eglDisplay, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
                EGL14.eglDestroySurface(eglDisplay, eglSurface)
                EGL14.eglDestroyContext(eglDisplay, eglContext)
                EGL14.eglReleaseThread()
                EGL14.eglTerminate(eglDisplay)
            }
            eglDisplay = EGL14.EGL_NO_DISPLAY
            eglContext = EGL14.EGL_NO_CONTEXT
            eglSurface = EGL14.EGL_NO_SURFACE
            encoderSurface.release()
        }

        private fun createProgram(vSource: String, fSource: String): Int {
            val vs = compileShader(GLES20.GL_VERTEX_SHADER, vSource)
            val fs = compileShader(GLES20.GL_FRAGMENT_SHADER, fSource)
            val prog = GLES20.glCreateProgram()
            GLES20.glAttachShader(prog, vs)
            GLES20.glAttachShader(prog, fs)
            GLES20.glLinkProgram(prog)
            return prog
        }

        private fun compileShader(type: Int, src: String): Int {
            val shader = GLES20.glCreateShader(type)
            GLES20.glShaderSource(shader, src)
            GLES20.glCompileShader(shader)
            return shader
        }
    }
}
