import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:provider/provider.dart';
import 'core/constants/app_theme.dart';
import 'core/services/audio_service.dart';
import 'core/services/storage_service.dart';
import 'providers/auth_provider.dart';
import 'providers/orders_provider.dart';
import 'providers/pos_menu_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/tables_provider.dart';
import 'providers/waiter_requests_provider.dart';
import 'providers/live_operations_provider.dart';
import 'views/auth/login_screen.dart';
import 'views/dashboard/waiter_dashboard_screen.dart';
import 'views/splash/splash_screen.dart';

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
  bool _splashCompleted = false;

  void _onSplashCompleted() {
    if (mounted) {
      setState(() {
        _splashCompleted = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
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
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settings.themeMode,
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
