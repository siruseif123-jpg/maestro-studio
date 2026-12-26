package app.maestro.maestro

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Turns one of Maestro's own WAV files into an AAC/M4A file with the encoder
 * that ships inside Android itself. No third-party codec library is bundled,
 * so there is no extra licence to honour.
 *
 * The WAV files Maestro writes are plain PCM 16-bit with a standard 44-byte
 * header, but the chunk walk below reads whatever header is there instead of
 * assuming an offset.
 */
class M4aEncoder {

    fun encode(wavPath: String, outPath: String, bitRate: Int): String {
        val header = readHeader(wavPath)
        val format = MediaFormat.createAudioFormat(
            MediaFormat.MIMETYPE_AUDIO_AAC,
            header.sampleRate,
            header.channels
        )
        format.setInteger(
            MediaFormat.KEY_AAC_PROFILE,
            MediaCodecInfo.CodecProfileLevel.AACObjectLC
        )
        format.setInteger(MediaFormat.KEY_BIT_RATE, bitRate)
        format.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 16384)

        val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        codec.start()

        val muxer = MediaMuxer(outPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var trackIndex = -1
        var muxerStarted = false
        var presentationTimeUs = 0L
        val bufferInfo = MediaCodec.BufferInfo()
        val bytesPerFrame = header.channels * 2
        var finished = false
        var inputDone = false

        RandomAccessFile(File(wavPath), "r").use { raf ->
            raf.seek(header.dataOffset)
            var remaining = header.dataLength
            while (!finished) {
                val inIndex = codec.dequeueInputBuffer(10_000)
                if (inIndex >= 0 && inputDone) {
                    codec.queueInputBuffer(
                        inIndex, 0, 0, presentationTimeUs,
                        MediaCodec.BUFFER_FLAG_END_OF_STREAM
                    )
                } else if (inIndex >= 0) {
                    val input = codec.getInputBuffer(inIndex)!!
                    input.clear()
                    val want = minOf(input.capacity(), 16384, remaining.toInt().coerceAtLeast(0))
                    val chunk = ByteArray(want)
                    val read = if (want > 0) raf.read(chunk, 0, want) else -1
                    if (read <= 0) {
                        inputDone = true
                        codec.queueInputBuffer(
                            inIndex, 0, 0, presentationTimeUs,
                            MediaCodec.BUFFER_FLAG_END_OF_STREAM
                        )
                    } else {
                        input.put(chunk, 0, read)
                        codec.queueInputBuffer(inIndex, 0, read, presentationTimeUs, 0)
                        presentationTimeUs += read.toLong() * 1_000_000L /
                            (header.sampleRate.toLong() * bytesPerFrame.toLong())
                        remaining -= read
                        if (remaining <= 0) {
                            inputDone = true
                            codec.queueInputBuffer(
                                inIndex, 0, 0, presentationTimeUs,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM
                            )
                        }
                    }
                }

                while (true) {
                    val outIndex = codec.dequeueOutputBuffer(bufferInfo, 0)
                    when {
                        outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            if (!muxerStarted) {
                                trackIndex = muxer.addTrack(codec.outputFormat)
                                muxer.start()
                                muxerStarted = true
                            }
                        }
                        outIndex >= 0 -> {
                            val out = codec.getOutputBuffer(outIndex)
                            if (out != null &&
                                bufferInfo.size > 0 &&
                                (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0 &&
                                muxerStarted
                            ) {
                                out.position(bufferInfo.offset)
                                out.limit(bufferInfo.offset + bufferInfo.size)
                                muxer.writeSampleData(trackIndex, out, bufferInfo)
                            }
                            codec.releaseOutputBuffer(outIndex, false)
                            if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                                finished = true
                                break
                            }
                        }
                        else -> break
                    }
                }
            }
        }

        try {
            codec.stop()
        } finally {
            codec.release()
            if (muxerStarted) {
                muxer.stop()
            }
            muxer.release()
        }
        return outPath
    }

    private class WavHeader(
        val sampleRate: Int,
        val channels: Int,
        val dataOffset: Long,
        val dataLength: Long
    )

    private fun readHeader(path: String): WavHeader {
        RandomAccessFile(File(path), "r").use { raf ->
            val head = ByteArray(12)
            raf.readFully(head)
            var sampleRate = 44100
            var channels = 2
            var offset = 12L
            var dataOffset = -1L
            var dataLength = 0L
            val four = ByteArray(4)
            val sizeBytes = ByteArray(4)
            while (offset + 8 <= raf.length()) {
                raf.seek(offset)
                raf.readFully(four)
                raf.readFully(sizeBytes)
                val id = String(four, Charsets.US_ASCII)
                val size = ByteBuffer.wrap(sizeBytes)
                    .order(ByteOrder.LITTLE_ENDIAN)
                    .int
                    .toLong() and 0xFFFFFFFFL
                if (id == "fmt ") {
                    val fmt = ByteArray(size.toInt().coerceAtMost(64))
                    raf.readFully(fmt)
                    val bb = ByteBuffer.wrap(fmt).order(ByteOrder.LITTLE_ENDIAN)
                    channels = bb.getShort(2).toInt()
                    sampleRate = bb.getInt(4)
                } else if (id == "data") {
                    dataOffset = offset + 8
                    dataLength = minOf(size, raf.length() - dataOffset)
                    break
                }
                offset += 8 + size + (size % 2)
            }
            if (dataOffset < 0) {
                throw IllegalArgumentException("مفيش داتا في الـWAV")
            }
            return WavHeader(sampleRate, channels, dataOffset, dataLength)
        }
    }
}
