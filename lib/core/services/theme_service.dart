import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

/// Holds the look of the app: light, dark or same as phone, and one accent.
class ThemeService extends GetxService {
  static const leaf = Color(0xFF2A7A38);
  static const accents = {
    'Leaf': leaf,
    'Berry': Color(0xFFA03463),
    'Ocean': Color(0xFF2458B8),
    'Sunset': Color(0xFFB4481C),
  };

  static const _modeKey = 'theme_mode_v2';
  static const _oldDarkKey = 'theme_mode';
  static const _wallpaperKey = 'use_dynamic_color';
  static const _accentKey = 'seed_color';

  final _box = GetStorage();

  final mode = ThemeMode.system.obs;
  final accent = leaf.obs;
  final matchWallpaper = false.obs;

  /// The phone's own colour, when it offers one.
  final wallpaper = Rxn<Color>();

  @override
  void onInit() {
    super.onInit();
    final saved = _box.read(_modeKey);
    final oldDark = _box.read(_oldDarkKey);
    mode.value = saved is String
        ? ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system
        : oldDark is bool
        ? (oldDark ? ThemeMode.dark : ThemeMode.light)
        : ThemeMode.system;
    matchWallpaper.value = _box.read(_wallpaperKey) == true;
    final c = _box.read(_accentKey);
    if (c is int) accent.value = Color(c);
  }

  void setMode(ThemeMode m) {
    mode.value = m;
    _box.write(_modeKey, m.name);
  }

  void setAccent(Color c) {
    accent.value = c;
    setMatchWallpaper(false);
    _box.write(_accentKey, c.toARGB32());
  }

  void setMatchWallpaper(bool on) {
    matchWallpaper.value = on;
    _box.write(_wallpaperKey, on);
  }

  Color get _seed =>
      (matchWallpaper.value ? wallpaper.value : null) ?? accent.value;

  ThemeData get light => buildTheme(Brightness.light, _seed);
  ThemeData get dark => buildTheme(Brightness.dark, _seed);

  static ThemeData buildTheme(Brightness brightness, Color seed) {
    final isDark = brightness == Brightness.dark;
    // Keep any chosen colour readable against the page.
    var primary = isDark ? Color.lerp(seed, Colors.white, .5)! : seed;
    while (!isDark && primary.computeLuminance() > .18) {
      primary = Color.lerp(primary, Colors.black, .1)!;
    }

    final ink = isDark ? const Color(0xFFF1F3ED) : const Color(0xFF171A14);
    final muted = isDark ? const Color(0xFFA2A89B) : const Color(0xFF666B60);
    final page = isDark ? const Color(0xFF131512) : Colors.white;
    final fill = isDark ? const Color(0xFF1F221D) : const Color(0xFFF3F4F0);
    final line = isDark ? const Color(0xFF2A2D27) : const Color(0xFFE9EBE5);

    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness)
        .copyWith(
          primary: primary,
          onPrimary: isDark ? const Color(0xFF10180F) : Colors.white,
          surface: page,
          onSurface: ink,
          onSurfaceVariant: muted,
          surfaceContainerLowest: page,
          surfaceContainerLow: page,
          surfaceContainer: page,
          surfaceContainerHigh: page,
          surfaceContainerHighest: fill,
          surfaceTint: Colors.transparent,
          outline: muted,
          outlineVariant: line,
          error: isDark ? const Color(0xFFFF9A86) : const Color(0xFFB3301A),
          inverseSurface: ink,
          onInverseSurface: page,
        );

    TextStyle t(double size, double height, FontWeight w, [double ls = 0]) =>
        TextStyle(
          fontFamily: 'Figtree',
          fontSize: size,
          height: height / size,
          fontWeight: w,
          letterSpacing: ls,
          color: ink,
        );
    const bold = FontWeight.w700, semi = FontWeight.w600;
    const regular = FontWeight.w400;

    return ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: page,
      fontFamily: 'Figtree',
      splashFactory: NoSplash.splashFactory,
      highlightColor: ink.withValues(alpha: .05),
      textTheme: TextTheme(
        displayLarge: t(72, 72, bold, -3),
        displayMedium: t(56, 58, bold, -2),
        headlineLarge: t(34, 40, bold, -1),
        headlineMedium: t(26, 32, bold, -.5),
        titleLarge: t(18, 24, bold),
        titleMedium: t(16, 22, semi),
        bodyLarge: t(16, 22, regular),
        bodyMedium: t(16, 22, regular),
        bodySmall: t(14, 19, regular).copyWith(color: muted),
        labelLarge: t(16, 22, semi),
        labelMedium: t(15, 20, semi),
        labelSmall: t(13, 16, semi).copyWith(color: muted),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(44, 44),
          padding: EdgeInsets.zero,
          textStyle: const TextStyle(
            fontFamily: 'Figtree',
            fontSize: 16,
            fontWeight: semi,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        elevation: 0,
        backgroundColor: ink,
        contentTextStyle: t(16, 22, regular).copyWith(color: page),
        actionTextColor: page,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
