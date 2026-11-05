import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'storage_service.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();
  factory AudioService() => _instance;
  AudioService._internal();

  AudioPlayer? _player;
  bool _isInitialized = false;

  AudioPlayer? get player {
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
    if (_isInitialized) return;
    try {
      await player?.setReleaseMode(ReleaseMode.stop);
      _isInitialized = true;
    } catch (e) {
      debugPrint('AudioService init error: $e');
    }
  }

  Future<void> playBell() async {
    final storage = StorageService.instance;
    if (!storage.isSoundEnabled) return;

    try {
      if (storage.isVibrationEnabled) {
        try {
          HapticFeedback.heavyImpact();
        } catch (_) {}
      }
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
    final storage = StorageService.instance;
    if (!storage.isSoundEnabled) return;

    try {
      if (storage.isVibrationEnabled) {
        try {
          HapticFeedback.mediumImpact();
        } catch (_) {}
      }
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
    final storage = StorageService.instance;
    if (!storage.isSoundEnabled) return;

    try {
      if (storage.isVibrationEnabled) {
        try {
          HapticFeedback.lightImpact();
        } catch (_) {}
      }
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
