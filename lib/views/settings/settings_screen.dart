import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_images.dart';
import '../../providers/auth_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/waiter_requests_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _urlController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _urlController.text = settings.baseUrl;
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  void _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End Waiter Shift / Logout?'),
        content: const Text('Are you sure you want to log out of this waiter session?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.statusDeclined),
            child: const Text('Logout', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      context.read<WaiterRequestsProvider>().onLogout();
      context.read<OrdersProvider>().onLogout();
      await context.read<AuthProvider>().logout();
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final waiter = auth.currentWaiter;
    final isDark = context.isDarkMode;

    return Consumer<SettingsProvider>(
      builder: (context, settings, child) {
        return Scaffold(
          backgroundColor: context.scaffoldBg,
          appBar: Navigator.canPop(context)
              ? AppBar(
                  title: const Text('Staff Settings & Sync'),
                  elevation: 0,
                  backgroundColor: context.surfaceColor,
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.pop(context),
                  ),
                )
              : null,
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // Waiter Profile Card
              Card(
                color: context.cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: context.cardBorderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.brandPrimary.withAlpha(isDark ? 50 : 25),
                        child: Text(
                          waiter?.name.isNotEmpty == true
                              ? waiter!.name.substring(0, 1).toUpperCase()
                              : 'W',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              waiter?.name ?? 'Waiter Staff',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: context.textPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Code: ${waiter?.code ?? 'W-${waiter?.id}'} • ${waiter?.email ?? ''}',
                              style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.statusVacant.withAlpha(isDark ? 40 : 25),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Active On Shift',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? AppColors.statusVacant : const Color(0xFF059669),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _logout,
                        icon: const Icon(Icons.logout, color: AppColors.statusDeclined),
                        tooltip: 'Logout / End Shift',
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // APPEARANCE & THEME SECTION
              const _SectionHeader(title: 'Appearance & Theme'),
              Card(
                color: context.cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: context.cardBorderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isDark ? Icons.dark_mode : Icons.light_mode,
                            color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Display Mode',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Choose light mode for bright daylight environments, or dark mode for evening dinner service.',
                        style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                      ),
                      const SizedBox(height: 16),

                      // 3-Way Theme Segment Selector
                      Row(
                        children: [
                          Expanded(
                            child: _ThemeOptionTile(
                              icon: Icons.brightness_auto,
                              label: 'System',
                              subtitle: 'Follow OS',
                              isSelected: settings.themeMode == ThemeMode.system,
                              onTap: () => settings.setThemeMode(ThemeMode.system),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ThemeOptionTile(
                              icon: Icons.light_mode,
                              label: 'Light',
                              subtitle: 'Day Shift',
                              isSelected: settings.themeMode == ThemeMode.light,
                              onTap: () => settings.setThemeMode(ThemeMode.light),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ThemeOptionTile(
                              icon: Icons.dark_mode,
                              label: 'Dark',
                              subtitle: 'Night Shift',
                              isSelected: settings.themeMode == ThemeMode.dark,
                              onTap: () => settings.setThemeMode(ThemeMode.dark),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),
              const _SectionHeader(title: 'Waiter Notifications & Alerts'),

              // Waiter Notification Status Card (Replicating website notification-alert)
              Card(
                color: context.cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: AppColors.statusCompleted.withAlpha(isDark ? 90 : 60)),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.statusCompleted.withAlpha(isDark ? 40 : 20),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.mark_email_read, color: AppColors.statusCompleted, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Waiter Notifications: ',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                        color: context.textPrimaryColor,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppColors.statusCompleted.withAlpha(30),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: AppColors.statusCompleted.withAlpha(90)),
                                      ),
                                      child: const Text(
                                        'ACTIVE',
                                        style: TextStyle(
                                          color: AppColors.statusCompleted,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Terrace Tales (Branch Pune) • ${waiter?.name ?? "Rahul Sharma"} (${waiter?.email ?? "rahul@gmail.com"})',
                                  style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Replicates the website real-time notification engine. Plays dining call chimes (new_order.wav) and displays live action banners when diners or managers request assistance.',
                        style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              Card(
                color: context.cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: context.cardBorderColor),
                ),
                child: Column(
                  children: [
                    // In-App Notification Banners Switch
                    SwitchListTile(
                      title: Text(
                        'In-App Notification Banners & Popups',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textPrimaryColor),
                      ),
                      subtitle: Text(
                        'Shows interactive floating alert banners on incoming requests with Attend / Accept actions',
                        style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                      ),
                      value: settings.isInAppNotificationsEnabled,
                      activeThumbColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                      activeTrackColor: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(100),
                      onChanged: (val) => settings.toggleInAppNotifications(val),
                    ),
                    Divider(color: context.cardBorderColor, height: 1),

                    // Sound Alerts Switch
                    SwitchListTile(
                      title: Text(
                        'Table Call & Order Audio Chime',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textPrimaryColor),
                      ),
                      subtitle: Text(
                        'Plays sound effect (new_order.wav) on customer calls & incoming order assignments',
                        style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                      ),
                      value: settings.isAudioEnabled,
                      activeThumbColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                      activeTrackColor: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(100),
                      onChanged: (val) => settings.toggleAudio(val),
                    ),
                    Divider(color: context.cardBorderColor, height: 1),

                    // Vibration Switch
                    SwitchListTile(
                      title: Text(
                        'Haptic Vibration Feedback',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.textPrimaryColor),
                      ),
                      subtitle: Text(
                        'Vibrates device on urgent table requests & assigned orders',
                        style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                      ),
                      value: settings.isVibrationEnabled,
                      activeThumbColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                      activeTrackColor: (isDark ? AppColors.brandBase : AppColors.brandPrimary).withAlpha(100),
                      onChanged: (val) => settings.toggleVibration(val),
                    ),
                    Divider(color: context.cardBorderColor, height: 1),

                    // Volume Slider
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          Icon(Icons.volume_down, size: 20, color: context.textSecondaryColor),
                          Expanded(
                            child: Slider(
                              value: settings.volume,
                              min: 0.1,
                              max: 1.0,
                              activeColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                              onChanged: (val) => settings.setVolume(val),
                            ),
                          ),
                          Icon(Icons.volume_up, size: 20, color: context.textSecondaryColor),
                        ],
                      ),
                    ),

                    // Audio & Notification Test Buttons
                    Padding(
                      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => settings.testAudio(),
                                  icon: const Icon(Icons.notifications_active, size: 16),
                                  label: const Text('Test Call Bell'),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: context.cardBorderColor),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => settings.testOrderAlert(),
                                  icon: const Icon(Icons.assignment_late, size: 16),
                                  label: const Text('Test Order Alert'),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: context.cardBorderColor),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => settings.testVibration(),
                              icon: const Icon(Icons.vibration, size: 16),
                              label: const Text('Test Vibration'),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: context.cardBorderColor),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                settings.testAudio();
                                settings.testVibration();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    duration: const Duration(seconds: 5),
                                    behavior: SnackBarBehavior.floating,
                                    width: 380,
                                    backgroundColor: context.surfaceColor,
                                    elevation: 8,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: BorderSide(
                                        color: AppColors.statusCalling.withAlpha(isDark ? 200 : 160),
                                        width: 1.5,
                                      ),
                                    ),
                                    content: Row(
                                      children: [
                                        const Icon(Icons.notifications_active, color: AppColors.statusCalling),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            '🔔 Waiter Notification Working! Table T-04 called for Water & Service.',
                                            style: TextStyle(
                                              color: context.textPrimaryColor,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    action: SnackBarAction(
                                      label: 'ATTENDED',
                                      textColor: AppColors.statusCalling,
                                      onPressed: () {},
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.mark_chat_unread, size: 16),
                              label: const Text('Simulate Test Waiter Notification Banner'),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: context.cardBorderColor),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              const _SectionHeader(title: 'Offline Queue & Synchronization'),

              // Offline Sync Status Card
              Card(
                color: context.cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: context.cardBorderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: settings.offlineCount > 0
                              ? AppColors.statusPending.withAlpha(isDark ? 40 : 25)
                              : AppColors.brandPrimary.withAlpha(isDark ? 40 : 25),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          settings.offlineCount > 0 ? Icons.cloud_off : Icons.cloud_done,
                          color: settings.offlineCount > 0 ? AppColors.statusPending : AppColors.brandPrimary,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${settings.offlineCount} Queued Offline Orders',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: context.textPrimaryColor,
                              ),
                            ),
                            Text(
                              'Syncs via /api/bootstrap/offline/orders',
                              style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: settings.offlineCount > 0 && !settings.isSyncing
                            ? () => settings.syncOfflineOrders()
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                          foregroundColor: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: settings.isSyncing
                            ? SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: isDark ? const Color(0xFF1E1B4B) : Colors.white,
                                ),
                              )
                            : const Text('Sync Now', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),
              const _SectionHeader(title: 'Server Polling & Sync'),

              Card(
                color: context.cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: context.cardBorderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Refresh Speed Dropdown
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sync Frequency',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                    color: context.textPrimaryColor,
                                  ),
                                ),
                                Text(
                                  'Background refresh rate for calls & orders',
                                  style: TextStyle(fontSize: 11, color: context.textSecondaryColor),
                                ),
                              ],
                            ),
                          ),
                          DropdownButton<int>(
                            value: const [3, 5, 10, 15, 30, 60].contains(settings.pollInterval)
                                ? settings.pollInterval
                                : 5,
                            dropdownColor: context.cardColor,
                            underline: const SizedBox(),
                            items: const [
                              DropdownMenuItem(value: 3, child: Text('3s (Fast)')),
                              DropdownMenuItem(value: 5, child: Text('5s (Normal)')),
                              DropdownMenuItem(value: 10, child: Text('10s')),
                              DropdownMenuItem(value: 15, child: Text('15s')),
                              DropdownMenuItem(value: 30, child: Text('30s (Eco)')),
                              DropdownMenuItem(value: 60, child: Text('60s (Slow)')),
                            ],
                            onChanged: (val) {
                              if (val != null) settings.setPollInterval(val);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(color: context.cardBorderColor, height: 1),
                      const SizedBox(height: 14),

                      // Server URL & Ping (Hidden in release mode to not expose internal URLs)
                      if (!kReleaseMode) ...[
                        TextField(
                          controller: _urlController,
                          decoration: InputDecoration(
                            labelText: 'Restaurant Server Base URL',
                            hintText: 'https://bhojify.45-129-86-101.nip.io/restaurant/terrace-tales',
                            suffixIcon: IconButton(
                              icon: Icon(
                                Icons.check,
                                color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                              ),
                              onPressed: () {
                                final url = _urlController.text.trim();
                                context.read<AuthProvider>().updateBaseUrl(url);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Server URL updated!')),
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ActionChip(
                              avatar: Icon(
                                Icons.cloud_done,
                                size: 14,
                                color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
                              ),
                              label: const Text('Reset to Bhojify Server', style: TextStyle(fontSize: 11)),
                              backgroundColor: context.surfaceColor,
                              side: BorderSide(color: context.cardBorderColor),
                              onPressed: () {
                                _urlController.text = 'https://bhojify.45-129-86-101.nip.io/restaurant/terrace-tales';
                                context.read<AuthProvider>().updateBaseUrl('https://bhojify.45-129-86-101.nip.io/restaurant/terrace-tales');
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: settings.isTestingConnection
                                ? null
                                : () => settings.testServerConnection(settings.baseUrl),
                            icon: settings.isTestingConnection
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.speed, size: 16),
                            label: const Text('Ping Health Check'),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: context.cardBorderColor),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Status: ${settings.serverStatus}',
                              style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // ABOUT BHOJIFY POS
              const _SectionHeader(title: 'About Bhojify POS Waiter'),
              Card(
                color: context.cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: context.cardBorderColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // Proper Themed Logo Header
                      Center(
                        child: isDark
                            ? Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF1E2124),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: AppColors.brandBase.withAlpha(90),
                                    width: 1.5,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.brandPrimary.withAlpha(50),
                                      blurRadius: 16,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Image.asset(
                                  AppImages.logoDark,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : Image.asset(
                                AppImages.bhojifyFullLogo,
                                height: 68,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) => Image.asset(
                                  AppImages.logoLight,
                                  height: 54,
                                  fit: BoxFit.contain,
                                ),
                              ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Bhojify POS Waiter Station',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: context.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Version 1.0.1 (Build 2)',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: context.textSecondaryColor),
                      ),
                      const SizedBox(height: 16),
                      const Divider(height: 1),
                      const SizedBox(height: 16),

                      // Brand Icons Showcase
                      Row(
                        children: [
                          // Light Theme Icon Tile
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.surfaceDark : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: !isDark ? AppColors.brandPrimary : context.cardBorderColor,
                                  width: !isDark ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.asset(
                                      AppImages.logoLight,
                                      width: 32,
                                      height: 32,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Light Mode',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: context.textPrimaryColor,
                                          ),
                                        ),
                                        Text(
                                          'Light Logo',
                                          style: TextStyle(fontSize: 10, color: context.textMutedColor),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),

                          // Dark Theme Icon Tile
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E2124) : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isDark ? AppColors.brandBase : context.cardBorderColor,
                                  width: isDark ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.asset(
                                      AppImages.logoDark,
                                      width: 32,
                                      height: 32,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Dark Mode',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: context.textPrimaryColor,
                                          ),
                                        ),
                                        Text(
                                          'Dark Logo',
                                          style: TextStyle(fontSize: 10, color: context.textMutedColor),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }
}

class _ThemeOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  const _ThemeOptionTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    final activeColor = isDark ? AppColors.brandBase : AppColors.brandPrimary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withAlpha(isDark ? 35 : 20)
              : (isDark ? AppColors.surfaceDark : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? activeColor
                : context.cardBorderColor,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 22,
              color: isSelected
                  ? activeColor
                  : context.textSecondaryColor,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? activeColor : context.textPrimaryColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 10,
                color: context.textMutedColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDarkMode;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isDark ? AppColors.brandBase : AppColors.brandPrimary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
