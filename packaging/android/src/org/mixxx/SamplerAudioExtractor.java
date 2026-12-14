package org.mixxx;

import android.content.Context;
import android.media.MediaCodec;
import android.media.MediaExtractor;
import android.media.MediaFormat;
import android.net.Uri;
import android.os.ParcelFileDescriptor;
import java.io.BufferedOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.RandomAccessFile;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;

public final class SamplerAudioExtractor {
    private SamplerAudioExtractor() {}

    public static boolean extractAudioToWav(Context context, String sourceUriOrPath, String destWavPath) {
        if (sourceUriOrPath == null || sourceUriOrPath.isEmpty() || destWavPath == null || destWavPath.isEmpty()) {
            return false;
        }
        MediaExtractor extractor = new MediaExtractor();
        MediaCodec codec = null;
        ParcelFileDescriptor pfd = null;
        BufferedOutputStream wavOut = null;
        try {
            if (sourceUriOrPath.startsWith("content://") && context != null) {
                pfd = context.getContentResolver().openFileDescriptor(Uri.parse(sourceUriOrPath), "r");
                if (pfd == null) {
                    return false;
                }
                extractor.setDataSource(pfd.getFileDescriptor());
            } else {
                String path = sourceUriOrPath.startsWith("file://")
                        ? Uri.parse(sourceUriOrPath).getPath()
                        : sourceUriOrPath;
                extractor.setDataSource(path);
            }

            int audioTrackIndex = -1;
            MediaFormat audioFormat = null;
            for (int i = 0; i < extractor.getTrackCount(); i++) {
                MediaFormat fmt = extractor.getTrackFormat(i);
                String mime = fmt.getString(MediaFormat.KEY_MIME);
                if (mime != null && mime.startsWith("audio/")) {
                    audioTrackIndex = i;
                    audioFormat = fmt;
                    break;
                }
            }
            if (audioTrackIndex < 0 || audioFormat == null) {
                return false;
            }

            extractor.selectTrack(audioTrackIndex);
            String mime = audioFormat.getString(MediaFormat.KEY_MIME);
            int sampleRate = audioFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)
                    ? audioFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE) : 44100;
            int channels = audioFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)
                    ? audioFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT) : 2;

            File outFile = new File(destWavPath);
            File parent = outFile.getParentFile();
            if (parent != null && !parent.exists()) {
                parent.mkdirs();
            }
            wavOut = new BufferedOutputStream(new FileOutputStream(outFile, false), 65536);
            wavOut.write(buildWavHeader(sampleRate, channels, 0));

            codec = MediaCodec.createDecoderByType(mime);
            codec.configure(audioFormat, null, null, 0);
            codec.start();

            MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
            boolean sawInputEOS = false;
            boolean sawOutputEOS = false;
            long totalPcmBytes = 0;
            int idleIterations = 0;
            final long kMaxPcmBytes = 80L * 1024L * 1024L; // 80 MB safety cap (~7.5 min stereo 44.1kHz)
            final int kMaxIdleAfterInputEos = 200; // ~2s guard if codec drops EOS

            while (!sawOutputEOS && totalPcmBytes < kMaxPcmBytes) {
                if (!sawInputEOS) {
                    int inIdx = codec.dequeueInputBuffer(10000);
                    if (inIdx >= 0) {
                        ByteBuffer inBuf = codec.getInputBuffer(inIdx);
                        int sampleSize = extractor.readSampleData(inBuf, 0);
                        if (sampleSize < 0) {
                            codec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM);
                            sawInputEOS = true;
                        } else {
                            codec.queueInputBuffer(inIdx, 0, sampleSize, extractor.getSampleTime(), 0);
                            extractor.advance();
                        }
                    }
                }

                int outIdx = codec.dequeueOutputBuffer(info, 10000);
                if (outIdx >= 0) {
                    idleIterations = 0;
                    if ((info.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        sawOutputEOS = true;
                    }
                    if (info.size > 0) {
                        ByteBuffer outBuf = codec.getOutputBuffer(outIdx);
                        if (outBuf != null) {
                            byte[] chunk = new byte[info.size];
                            outBuf.position(info.offset);
                            outBuf.limit(info.offset + info.size);
                            outBuf.get(chunk);
                            wavOut.write(chunk);
                            totalPcmBytes += chunk.length;
                        }
                    }
                    codec.releaseOutputBuffer(outIdx, false);
                } else if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    idleIterations = 0;
                    MediaFormat newFmt = codec.getOutputFormat();
                    if (newFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                        sampleRate = newFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE);
                    }
                    if (newFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                        channels = newFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT);
                    }
                } else if (sawInputEOS) {
                    idleIterations++;
                    if (idleIterations >= kMaxIdleAfterInputEos) {
                        break;
                    }
                }
            }

            wavOut.flush();
            wavOut.close();
            wavOut = null;

            // Rewrite final WAV header with actual sampleRate, channels and PCM size
            try (RandomAccessFile raf = new RandomAccessFile(outFile, "rw")) {
                raf.seek(0);
                raf.write(buildWavHeader(sampleRate, channels, totalPcmBytes));
            }
            return totalPcmBytes > 0;
        } catch (Throwable t) {
            return false;
        } finally {
            if (codec != null) {
                try { codec.stop(); } catch (Throwable ignored) {}
                try { codec.release(); } catch (Throwable ignored) {}
            }
            try { extractor.release(); } catch (Throwable ignored) {}
            if (wavOut != null) {
                try { wavOut.close(); } catch (Throwable ignored) {}
            }
            if (pfd != null) {
                try { pfd.close(); } catch (Throwable ignored) {}
            }
        }
    }

    private static byte[] buildWavHeader(int sampleRate, int channels, long pcmDataBytes) throws IOException {
        int byteRate = sampleRate * channels * 2;
        int blockAlign = channels * 2;
        ByteBuffer hdr = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN);
        hdr.put("RIFF".getBytes("US-ASCII"));
        hdr.putInt((int) (36 + pcmDataBytes));
        hdr.put("WAVE".getBytes("US-ASCII"));
        hdr.put("fmt ".getBytes("US-ASCII"));
        hdr.putInt(16);
        hdr.putShort((short) 1); // PCM
        hdr.putShort((short) channels);
        hdr.putInt(sampleRate);
        hdr.putInt(byteRate);
        hdr.putShort((short) blockAlign);
        hdr.putShort((short) 16);
        hdr.put("data".getBytes("US-ASCII"));
        hdr.putInt((int) pcmDataBytes);
        return hdr.array();
    }
}
