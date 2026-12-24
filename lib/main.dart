import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:provider/provider.dart';
import 'core/constants/app_theme.dart';
import 'core/services/audio_service.dart';
import 'core/services/storage_service.dart';
import 'providers/auth_provider.dart';
import 'providers/connectivity_provider.dart';
import 'providers/orders_provider.dart';
import 'providers/pos_menu_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/tables_provider.dart';
import 'providers/waiter_requests_provider.dart';
import 'providers/live_operations_provider.dart';
import 'views/auth/login_screen.dart';
import 'views/dashboard/waiter_dashboard_screen.dart';
import 'views/splash/splash_screen.dart';
import 'widgets/network_status_banner.dart';

void main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  // Initialize persistent storage safely
  try {
    await StorageService.init();
  } catch (e) {
    debugPrint('StorageService init error: $e');
  }

  // Initialize audio player in background without blocking runApp
  unawaited(AudioService().init().catchError((e) {
    debugPrint('AudioService init background error: $e');
  }));

  // Native splash will be removed smoothly in SplashScreen.initState
  runApp(const PosWaiterApp());
}

class PosWaiterApp extends StatefulWidget {
  const PosWaiterApp({super.key});

  @override
  State<PosWaiterApp> createState() => _PosWaiterAppState();
}

class _PosWaiterAppState extends State<PosWaiterApp> {
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
  bool _splashCompleted = false;
  bool _hasShownOfflineToast = false;

  void _onSplashCompleted() {
    if (mounted) {
      setState(() {
        _splashCompleted = true;
      });
    }
  }

  void _handleNetworkStatusChanged(NetworkStatus previous, NetworkStatus current) {
    final messenger = _scaffoldMessengerKey.currentState;
    if (messenger == null) return;

    if (current == NetworkStatus.offline) {
      _hasShownOfflineToast = true;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No internet connection. Turn on Wi-Fi or mobile data.'),
          backgroundColor: Color(0xFFDC2626),
          duration: Duration(seconds: 3),
        ),
      );
    } else if (previous == NetworkStatus.offline && _hasShownOfflineToast) {
      _hasShownOfflineToast = false;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Internet connection restored.'),
          backgroundColor: Color(0xFF059669),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          lazy: false,
          create: (_) {
            final prov = ConnectivityProvider();
            prov.onStatusChanged = _handleNetworkStatusChanged;
            return prov;
          },
        ),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => WaiterRequestsProvider()),
        ChangeNotifierProvider(create: (_) => OrdersProvider()),
        ChangeNotifierProvider(create: (_) => TablesProvider()),
        ChangeNotifierProvider(create: (_) => PosMenuProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => LiveOperationsProvider()),
      ],
      child: Consumer2<AuthProvider, SettingsProvider>(
        builder: (context, auth, settings, _) {
          return MaterialApp(
            title: 'Bhojify',
            debugShowCheckedModeBanner: false,
            scaffoldMessengerKey: _scaffoldMessengerKey,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settings.themeMode,
            builder: (context, child) {
              return Consumer<ConnectivityProvider>(
                builder: (context, connectivity, _) {
                  final showBanner = connectivity.isOffline;
                  return Column(
                    children: [
                      const NetworkStatusBanner(),
                      Expanded(
                        child: MediaQuery.removePadding(
                          context: context,
                          removeTop: showBanner,
                          child: child ?? const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
            home: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: !_splashCompleted
                  ? SplashScreen(
                      key: const ValueKey('splash_screen'),
                      onFinish: _onSplashCompleted,
                    )
                  : (auth.isAuthenticated
                      ? const WaiterDashboardScreen(key: ValueKey('dashboard_screen'))
                      : const LoginScreen(key: ValueKey('login_screen'))),
            ),
          );
        },
      ),
    );
  }
}
