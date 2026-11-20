import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../core/services/audio_service.dart';
import '../core/services/storage_service.dart';

class SettingsProvider extends ChangeNotifier {
  final StorageService _storage = StorageService.instance;
  final AudioService _audio = AudioService();
  final ApiClient _api = ApiClient();

  ThemeMode _themeMode = ThemeMode.dark;
  bool _isAudioEnabled = true;
  bool _isInAppNotificationsEnabled = true;
  bool _isVibrationEnabled = true;
  double _volume = 0.9;
  int _pollInterval = 5;
  String _baseUrl = '';
  bool _isSyncing = false;
  int _offlineCount = 0;
  String _serverStatus = 'Unknown';
  bool _isTestingConnection = false;

  SettingsProvider() {
    _loadSettings();
  }

  ThemeMode get themeMode => _themeMode;
  bool get isAudioEnabled => _isAudioEnabled;
  bool get isInAppNotificationsEnabled => _isInAppNotificationsEnabled;
  bool get isVibrationEnabled => _isVibrationEnabled;
  double get volume => _volume;
  int get pollInterval => _pollInterval;
  String get baseUrl => _baseUrl;
  bool get isSyncing => _isSyncing;
  int get offlineCount => _offlineCount;
  String get serverStatus => _serverStatus;
  bool get isTestingConnection => _isTestingConnection;

  void _loadSettings() {
    final modeStr = _storage.themeMode;
    if (modeStr == 'light') {
      _themeMode = ThemeMode.light;
    } else if (modeStr == 'system') {
      _themeMode = ThemeMode.system;
    } else {
      _themeMode = ThemeMode.dark;
    }

    _isAudioEnabled = _storage.isSoundEnabled;
    _isInAppNotificationsEnabled = _storage.isInAppNotificationsEnabled;
    _isVibrationEnabled = _storage.isVibrationEnabled;
    _volume = _storage.soundVolume;
    _pollInterval = _storage.pollIntervalSeconds;
    _baseUrl = _storage.baseUrl;
    _offlineCount = _storage.offlineOrders.length;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    final modeStr = mode == ThemeMode.light
        ? 'light'
        : mode == ThemeMode.system
            ? 'system'
            : 'dark';
    await _storage.setThemeMode(modeStr);
    notifyListeners();
  }

  Future<void> toggleTheme() async {
    if (_themeMode == ThemeMode.dark) {
      await setThemeMode(ThemeMode.light);
    } else {
      await setThemeMode(ThemeMode.dark);
    }
  }

  Future<void> toggleAudio(bool enable) async {
    _isAudioEnabled = enable;
    await _storage.setSoundEnabled(enable);
    notifyListeners();
  }

  Future<void> toggleInAppNotifications(bool enable) async {
    _isInAppNotificationsEnabled = enable;
    await _storage.setInAppNotificationsEnabled(enable);
    notifyListeners();
  }

  Future<void> toggleVibration(bool enable) async {
    _isVibrationEnabled = enable;
    await _storage.setVibrationEnabled(enable);
    if (enable) {
      _audio.vibrateWaiterRequest();
    }
    notifyListeners();
  }

  Future<void> setVolume(double val) async {
    _volume = val;
    await _storage.setSoundVolume(val);
    notifyListeners();
  }

  Future<void> setPollInterval(int seconds) async {
    _pollInterval = seconds;
    await _storage.setPollIntervalSeconds(seconds);
    notifyListeners();
  }

  void testAudio() {
    _audio.playBell();
  }

  void testOrderAlert() {
    _audio.playOrderAlert();
  }

  void testVibration() {
    _audio.vibrateWaiterRequest();
  }

  Future<void> syncOfflineOrders() async {
    final queued = _storage.offlineOrders;
    if (queued.isEmpty) return;

    _isSyncing = true;
    notifyListeners();

    try {
      final success = await _api.syncOfflineOrders(queued);
      if (success) {
        await _storage.clearOfflineOrders();
        _offlineCount = 0;
        _audio.playSuccess();
      }
    } catch (e) {
      debugPrint('Sync failed: $e');
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> testServerConnection(String url) async {
    _isTestingConnection = true;
    _serverStatus = 'Checking...';
    notifyListeners();

    try {
      final token = StorageService.instance.token;
      String testBaseUrl = url.trim();
      try {
        final uri = Uri.parse(testBaseUrl);
        if (uri.hasScheme && uri.host.isNotEmpty) {
          final portPart = uri.hasPort ? ':${uri.port}' : '';
          testBaseUrl = '${uri.scheme}://${uri.host}$portPart';
        }
      } catch (_) {}

      final testDio = Dio(
        BaseOptions(
          baseUrl: testBaseUrl,
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
          headers: {
            'Accept': 'application/json',
            if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
          },
        ),
      );
      final res = await testDio.get(ApiEndpoints.tables());
      if (res.statusCode == 200) {
        _serverStatus = 'Online (HTTP 200 OK)';
      } else {
        _serverStatus = 'Connected (${res.statusCode})';
      }
    } catch (e) {
      _serverStatus = 'Offline / Unreachable';
    } finally {
      _isTestingConnection = false;
      notifyListeners();
    }
  }
}
