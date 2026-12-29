import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'notification_service.dart';

/// Plays the bundled adhan audio when a prayer enters while the app is open.
///
/// - No-ops gracefully if `assets/audio/adhan.mp3` is missing.
/// - Honors both the master notifications toggle and the adhan toggle.
class AdhanAudioService {
  AdhanAudioService._();

  static final _player = AudioPlayer();
  static bool _ready = false;
  static bool _assetMissing = false;

  static Future<void> init() async {
    if (_ready || _assetMissing) return;
    try {
      await _player.setAsset('assets/audio/adhan.mp3');
      _ready = true;
    } catch (e) {
      debugPrint(
        'AdhanAudioService: asset not found ($e) — '
        'add assets/audio/adhan.mp3 to enable foreground adhan audio.',
      );
      _assetMissing = true;
    }
  }

  /// Plays the adhan only if notifications and adhan audio are enabled.
  static Future<void> playIfEnabled() async {
    final enabled = await NotificationService.isEnabled();
    if (!enabled) return;
    final adhanEnabled = await NotificationService.isAdhanEnabled();
    if (!adhanEnabled) return;

    await init();
    if (!_ready) return;

    try {
      if (_player.playing) await _player.stop();
      await _player.seek(Duration.zero);
      _player.play(); // non-blocking
    } catch (e) {
      debugPrint('AdhanAudioService.play: $e');
    }
  }

  static Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
  }
}
