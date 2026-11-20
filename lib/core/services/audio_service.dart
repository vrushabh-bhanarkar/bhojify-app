import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'storage_service.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  static bool disableForTesting = false;

  AudioPlayer? _player;
  bool _isInitialized = false;

  AudioPlayer? get player {
    if (disableForTesting) return null;
    if (_player == null) {
      try {
        _player = AudioPlayer();
      } catch (e) {
        debugPrint('Failed to create AudioPlayer: $e');
      }
    }
    return _player;
  }

  Future<void> init() async {
    if (disableForTesting || _isInitialized) return;
    try {
      await player?.setReleaseMode(ReleaseMode.stop);
      _isInitialized = true;
    } catch (e) {
      debugPrint('AudioService init error: $e');
    }
  }

  /// Distinctive vibration alert pattern for incoming waiter requests (Customer Calling)
  Future<void> vibrateWaiterRequest() async {
    if (disableForTesting) return;
    final storage = StorageService.instance;
    if (!storage.isVibrationEnabled) return;

    try {
      // Alert vibration pattern: vibrate - brief pause - vibrate - brief pause - vibrate
      await HapticFeedback.vibrate();
      await Future.delayed(const Duration(milliseconds: 250));
      await HapticFeedback.vibrate();
      await Future.delayed(const Duration(milliseconds: 250));
      await HapticFeedback.vibrate();
    } catch (e) {
      debugPrint('Error triggering waiter request vibration: $e');
    }
  }

  /// Vibration for order alerts
  Future<void> vibrateOrderAlert() async {
    if (disableForTesting) return;
    final storage = StorageService.instance;
    if (!storage.isVibrationEnabled) return;

    try {
      await HapticFeedback.vibrate();
      await Future.delayed(const Duration(milliseconds: 200));
      await HapticFeedback.vibrate();
    } catch (e) {
      debugPrint('Error triggering order alert vibration: $e');
    }
  }

  Future<void> playBell() async {
    if (disableForTesting) return;
    final storage = StorageService.instance;

    // Trigger vibration independently of sound setting if vibration is enabled
    if (storage.isVibrationEnabled) {
      vibrateWaiterRequest();
    }

    if (!storage.isSoundEnabled) return;

    try {
      final p = player;
      if (p != null) {
        await p.setVolume(storage.soundVolume);
        await p.stop();
        await p.play(AssetSource('audio/bell.wav'));
      }
    } catch (e) {
      debugPrint('Error playing bell: $e');
    }
  }

  Future<void> playOrderAlert() async {
    if (disableForTesting) return;
    final storage = StorageService.instance;

    // Trigger vibration independently of sound setting if vibration is enabled
    if (storage.isVibrationEnabled) {
      vibrateOrderAlert();
    }

    if (!storage.isSoundEnabled) return;

    try {
      final p = player;
      if (p != null) {
        await p.setVolume(storage.soundVolume);
        await p.stop();
        await p.play(AssetSource('audio/alert.wav'));
      }
    } catch (e) {
      debugPrint('Error playing order alert: $e');
    }
  }

  Future<void> playSuccess() async {
    if (disableForTesting) return;
    final storage = StorageService.instance;

    if (storage.isVibrationEnabled) {
      try {
        await HapticFeedback.lightImpact();
      } catch (_) {}
    }

    if (!storage.isSoundEnabled) return;

    try {
      final p = player;
      if (p != null) {
        await p.setVolume(storage.soundVolume);
        await p.stop();
        await p.play(AssetSource('audio/success.wav'));
      }
    } catch (e) {
      debugPrint('Error playing success chime: $e');
    }
  }

  void dispose() {
    _player?.dispose();
    _player = null;
  }
}
