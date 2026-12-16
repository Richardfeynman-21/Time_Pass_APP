import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../domain/models/audio_models.dart';

/// Parsed 16-bit PCM WAV data.
class ParsedWavAudio {
  const ParsedWavAudio({
    required this.sampleRate,
    required this.channels,
    required this.samples,
  });

  final int sampleRate;
  final int channels;
  final Int16List samples;
}

/// Applies real on-device DSP voice masking ([DeepShadow], [HighHelium],
/// [NeutralShift], [Robotic]) to 16-bit PCM WAV captures and optionally
/// encodes the masked clip to compact AAC `.m4a` via Android `MediaCodec`.
class WhisperVoiceFilter {
  static const MethodChannel _channel = MethodChannel(
    'com.trashly.app/audio_filter',
  );

  /// Parses RIFF/WAVE 16-bit PCM bytes, returning `null` if invalid/unsupported.
  static ParsedWavAudio? parseWav(Uint8List bytes) {
    if (bytes.length < 44) return null;
    if (bytes[0] != 0x52 || // 'R'
        bytes[1] != 0x49 || // 'I'
        bytes[2] != 0x46 || // 'F'
        bytes[3] != 0x46 || // 'F'
        bytes[8] != 0x57 || // 'W'
        bytes[9] != 0x41 || // 'A'
        bytes[10] != 0x56 || // 'V'
        bytes[11] != 0x45) {
      // 'E'
      return null;
    }

    final data = ByteData.sublistView(bytes);
    var offset = 12;
    var sampleRate = 22050;
    var channels = 1;
    var bitsPerSample = 16;
    var audioFormat = 1;
    var dataOffset = -1;
    var dataLength = 0;

    while (offset + 8 <= bytes.length) {
      final chunkId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final chunkSize = data.getUint32(offset + 4, Endian.little);
      final bodyOffset = offset + 8;
      if (chunkId == 'fmt ' && bodyOffset + 16 <= bytes.length) {
        audioFormat = data.getUint16(bodyOffset, Endian.little);
        channels = data.getUint16(bodyOffset + 2, Endian.little);
        sampleRate = data.getUint32(bodyOffset + 4, Endian.little);
        bitsPerSample = data.getUint16(bodyOffset + 14, Endian.little);
      } else if (chunkId == 'data') {
        dataOffset = bodyOffset;
        dataLength = math.min(chunkSize, bytes.length - bodyOffset);
        break;
      }
      offset = bodyOffset + chunkSize + (chunkSize.isOdd ? 1 : 0);
    }

    if (audioFormat != 1 ||
        bitsPerSample != 16 ||
        dataOffset < 0 ||
        dataLength < 2 ||
        channels < 1) {
      return null;
    }

    final sampleCount = dataLength ~/ 2;
    final samples = Int16List(sampleCount);
    for (var i = 0; i < sampleCount; i++) {
      samples[i] = data.getInt16(dataOffset + (i * 2), Endian.little);
    }

    // Mix multi-channel PCM down to mono for uniform DSP processing.
    if (channels > 1) {
      final monoCount = sampleCount ~/ channels;
      final mono = Int16List(monoCount);
      for (var i = 0; i < monoCount; i++) {
        var sum = 0;
        for (var ch = 0; ch < channels; ch++) {
          sum += samples[i * channels + ch];
        }
        mono[i] = (sum ~/ channels).clamp(-32768, 32767);
      }
      return ParsedWavAudio(
        sampleRate: sampleRate,
        channels: 1,
        samples: mono,
      );
    }

    return ParsedWavAudio(
      sampleRate: sampleRate,
      channels: 1,
      samples: samples,
    );
  }

  /// Serializes mono 16-bit PCM samples to a standard RIFF/WAVE file.
  static Uint8List encodeWav(
    Int16List samples, {
    required int sampleRate,
    int channels = 1,
  }) {
    final dataByteLength = samples.length * 2;
    final totalFileSize = 36 + dataByteLength;
    final buffer = Uint8List(44 + dataByteLength);
    final bd = ByteData.sublistView(buffer);

    // RIFF header
    buffer.setAll(0, 'RIFF'.codeUnits);
    bd.setUint32(4, totalFileSize, Endian.little);
    buffer.setAll(8, 'WAVE'.codeUnits);

    // fmt chunk
    buffer.setAll(12, 'fmt '.codeUnits);
    bd.setUint32(16, 16, Endian.little); // PCM subchunk size
    bd.setUint16(20, 1, Endian.little); // Linear PCM
    bd.setUint16(22, channels, Endian.little);
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, sampleRate * channels * 2, Endian.little); // Byte rate
    bd.setUint16(32, channels * 2, Endian.little); // Block align
    bd.setUint16(34, 16, Endian.little); // Bits per sample

    // data chunk
    buffer.setAll(36, 'data'.codeUnits);
    bd.setUint32(40, dataByteLength, Endian.little);
    for (var i = 0; i < samples.length; i++) {
      bd.setInt16(44 + (i * 2), samples[i], Endian.little);
    }
    return buffer;
  }

  /// Processes mono PCM samples in-memory using genuine DSP per [mask].
  static Int16List processSamples(
    Int16List input, {
    required int sampleRate,
    required VoiceModulationMask mask,
  }) {
    if (input.isEmpty) return input;

    final Float64List modulated = switch (mask) {
      VoiceModulationMask.deepShadow => _applyLowPass(
          _pitchShiftPreservingDuration(
            input,
            sampleRate: sampleRate,
            pitchFactor: 0.72,
          ),
          alpha: 0.44,
        ),
      VoiceModulationMask.highHelium => _pitchShiftPreservingDuration(
          input,
          sampleRate: sampleRate,
          pitchFactor: 1.42,
        ),
      VoiceModulationMask.neutralShift => _applyLowPass(
          _pitchShiftPreservingDuration(
            input,
            sampleRate: sampleRate,
            pitchFactor: 0.89,
          ),
          alpha: 0.68,
        ),
      VoiceModulationMask.robotic => _applyRoboticVocoder(
          input,
          sampleRate: sampleRate,
        ),
    };

    // Peak-normalize safely so masked output is clearly audible without clipping.
    var maxAbs = 0.0;
    for (var i = 0; i < modulated.length; i++) {
      final absVal = modulated[i].abs();
      if (absVal > maxAbs) maxAbs = absVal;
    }
    final gain = maxAbs > 1e-4 ? (26000.0 / maxAbs).clamp(0.5, 4.0) : 1.0;

    final out = Int16List(modulated.length);
    for (var i = 0; i < modulated.length; i++) {
      out[i] = (modulated[i] * gain).round().clamp(-32768, 32767);
    }
    return out;
  }

  /// Time-preserving pitch shift via WSOLA (overlap-add time stretch + linear
  /// resampling back to the original sample count).
  static Float64List _pitchShiftPreservingDuration(
    Int16List input, {
    required int sampleRate,
    required double pitchFactor,
  }) {
    final len = input.length;
    if (len < 64) {
      final copy = Float64List(len);
      for (var i = 0; i < len; i++) {
        copy[i] = input[i].toDouble();
      }
      return copy;
    }

    // 1. Time-stretch by `pitchFactor` using WSOLA Hann-windowed grains.
    final windowSize = (sampleRate * 0.026).round().clamp(256, 2048) & ~1;
    final hopOut = windowSize ~/ 2;
    final hopIn = math.max(16, (hopOut / pitchFactor).round());
    final stretchedLen = math.max(len, (len * pitchFactor).round());

    final stretched = Float64List(stretchedLen + windowSize);
    final norm = Float64List(stretchedLen + windowSize);
    final hann = Float64List(windowSize);
    for (var i = 0; i < windowSize; i++) {
      hann[i] = 0.5 * (1.0 - math.cos((2.0 * math.pi * i) / windowSize));
    }

    var inPos = 0;
    var outPos = 0;
    final searchRadius = (hopOut / 3).round();

    while (inPos + windowSize <= len && outPos + windowSize <= stretched.length) {
      var bestOffset = 0;
      if (outPos > 0 && inPos > searchRadius && inPos + windowSize + searchRadius < len) {
        var bestScore = -1e18;
        for (var delta = -searchRadius; delta <= searchRadius; delta += 4) {
          var score = 0.0;
          for (var j = 0; j < hopOut; j += 4) {
            score += stretched[outPos + j] * input[inPos + delta + j];
          }
          if (score > bestScore) {
            bestScore = score;
            bestOffset = delta;
          }
        }
      }

      final srcStart = (inPos + bestOffset).clamp(0, len - windowSize);
      for (var i = 0; i < windowSize; i++) {
        final w = hann[i];
        stretched[outPos + i] += input[srcStart + i] * w;
        norm[outPos + i] += w;
      }
      inPos += hopIn;
      outPos += hopOut;
    }

    for (var i = 0; i < stretched.length; i++) {
      if (norm[i] > 1e-6) {
        stretched[i] /= norm[i];
      }
    }

    // 2. Resample stretched buffer back to original sample length (`pitchFactor` pitch change).
    final out = Float64List(len);
    for (var i = 0; i < len; i++) {
      final srcIdx = i * pitchFactor;
      final idx0 = srcIdx.floor();
      final frac = srcIdx - idx0;
      if (idx0 >= stretched.length - 1) {
        out[i] = stretched.last;
      } else {
        out[i] = stretched[idx0] * (1.0 - frac) + stretched[idx0 + 1] * frac;
      }
    }
    return out;
  }

  static Float64List _applyLowPass(
    Float64List samples, {
    required double alpha,
  }) {
    final out = Float64List(samples.length);
    var prev = 0.0;
    for (var i = 0; i < samples.length; i++) {
      prev = prev + alpha * (samples[i] - prev);
      out[i] = prev;
    }
    return out;
  }

  static Float64List _applyRoboticVocoder(
    Int16List input, {
    required int sampleRate,
  }) {
    final len = input.length;
    final out = Float64List(len);
    final delaySamples = math.max(1, (sampleRate * 0.014).round()); // 14ms comb
    const feedback = 0.42;
    const carrierHz = 56.0;

    for (var i = 0; i < len; i++) {
      final t = i / sampleRate;
      final carrier = 0.65 * math.sin(2.0 * math.pi * carrierHz * t) +
          0.35 * math.sin(2.0 * math.pi * (carrierHz * 2.0) * t);
      final dry = input[i].toDouble();
      final ringMod = dry * (0.38 + 0.62 * carrier);
      final delayed = i >= delaySamples ? out[i - delaySamples] * feedback : 0.0;
      out[i] = ringMod + delayed;
    }
    return out;
  }

  /// Fast synchronous check for RIFF/WAVE header without async I/O.
  static bool isWavFile(String path) {
    final file = File(path);
    if (!file.existsSync() || file.lengthSync() < 44) return false;
    final raf = file.openSync(mode: FileMode.read);
    try {
      final hdr = raf.readSync(12);
      return hdr.length == 12 &&
          hdr[0] == 0x52 &&
          hdr[1] == 0x49 &&
          hdr[2] == 0x46 &&
          hdr[3] == 0x46 &&
          hdr[8] == 0x57 &&
          hdr[9] == 0x41 &&
          hdr[10] == 0x56 &&
          hdr[11] == 0x45;
    } finally {
      raf.closeSync();
    }
  }

  /// Applies [mask] to [rawFilePath] (when it is a valid PCM WAV), writes the
  /// processed output under [outputDirectory], hardware-encodes to `.m4a` on
  /// Android when supported, and returns the resulting file path.
  static Future<String> processAudioFile({
    required String rawFilePath,
    required VoiceModulationMask mask,
    required Directory outputDirectory,
  }) async {
    if (!isWavFile(rawFilePath)) return rawFilePath;
    final rawFile = File(rawFilePath);

    final rawBytes = rawFile.readAsBytesSync();
    final parsed = parseWav(rawBytes);
    if (parsed == null) {
      // Non-WAV capture (e.g. AAC fallback or test stub): keep original file.
      return rawFilePath;
    }

    final modulatedSamples = processSamples(
      parsed.samples,
      sampleRate: parsed.sampleRate,
      mask: mask,
    );
    final wavBytes = encodeWav(
      modulatedSamples,
      sampleRate: parsed.sampleRate,
      channels: parsed.channels,
    );

    if (!outputDirectory.existsSync()) {
      await outputDirectory.create(recursive: true);
    }

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final wavOutPath = '${outputDirectory.path}/whisper_${mask.name}_$stamp.wav';
    await File(wavOutPath).writeAsBytes(wavBytes, flush: true);

    final m4aOutPath = '${outputDirectory.path}/whisper_${mask.name}_$stamp.m4a';
    try {
      final encodedPath = await _channel.invokeMethod<String>(
        'encodeWavToM4a',
        <String, dynamic>{
          'wavPath': wavOutPath,
          'outPath': m4aOutPath,
        },
      );
      if (encodedPath != null &&
          File(encodedPath).existsSync() &&
          File(encodedPath).lengthSync() > 0) {
        try {
          File(wavOutPath).deleteSync();
        } catch (_) {}
        return encodedPath;
      }
    } on MissingPluginException {
      // Unit/widget tests or unsupported host: fall back cleanly to WAV.
    } catch (error) {
      debugPrint('AAC encoding failed, using modulated WAV fallback: $error');
    }

    return wavOutPath;
  }
}
