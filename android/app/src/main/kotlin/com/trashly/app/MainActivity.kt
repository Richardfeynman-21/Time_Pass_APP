package com.trashly.app

import android.content.Intent
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private val oauthChannelName = "com.trashly.app/oauth"
    private val audioFilterChannelName = "com.trashly.app/audio_filter"
    private var oauthChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        oauthChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            oauthChannelName,
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "openBrowser" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.error("INVALID_URL", "Missing OAuth URL", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addCategory(Intent.CATEGORY_BROWSABLE)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("LAUNCH_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            audioFilterChannelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "encodeWavToM4a" -> {
                    val wavPath = call.argument<String>("wavPath")
                    val outPath = call.argument<String>("outPath")
                    if (wavPath.isNullOrBlank() || outPath.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Missing wavPath or outPath", null)
                        return@setMethodCallHandler
                    }
                    thread {
                        try {
                            encodeWavToM4a(wavPath, outPath)
                            Handler(Looper.getMainLooper()).post { result.success(outPath) }
                        } catch (e: Exception) {
                            Handler(Looper.getMainLooper()).post {
                                result.error("ENCODE_FAILED", e.message, null)
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun encodeWavToM4a(wavPath: String, outPath: String) {
        val wavFile = File(wavPath)
        if (!wavFile.exists() || wavFile.length() < 44L) {
            throw IllegalArgumentException("Invalid WAV input")
        }

        var sampleRate = 44100
        var channels = 1
        var dataOffset = 44L
        var dataSize = wavFile.length() - 44L

        RandomAccessFile(wavFile, "r").use { raf ->
            val header = ByteArray(12)
            raf.readFully(header)
            var pos = 12L
            val len = raf.length()
            val chunkHdr = ByteArray(8)
            while (pos + 8L <= len) {
                raf.seek(pos)
                raf.readFully(chunkHdr)
                val id = String(chunkHdr, 0, 4, Charsets.US_ASCII)
                val size = ByteBuffer.wrap(chunkHdr, 4, 4).order(ByteOrder.LITTLE_ENDIAN).int.toLong() and 0xFFFFFFFFL
                val bodyPos = pos + 8L
                if (id == "fmt " && size >= 16L && bodyPos + 16L <= len) {
                    val fmt = ByteArray(16)
                    raf.readFully(fmt)
                    val bb = ByteBuffer.wrap(fmt).order(ByteOrder.LITTLE_ENDIAN)
                    bb.short // audioFormat
                    channels = bb.short.toInt().coerceAtLeast(1)
                    sampleRate = bb.int.coerceAtLeast(8000)
                } else if (id == "data") {
                    dataOffset = bodyPos
                    dataSize = minOf(size, len - bodyPos)
                    break
                }
                pos = bodyPos + size + if ((size and 1L) != 0L) 1L else 0L
            }

            val format = MediaFormat.createAudioFormat(
                MediaFormat.MIMETYPE_AUDIO_AAC,
                sampleRate,
                channels,
            ).apply {
                setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                setInteger(MediaFormat.KEY_BIT_RATE, 64000)
                setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)
            }

            val outFile = File(outPath)
            outFile.parentFile?.mkdirs()
            if (outFile.exists()) outFile.delete()

            val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
            val muxer = MediaMuxer(outPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            var trackIndex = -1
            var muxerStarted = false

            try {
                codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                codec.start()

                raf.seek(dataOffset)
                var remaining = dataSize
                var inputDone = false
                var outputDone = false
                var totalSamplesRead = 0L
                val bufferInfo = MediaCodec.BufferInfo()
                val chunkBuf = ByteArray(8192)
                val bytesPerFrame = channels * 2

                while (!outputDone) {
                    if (!inputDone) {
                        val inIdx = codec.dequeueInputBuffer(10_000L)
                        if (inIdx >= 0) {
                            val inBuf = codec.getInputBuffer(inIdx)!!
                            inBuf.clear()
                            if (remaining <= 0L) {
                                codec.queueInputBuffer(
                                    inIdx,
                                    0,
                                    0,
                                    (totalSamplesRead * 1_000_000L) / sampleRate,
                                    MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                                )
                                inputDone = true
                            } else {
                                val toRead = minOf(remaining, minOf(inBuf.capacity().toLong(), chunkBuf.size.toLong())).toInt()
                                val read = raf.read(chunkBuf, 0, toRead)
                                if (read <= 0) {
                                    codec.queueInputBuffer(
                                        inIdx,
                                        0,
                                        0,
                                        (totalSamplesRead * 1_000_000L) / sampleRate,
                                        MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                                    )
                                    inputDone = true
                                } else {
                                    inBuf.put(chunkBuf, 0, read)
                                    val ptsUs = (totalSamplesRead * 1_000_000L) / sampleRate
                                    totalSamplesRead += (read / bytesPerFrame).toLong()
                                    remaining -= read.toLong()
                                    codec.queueInputBuffer(inIdx, 0, read, ptsUs, 0)
                                }
                            }
                        }
                    }

                    val outIdx = codec.dequeueOutputBuffer(bufferInfo, 10_000L)
                    when {
                        outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            trackIndex = muxer.addTrack(codec.outputFormat)
                            muxer.start()
                            muxerStarted = true
                        }
                        outIdx >= 0 -> {
                            val outBuf = codec.getOutputBuffer(outIdx)!!
                            if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0 &&
                                bufferInfo.size > 0 &&
                                muxerStarted
                            ) {
                                outBuf.position(bufferInfo.offset)
                                outBuf.limit(bufferInfo.offset + bufferInfo.size)
                                muxer.writeSampleData(trackIndex, outBuf, bufferInfo)
                            }
                            codec.releaseOutputBuffer(outIdx, false)
                            if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                                outputDone = true
                            }
                        }
                    }
                }
            } finally {
                try {
                    codec.stop()
                } catch (_: Exception) {}
                try {
                    codec.release()
                } catch (_: Exception) {}
                try {
                    if (muxerStarted) muxer.stop()
                } catch (_: Exception) {}
                try {
                    muxer.release()
                } catch (_: Exception) {}
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        val uri = intent.data
        if (uri != null && uri.scheme == "trashly") {
            oauthChannel?.invokeMethod("onDeepLink", uri.toString())
            // Strip the custom-scheme URI before forwarding to FlutterActivity so
            // GoRouter does not treat /callback?session_id=... as an app route.
            val sanitized = Intent(intent).apply { data = null }
            super.onNewIntent(sanitized)
            setIntent(sanitized)
            return
        }
        super.onNewIntent(intent)
        setIntent(intent)
    }
}
