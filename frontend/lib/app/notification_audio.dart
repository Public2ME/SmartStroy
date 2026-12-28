import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class NotificationAudio {
  final AudioPlayer _player = AudioPlayer();

  Future<void> play() async {
    try {
      await _player.play(AssetSource('sounds/shipment_notification.wav'));
    } catch (error) {
      debugPrint('Не удалось воспроизвести звук уведомления: $error');
    }
  }

  Future<void> dispose() => _player.dispose();
}
