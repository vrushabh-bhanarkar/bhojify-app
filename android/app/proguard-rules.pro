# Suppress warnings for Play Core deferred components
-dontwarn com.google.android.play.core.**

# SharedPreferences plugin R8 keep rules
-keep class io.flutter.plugins.sharedpreferences.** { *; }
-keep interface io.flutter.plugins.sharedpreferences.** { *; }
-keep class io.flutter.plugins.sharedpreferences.SharedPreferencesApiRegistrar {
    *;
}
-keep class io.flutter.plugins.sharedpreferences.SharedPreferencesAsyncApiRegistrar {
    *;
}

# Audioplayers plugin keep rules
-keep class xyz.luan.audioplayers.** { *; }

# Flutter core and embedding keep rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
