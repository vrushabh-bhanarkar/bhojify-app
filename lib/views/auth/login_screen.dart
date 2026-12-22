import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_images.dart';
import '../../models/waiter_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isLoggingIn = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _urlController.text = auth.baseUrl;
  }

  @override
  void dispose() {
    _urlController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showServerSettings(BuildContext context) {
    final isDark = context.isDarkMode;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            left: 20,
            right: 20,
            top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.brandPrimary.withAlpha(isDark ? 40 : 20),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.cloud_sync,
                      color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Server Connection',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: context.textPrimaryColor,
                        ),
                      ),
                      Text(
                        'Point to your restaurant backend instance',
                        style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Server URL input
              TextField(
                controller: _urlController,
                decoration: InputDecoration(
                  labelText: 'Backend Base URL',
                  hintText: 'https://bhojify.45-129-86-101.nip.io/restaurant/terrace-tales',
                  prefixIcon: Icon(
                    Icons.link,
                    color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                  ),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    tooltip: 'Reset to Bhojify Server',
                    onPressed: () {
                      _urlController.text = 'https://bhojify.45-129-86-101.nip.io/restaurant/terrace-tales';
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Quick preset chip
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    avatar: Icon(
                      Icons.cloud_done,
                      size: 14,
                      color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                    ),
                    label: const Text('Production: bhojify.45-129-86-101.nip.io', style: TextStyle(fontSize: 11)),
                    backgroundColor: context.cardColor,
                    side: BorderSide(color: context.cardBorderColor),
                    onPressed: () {
                      _urlController.text = 'https://bhojify.45-129-86-101.nip.io/restaurant/terrace-tales';
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Demo mode toggle
              Consumer<AuthProvider>(
                builder: (context, auth, _) {
                  return SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Demo Mode (Simulated Data)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.textPrimaryColor,
                      ),
                    ),
                    subtitle: Text(
                      'Explore offline with mock tables and sample orders',
                      style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                    ),
                    value: auth.isDemoMode,
                    activeThumbColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                    activeTrackColor: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(100),
                    onChanged: (val) {
                      auth.toggleDemoMode(val);
                    },
                  );
                },
              ),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    context.read<AuthProvider>().updateBaseUrl(_urlController.text.trim());
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('Server URL updated!'),
                        backgroundColor: isDark ? const Color(0xFF1E1B4B) : AppColors.brandPrimary,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                    foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Save & Reconnect', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _handleCredentialLogin() async {
    final input = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (input.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter both email/staff code and password'),
        ),
      );
      return;
    }

    setState(() => _isLoggingIn = true);

    final auth = context.read<AuthProvider>();

    // Resolve email if staff entered code or name
    final query = input.toLowerCase();
    final matchedWaiter = auth.availableWaiters.cast<WaiterModel?>().firstWhere(
      (w) =>
          w != null &&
          (w.email.toLowerCase() == query ||
              w.code?.toLowerCase() == query ||
              w.name.toLowerCase() == query),
      orElse: () => null,
    );

    final loginEmail = matchedWaiter?.email ?? input;

    // Authenticate credentials against backend POST /api/v1/waiter/login
    final apiLoggedIn = await auth.loginWithCredentials(loginEmail, password);

    if (apiLoggedIn) {
      if (mounted) {
        setState(() => _isLoggingIn = false);
      }
    } else {
      if (mounted) {
        setState(() => _isLoggingIn = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              auth.errorMessage ?? 'Login failed: Invalid staff credentials or server unreachable',
            ),
            backgroundColor: AppColors.statusDeclined,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      body: SafeArea(
        child: Consumer<AuthProvider>(
          builder: (context, auth, child) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Top Row with Theme Quick Toggle
                      Align(
                        alignment: Alignment.topRight,
                        child: Container(
                          decoration: BoxDecoration(
                            color: context.cardColor,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: context.cardBorderColor),
                          ),
                          child: IconButton(
                            icon: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 300),
                              transitionBuilder: (child, anim) => RotationTransition(
                                turns: anim,
                                child: ScaleTransition(scale: anim, child: child),
                              ),
                              child: Icon(
                                isDark ? Icons.light_mode : Icons.dark_mode,
                                key: ValueKey<bool>(isDark),
                                size: 20,
                                color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                              ),
                            ),
                            tooltip: isDark ? 'Switch to Light Theme' : 'Switch to Dark Theme',
                            onPressed: () => settings.toggleTheme(),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // Proper Light and Dark Bhojify Logo Header
                      Center(
                        child: isDark
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 82,
                                    height: 82,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1E2124),
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color: AppColors.brandBase.withAlpha(90),
                                        width: 1.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.brandPrimary.withAlpha(70),
                                          blurRadius: 20,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Image.asset(
                                      AppImages.logoDark,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Bhojify',
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                      color: context.textPrimaryColor,
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                    AppImages.bhojifyFullLogo,
                                    height: 92,
                                    fit: BoxFit.contain,
                                    errorBuilder: (context, error, stackTrace) => Image.asset(
                                      AppImages.logoLight,
                                      height: 76,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 16),

                      // Station Connection Status Badge (Does not expose internal server URL in release mode)
                      if (!kReleaseMode)
                        InkWell(
                          onTap: () => _showServerSettings(context),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: context.cardColor,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: context.cardBorderColor),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withAlpha(isDark ? 20 : 8),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppColors.statusCompleted,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Server: Connected',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: context.textPrimaryColor,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.tune,
                                  size: 14,
                                  color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: context.cardColor,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: context.cardBorderColor),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(isDark ? 20 : 8),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.statusCompleted,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Station Ready',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: context.textPrimaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 28),

                      // Mandatory Credentials Login Card
                      Card(
                        color: context.cardColor,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(color: context.cardBorderColor),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppColors.brandPrimary.withAlpha(isDark ? 40 : 20),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      Icons.lock_person_outlined,
                                      color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Staff Login',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: context.textPrimaryColor,
                                          ),
                                        ),
                                        Text(
                                          'Enter your credentials to access your station',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.textSecondaryColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 20),

                              // Email or Staff Code Field
                              Text(
                                'Email Address or Staff Code',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: context.textPrimaryColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  hintText: 'waiter@restaurant.com or W-01',
                                  prefixIcon: Icon(Icons.badge_outlined, size: 18),
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Password Field
                              Text(
                                'Password',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: context.textPrimaryColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _passwordController,
                                obscureText: !_isPasswordVisible,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _isLoggingIn ? null : _handleCredentialLogin(),
                                decoration: InputDecoration(
                                  hintText: 'Enter your staff password',
                                  prefixIcon: const Icon(Icons.lock_outline, size: 18),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                                      size: 18,
                                    ),
                                    onPressed: () {
                                      setState(() => _isPasswordVisible = !_isPasswordVisible);
                                    },
                                  ),
                                ),
                              ),

                              const SizedBox(height: 24),

                              // Sign In Button
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: ElevatedButton.icon(
                                  onPressed: _isLoggingIn ? null : _handleCredentialLogin,
                                  icon: _isLoggingIn
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.login, size: 20),
                                  label: Text(
                                    _isLoggingIn ? 'Authenticating...' : 'Sign In to Station',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                                    foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Footer Information
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            size: 14,
                            color: context.textMutedColor,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Secure Staff Authentication',
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textMutedColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
