import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class AlarmService {
  static final AudioPlayer _player = AudioPlayer();
  static final FlutterLocalNotificationsPlugin _notifs = FlutterLocalNotificationsPlugin();
  static Uint8List? _cachedWav;

  static Future<void> init() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _notifs.initialize(const InitializationSettings(android: androidInit));
    final androidPlugin = _notifs.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();
  }

  static Future<void> updateForegroundStatus(int activeCount) async {
    if (activeCount <= 0) {
      await _notifs.cancel(999999);
      return;
    }
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'farm_status_channel',
        'Статус работы 3D-фермы',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: true,
        autoCancel: false,
        playSound: false,
        enableVibration: false,
      ),
    );
    await _notifs.show(
      999999,
      'Контроль 3D-принтеров активен',
      'В работе принтеров: $activeCount',
      details,
    );
  }

  static Future<void> triggerAlarm({
    required int printerId,
    required String printerName,
    required String comment,
    required bool soundEnabled,
  }) async {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        soundEnabled ? 'printer_done_alarm_v3' : 'printer_done_silent_v3',
        soundEnabled ? 'Окончание печати (Звук)' : 'Окончание печати (Без звука)',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        playSound: soundEnabled,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 600, 200, 600, 200, 900]),
      ),
    );

    await _notifs.show(
      printerId.remainder(100000),
      'Печать завершена: $printerName',
      comment.isEmpty ? 'Деталь готова, можно снимать со стола.' : comment,
      details,
    );

    if (soundEnabled) {
      try {
        await _player.stop();
        await _player.setReleaseMode(ReleaseMode.stop);
        await _player.setVolume(1.0);
        await _player.play(BytesSource(_buildBeepWav()));
      } catch (_) {}
    }

    for (int i = 0; i < 4; i++) {
      await HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 220));
    }
  }

  static Uint8List _buildBeepWav() {
    if (_cachedWav != null) return _cachedWav!;
    const sampleRate = 22050;
    const durationSec = 0.9;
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
      final isBeep = (t < 0.2) || (t >= 0.3 && t < 0.5) || (t >= 0.6 && t < 0.85);
      final sample = isBeep ? (sin(2 * pi * 950 * t) * 32000).toInt() : 0;
      byteData.setInt16(44 + i * 2, sample, Endian.little);
    }

    _cachedWav = byteData.buffer.asUint8List();
    return _cachedWav!;
  }
}
