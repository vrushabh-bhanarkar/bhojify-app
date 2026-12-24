import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import '../core/api/api_client.dart';
import '../core/services/storage_service.dart';

enum NetworkStatus { online, slow, offline }

class ConnectivityProvider extends ChangeNotifier with WidgetsBindingObserver {
  static bool disableForTesting = false;
  static const int slowThresholdMs = 3500;
  static const int slowProbeThresholdMs = 2500;

  static const List<(String, int)> _internetProbeTargets = [
    ('1.1.1.1', 443),
    ('8.8.8.8', 53),
    ('google.com', 443),
    ('cloudflare.com', 443),
  ];

  final Connectivity? _connectivity;
  final Future<List<ConnectivityResult>> Function()? _checkConnectivityOverride;
  final Stream<List<ConnectivityResult>>? connectivityStreamOverride;
  final Future<int?> Function()? probeLatencyOverride;
  @visibleForTesting
  final Future<int?> Function(String host, int port)? probeHostOverride;
  @visibleForTesting
  final Duration? offlineConfirmDelayOverride;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _offlineRecheckTimer;
  Future<void>? _inFlightRecheck;
  int _checkGeneration = 0;
  bool _observerRegistered = false;

  NetworkStatus _status = NetworkStatus.online;
  List<ConnectivityResult> _connectivityResults = const [ConnectivityResult.none];
  bool _hasTransport = true;
  bool _isChecking = false;
  int? _lastLatencyMs;
  int _consecutiveTimeouts = 0;
  bool _disposed = false;

  void Function(NetworkStatus previous, NetworkStatus current)? onStatusChanged;

  ConnectivityProvider({
    bool autoInit = true,
    Connectivity? connectivity,
    Future<List<ConnectivityResult>> Function()? checkConnectivityOverride,
    this.connectivityStreamOverride,
    this.probeLatencyOverride,
    this.probeHostOverride,
    this.offlineConfirmDelayOverride,
  })  : _connectivity = (disableForTesting && checkConnectivityOverride == null)
            ? null
            : (connectivity ?? Connectivity()),
        _checkConnectivityOverride = checkConnectivityOverride {
    ApiClient.onRequestLatency = reportRequestSuccess;
    ApiClient.onNetworkFailure = reportNetworkFailure;

    if (autoInit &&
        (!disableForTesting ||
            checkConnectivityOverride != null ||
            connectivityStreamOverride != null)) {
      _init();
    }
  }

  NetworkStatus get status => _status;
  List<ConnectivityResult> get connectivityResults =>
      List.unmodifiable(_connectivityResults);
  bool get hasTransport => _hasTransport;
  bool get isOnline => _status == NetworkStatus.online;
  bool get isSlow => _status == NetworkStatus.slow;
  bool get isOffline => _status == NetworkStatus.offline;
  bool get isChecking => _isChecking;
  int? get lastLatencyMs => _lastLatencyMs;

  String get connectionTypeLabel {
    if (!_hasTransport ||
        _connectivityResults.isEmpty ||
        !_connectivityResults.hasConnectivity) {
      return 'Offline';
    }
    if (_connectivityResults.contains(ConnectivityResult.wifi)) return 'Wi-Fi';
    if (_connectivityResults.contains(ConnectivityResult.ethernet)) return 'Ethernet';
    if (_connectivityResults.contains(ConnectivityResult.mobile)) return 'Mobile Data';
    if (_connectivityResults.contains(ConnectivityResult.vpn)) return 'VPN';
    if (_connectivityResults.contains(ConnectivityResult.satellite)) return 'Satellite';
    if (_connectivityResults.contains(ConnectivityResult.bluetooth)) return 'Bluetooth';
    return 'Connected';
  }

  String get statusTitle {
    switch (_status) {
      case NetworkStatus.offline:
        return 'No Internet Connection';
      case NetworkStatus.slow:
        return 'Slow / Low Internet';
      case NetworkStatus.online:
        return 'Connected';
    }
  }

  String get statusMessage {
    switch (_status) {
      case NetworkStatus.offline:
        if (_hasTransport) {
          return 'Internet is turned off or unavailable on $connectionTypeLabel. Check your router or mobile data to sync orders & tables.';
        }
        return 'Internet is turned off or unavailable. Turn on Wi-Fi or mobile data to sync orders & tables.';
      case NetworkStatus.slow:
        final secText = _lastLatencyMs != null
            ? ' (${(_lastLatencyMs! / 1000).toStringAsFixed(1)}s)'
            : '';
        return 'Low network speed detected$secText. Live updates and orders may take longer.';
      case NetworkStatus.online:
        return 'Internet connection is active.';
    }
  }

  void _init() {
    if (!disableForTesting) {
      WidgetsBinding.instance.addObserver(this);
      _observerRegistered = true;
    }

    final stream = connectivityStreamOverride ?? _connectivity?.onConnectivityChanged;
    _subscription = stream?.listen(
      (results) {
        unawaited(updateFromConnectivityResults(results));
      },
      onError: (Object error) {
        debugPrint('Connectivity stream error: $error');
      },
    );
    unawaited(recheckConnectivity());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_disposed) {
      // Android 8+ does not deliver connectivity broadcasts while backgrounded.
      unawaited(recheckConnectivity());
    }
  }

  static bool _resultsHaveTransport(List<ConnectivityResult> results) {
    return results.isNotEmpty &&
        results.hasConnectivity &&
        results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> recheckConnectivity() {
    if (_disposed) return Future.value();
    if (_inFlightRecheck != null) {
      return _inFlightRecheck!;
    }

    final future = _performRecheckConnectivity();
    _inFlightRecheck = future;
    future.whenComplete(() {
      if (identical(_inFlightRecheck, future)) {
        _inFlightRecheck = null;
      }
    });
    return future;
  }

  Future<void> _performRecheckConnectivity() async {
    if (_disposed) return;
    _isChecking = true;
    notifyListeners();

    try {
      final results = _checkConnectivityOverride != null
          ? await _checkConnectivityOverride()
          : (_connectivity != null
              ? await _connectivity.checkConnectivity()
              : <ConnectivityResult>[ConnectivityResult.wifi]);
      await updateFromConnectivityResults(results, verifyInternet: true);
    } catch (e) {
      debugPrint('Connectivity check error: $e');
    } finally {
      if (!_disposed) {
        _isChecking = false;
        notifyListeners();
      }
    }
  }

  Future<void> updateFromConnectivityResults(
    List<ConnectivityResult> results, {
    bool verifyInternet = true,
  }) async {
    if (_disposed) return;

    final generation = ++_checkGeneration;
    final hasInterface = _resultsHaveTransport(results);

    if (!hasInterface) {
      // Confirm transient OS interface flaps (e.g. iOS NWPathMonitor cold start or network handoff)
      // before transitioning to offline and triggering toasts.
      final confirmDelay = offlineConfirmDelayOverride ??
          ((!disableForTesting && probeLatencyOverride == null && probeHostOverride == null)
              ? const Duration(milliseconds: 600)
              : Duration.zero);
      if (confirmDelay > Duration.zero && _status != NetworkStatus.offline) {
        await Future<void>.delayed(confirmDelay);
        if (_disposed || generation != _checkGeneration) return;

        try {
          final freshResults = _checkConnectivityOverride != null
              ? await _checkConnectivityOverride()
              : (_connectivity != null
                  ? await _connectivity.checkConnectivity()
                  : results);
          if (_disposed || generation != _checkGeneration) return;
          if (_resultsHaveTransport(freshResults)) {
            await updateFromConnectivityResults(freshResults, verifyInternet: verifyInternet);
            return;
          }
        } catch (_) {}
      }

      _connectivityResults = List<ConnectivityResult>.from(results);
      _hasTransport = false;
      _consecutiveTimeouts = 0;
      _lastLatencyMs = null;
      _setStatus(NetworkStatus.offline);
      _ensureOfflineRecheckTimer();
      return;
    }

    _connectivityResults = List<ConnectivityResult>.from(results);
    _hasTransport = true;

    if (!verifyInternet) {
      if (_status == NetworkStatus.offline) {
        _setStatus(NetworkStatus.online);
      }
      _cancelOfflineRecheckTimer();
      return;
    }

    final latencyMs = await _measureInternetLatency();
    if (_disposed || generation != _checkGeneration) return;

    if (latencyMs == null) {
      // Transport is enabled (e.g. Wi-Fi connected) but internet/server reachability failed -> offline
      _lastLatencyMs = null;
      _setStatus(NetworkStatus.offline);
      _ensureOfflineRecheckTimer();
    } else if (latencyMs < 0) {
      // Probe timed out -> slow/unstable internet
      _setStatus(NetworkStatus.slow);
      _ensureOfflineRecheckTimer();
    } else {
      _lastLatencyMs = latencyMs;
      _consecutiveTimeouts = 0;
      if (latencyMs >= slowProbeThresholdMs) {
        _setStatus(NetworkStatus.slow);
        _ensureOfflineRecheckTimer();
      } else {
        _setStatus(NetworkStatus.online);
        _cancelOfflineRecheckTimer();
      }
    }
  }

  /// Probes TCP reachability across reliable public internet endpoints as well
  /// as the configured backend host (for local LAN setups).
  ///
  /// Succeeds as soon as any endpoint connects so an unreachable or slow
  /// backend server never falsely reports "No Internet Connection".
  ///
  /// Returns:
  /// - `>= 0`: latency in ms
  /// - `-1`: timed out (slow/unstable internet)
  /// - `null`: unreachable / no internet
  Future<int?> _measureInternetLatency() async {
    if (probeLatencyOverride != null) {
      return probeLatencyOverride!();
    }
    if (probeHostOverride == null && (disableForTesting || kIsWeb)) return 50;

    final targets = <(String, int)>[..._internetProbeTargets];
    try {
      final uri = Uri.tryParse(StorageService.instance.baseUrl);
      if (uri != null && uri.host.isNotEmpty) {
        final port = uri.hasPort ? uri.port : (uri.scheme == 'http' ? 80 : 443);
        final backendTarget = (uri.host, port);
        if (!targets.contains(backendTarget)) {
          targets.add(backendTarget);
        }
      }
    } catch (_) {}

    final completer = Completer<int?>();
    var remaining = targets.length;

    for (final (host, port) in targets) {
      final probeFuture = probeHostOverride != null
          ? probeHostOverride!(host, port)
          : _probeHost(host, port);
      unawaited(
        probeFuture.then((latencyMs) {
          if (completer.isCompleted) return;
          if (latencyMs != null) {
            completer.complete(latencyMs);
            return;
          }
          remaining--;
          if (remaining <= 0 && !completer.isCompleted) {
            completer.complete(null);
          }
        }).catchError((Object _) {
          if (completer.isCompleted) return;
          remaining--;
          if (remaining <= 0 && !completer.isCompleted) {
            completer.complete(null);
          }
        }),
      );
    }

    final tcpLatency = await completer.future;
    if (tcpLatency != null) {
      return tcpLatency;
    }

    // Fallback for proxied or TCP-restricted networks where OS HttpClient can still reach the internet.
    if (probeHostOverride == null) {
      return _probeHttpConnectivity();
    }
    return null;
  }

  Future<int?> _probeHost(String host, int port) async {
    final sw = Stopwatch()..start();
    Socket? socket;
    try {
      socket = await Socket.connect(host, port, timeout: const Duration(seconds: 4));
      sw.stop();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return null;
    } finally {
      socket?.destroy();
    }
  }

  Future<int?> _probeHttpConnectivity() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    final sw = Stopwatch()..start();
    try {
      final req = await client
          .getUrl(Uri.parse('https://clients3.google.com/generate_204'))
          .timeout(const Duration(seconds: 4));
      final resp = await req.close().timeout(const Duration(seconds: 4));
      await resp.drain<void>();
      sw.stop();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  void reportRequestSuccess(int elapsedMs) {
    if (_disposed) return;
    _lastLatencyMs = elapsedMs;
    if (!_hasTransport) {
      // An API request succeeded despite stale transport state; reconcile with connectivity_plus.
      unawaited(recheckConnectivity());
      return;
    }

    _consecutiveTimeouts = 0;
    if (elapsedMs >= slowThresholdMs) {
      _setStatus(NetworkStatus.slow);
      _ensureOfflineRecheckTimer();
    } else {
      _setStatus(NetworkStatus.online);
      _cancelOfflineRecheckTimer();
    }
  }

  void reportNetworkFailure(DioExceptionType type) {
    if (_disposed) return;
    if (type == DioExceptionType.connectionTimeout ||
        type == DioExceptionType.receiveTimeout ||
        type == DioExceptionType.sendTimeout) {
      _consecutiveTimeouts++;
      if (_hasTransport) {
        _setStatus(NetworkStatus.slow);
        _ensureOfflineRecheckTimer();
      }
      if (_consecutiveTimeouts >= 2) {
        unawaited(recheckConnectivity());
      }
    } else if (type == DioExceptionType.connectionError ||
        type == DioExceptionType.unknown) {
      unawaited(recheckConnectivity());
    }
  }

  void _setStatus(NetworkStatus next) {
    if (_status == next) return;
    final prev = _status;
    _status = next;
    notifyListeners();
    onStatusChanged?.call(prev, next);
  }

  void _ensureOfflineRecheckTimer() {
    if (disableForTesting || _disposed) return;
    if (_offlineRecheckTimer != null && _offlineRecheckTimer!.isActive) return;
    _offlineRecheckTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_status == NetworkStatus.online || _disposed) {
        _cancelOfflineRecheckTimer();
        return;
      }
      if (!_isChecking) {
        unawaited(recheckConnectivity());
      }
    });
  }

  void _cancelOfflineRecheckTimer() {
    _offlineRecheckTimer?.cancel();
    _offlineRecheckTimer = null;
  }

  @visibleForTesting
  void setStatusForTesting(NetworkStatus status, {int? latencyMs}) {
    _lastLatencyMs = latencyMs;
    _setStatus(status);
  }

  @override
  void dispose() {
    _disposed = true;
    if (_observerRegistered) {
      WidgetsBinding.instance.removeObserver(this);
      _observerRegistered = false;
    }
    _cancelOfflineRecheckTimer();
    _subscription?.cancel();
    _subscription = null;
    if (identical(ApiClient.onRequestLatency, reportRequestSuccess)) {
      ApiClient.onRequestLatency = null;
    }
    if (identical(ApiClient.onNetworkFailure, reportNetworkFailure)) {
      ApiClient.onNetworkFailure = null;
    }
    super.dispose();
  }
}
