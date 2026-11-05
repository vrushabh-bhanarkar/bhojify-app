/// Centralized image asset paths for the Bhojify POS Waiter application.
/// Contains all launcher, brand, and theme-adaptive light and dark logos.
class AppImages {
  AppImages._();

  /// Launcher icon source (400x400 JPEG)
  static const String logoLauncher = 'lib/core/utils/images/logo.jpg';

  /// Full brand logo with emblem and typography (1254x1254 PNG, transparent)
  static const String bhojifyFullLogo = 'lib/core/utils/images/Bhojify_Full_Logo.png';
  static const String logoFull = bhojifyFullLogo;

  /// Bhojify logo / icon mark for light theme environments (1024x1024 PNG, light background)
  static const String logoLight = 'lib/core/utils/images/Bhojify_Icon_Light_1024.png';
  static const String bhojifyIconLight = logoLight;

  /// Bhojify logo / icon mark for dark theme environments (512x512 PNG, dark background)
  static const String logoDark = 'lib/core/utils/images/Bhojify_Play_Store_Icon_512.png';
  static const String bhojifyIconDark = logoDark;

  /// Dynamically returns the appropriate light or dark logo depending on whether dark mode is active.
  static String getThemedLogo(bool isDark) => isDark ? logoDark : logoLight;

  /// Backward compatible helper
  static String getThemedIcon(bool isDark) => getThemedLogo(isDark);
}
