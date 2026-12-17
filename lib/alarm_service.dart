import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

class AlarmService {
  static final AudioPlayer _player = AudioPlayer();
  static Uint8List? _cachedWav;

  static Uint8List _buildBeepWav() {
    if (_cachedWav != null) return _cachedWav!;
    const sampleRate = 22050;
    const durationSec = 0.8;
    final numSamples = (sampleRate * durationSec).toInt();
    final dataSize = numSamples * 2;
    final byteData = ByteData(44 + dataSize);

    void writeStr(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        byteData.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeStr(0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little);
    byteData.setUint16(22, 1, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);
    writeStr(36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < numSamples; i++) {
      final t = i / sampleRate;
      final isBeep = (t < 0.18) || (t >= 0.28 && t < 0.46) || (t >= 0.56 && t < 0.78);
      final sample = isBeep ? (sin(2 * pi * 950 * t) * 32000).toInt() : 0;
      byteData.setInt16(44 + i * 2, sample, Endian.little);
    }

    _cachedWav = byteData.buffer.asUint8List();
    return _cachedWav!;
  }

  static Future<void> trigger({required bool soundEnabled}) async {
    if (soundEnabled) {
      try {
        await _player.stop();
        await _player.setVolume(1.0);
        await _player.play(BytesSource(_buildBeepWav()));
      } catch (_) {}
    }
    for (int i = 0; i < 4; i++) {
      await HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 220));
    }
  }
}
