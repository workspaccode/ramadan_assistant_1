import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ramadan_assistant/core/design_system/app_text_styles.dart';

import 'ramadan_theme_extension.dart';

class AppTheme {
  AppTheme._();

  /// Glyphs Cairo lacks, such as the honorific ﷺ, come from Amiri Quran.
  static const fontFallback = [AppTextStyles.fontAmiriQuran];

  // ─── iOS System Colors ────────────────────────────────────────
  static const Color iosSystemGreen = Color(0xFF34C759);
  static const Color iosSystemRed = Color(0xFFFF3B30);
  static const Color iosSystemOrange = Color(0xFFFF9500);
  static const Color iosSystemBlue = Color(0xFF007AFF);
  static const Color iosSystemIndigo = Color(0xFF5856D6);

  static Color get primaryColor => _lightEmerald.primary;

  // Neutrals follow Apple's semantic colours and are shared by every
  // palette; a palette is only its tint (primary) and brand gold.
  // systemGroupedBackground, secondarySystemGroupedBackground and label are
  // Apple's values. secondaryLabel is 60% grey on iOS and below 4.5:1, so
  // text uses the nearest opaque grey that passes on every fill:
  // #636366 light (4.7:1 on a fill over the background), #AEAEB2 dark.

  // ─── DARK Extensions ─────────────────────────────────────────

  static const _darkEmerald = RamadanThemeExtension(
    primary: Color(0xFF4CC38A),
    secondary: Color(0xFFE0BF78),
    background: Color(0xFF000000),
    background2: Color(0xFF111113),
    cardSurface: Color(0xFF1C1C1E),
    glassSurface: Color(0xC71C1C1E),
    borderColor: Color(0xFF38383A),
    success: Color(0xFF4CC38A),
    error: Color(0xFFFF938A),
    warning: Color(0xFFEAB678),
    info: Color(0xFFA2C7D8),
    accent: Color(0xFFFFD85A),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFAEAEB2),
    textDim: Color(0xFF98989D),
  );

  static const _darkMidnight = RamadanThemeExtension(
    primary: Color(0xFF5E9EFF),
    secondary: Color(0xFFE0BF78),
    background: Color(0xFF000000),
    background2: Color(0xFF111113),
    cardSurface: Color(0xFF1C1C1E),
    glassSurface: Color(0xC71C1C1E),
    borderColor: Color(0xFF38383A),
    success: Color(0xFF5E9EFF),
    error: Color(0xFFFF938A),
    warning: Color(0xFFEAB678),
    info: Color(0xFFA2C7D8),
    accent: Color(0xFFFFD85A),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFAEAEB2),
    textDim: Color(0xFF98989D),
  );

  // Desert: one terracotta hue (20°) in both modes, like the other
  // palettes. It was maroon in light and khaki in dark.
  static const _darkDesert = RamadanThemeExtension(
    primary: Color(0xFFDC9774),
    secondary: Color(0xFFE0BF78),
    background: Color(0xFF000000),
    background2: Color(0xFF111113),
    cardSurface: Color(0xFF1C1C1E),
    glassSurface: Color(0xC71C1C1E),
    borderColor: Color(0xFF38383A),
    success: Color(0xFFDC9774),
    error: Color(0xFFFF938A),
    warning: Color(0xFFEAB678),
    info: Color(0xFFA2C7D8),
    accent: Color(0xFFFFD85A),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFAEAEB2),
    textDim: Color(0xFF98989D),
  );

  static const _darkOcean = RamadanThemeExtension(
    primary: Color(0xFF2EC4B6),
    secondary: Color(0xFFE0BF78),
    background: Color(0xFF000000),
    background2: Color(0xFF111113),
    cardSurface: Color(0xFF1C1C1E),
    glassSurface: Color(0xC71C1C1E),
    borderColor: Color(0xFF38383A),
    success: Color(0xFF2EC4B6),
    error: Color(0xFFFF938A),
    warning: Color(0xFFEAB678),
    info: Color(0xFFA2C7D8),
    accent: Color(0xFFFFD85A),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFAEAEB2),
    textDim: Color(0xFF98989D),
  );

  // ─── LIGHT Extensions ─────────────────────────────────────────

  static const _lightEmerald = RamadanThemeExtension(
    primary: Color(0xFF0B5844),
    secondary: Color(0xFF806016),
    background: Color(0xFFF2F2F7),
    background2: Color(0xFFF2F2F7),
    cardSurface: Color(0xFFFFFFFF),
    glassSurface: Color(0xF2FFFFFF),
    borderColor: Color(0xFFC6C6C8),
    success: Color(0xFF0B5844),
    error: Color(0xFFB83B36),
    warning: Color(0xFFAA6226),
    info: Color(0xFF386D86),
    accent: Color(0xFFFFD85A),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF636366),
    textDim: Color(0xFF636366),
  );

  static const _lightMidnight = RamadanThemeExtension(
    primary: Color(0xFF0B57D0),
    secondary: Color(0xFF806016),
    background: Color(0xFFF2F2F7),
    background2: Color(0xFFF2F2F7),
    cardSurface: Color(0xFFFFFFFF),
    glassSurface: Color(0xF2FFFFFF),
    borderColor: Color(0xFFC6C6C8),
    success: Color(0xFF0B57D0),
    error: Color(0xFFB83B36),
    warning: Color(0xFFAA6226),
    info: Color(0xFF386D86),
    accent: Color(0xFFFFD85A),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF636366),
    textDim: Color(0xFF636366),
  );

  static const _lightDesert = RamadanThemeExtension(
    primary: Color(0xFF864727),
    secondary: Color(0xFF806016),
    background: Color(0xFFF2F2F7),
    background2: Color(0xFFF2F2F7),
    cardSurface: Color(0xFFFFFFFF),
    glassSurface: Color(0xF2FFFFFF),
    borderColor: Color(0xFFC6C6C8),
    success: Color(0xFF864727),
    error: Color(0xFFB83B36),
    warning: Color(0xFFAA6226),
    info: Color(0xFF386D86),
    accent: Color(0xFFFFD85A),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF636366),
    textDim: Color(0xFF636366),
  );

  static const _lightOcean = RamadanThemeExtension(
    primary: Color(0xFF0D4F6B),
    secondary: Color(0xFF806016),
    background: Color(0xFFF2F2F7),
    background2: Color(0xFFF2F2F7),
    cardSurface: Color(0xFFFFFFFF),
    glassSurface: Color(0xF2FFFFFF),
    borderColor: Color(0xFFC6C6C8),
    success: Color(0xFF0D4F6B),
    error: Color(0xFFB83B36),
    warning: Color(0xFFAA6226),
    info: Color(0xFF386D86),
    accent: Color(0xFFFFD85A),
    textPrimary: Color(0xFF000000),
    textSecondary: Color(0xFF636366),
    textDim: Color(0xFF636366),
  );

  // ─── Palette Info (for Settings UI) ──────────────────────────

  static List<PaletteInfo> get availablePalettes => [
    PaletteInfo(
      id: 'emerald',
      nameAr: 'زمردي ذهبي',
      nameEn: 'Emerald Gold',
      primary: _lightEmerald.primary,
      secondary: _lightEmerald.secondary,
    ),
    PaletteInfo(
      id: 'midnight',
      nameAr: 'ليلي ملكي',
      nameEn: 'Midnight Royal',
      primary: _lightMidnight.primary,
      secondary: _lightMidnight.secondary,
    ),
    PaletteInfo(
      id: 'desert',
      nameAr: 'وردة صحراوية',
      nameEn: 'Desert Rose',
      primary: _lightDesert.primary,
      secondary: _lightDesert.secondary,
    ),
    PaletteInfo(
      id: 'ocean',
      nameAr: 'هدوء المحيط',
      nameEn: 'Ocean Calm',
      primary: _lightOcean.primary,
      secondary: _lightOcean.secondary,
    ),
  ];

  // ─── Public API ───────────────────────────────────────────────

  static ThemeData getDarkTheme(
    Locale locale, {
    String paletteId = 'emerald',
    double fontSizeMultiplier = 1.0,
  }) {
    return _buildTheme(
      ext: _getDarkExtension(paletteId),
      isDarkMode: true,
      locale: locale,
      fontSizeMultiplier: fontSizeMultiplier,
    );
  }

  static ThemeData getLightTheme(
    Locale locale, {
    String paletteId = 'emerald',
    double fontSizeMultiplier = 1.0,
  }) {
    return _buildTheme(
      ext: _getLightExtension(paletteId),
      isDarkMode: false,
      locale: locale,
      fontSizeMultiplier: fontSizeMultiplier,
    );
  }

  // ─── Extension Resolvers ──────────────────────────────────────

  static RamadanThemeExtension _getDarkExtension(String id) {
    switch (id) {
      case 'midnight':
        return _darkMidnight;
      case 'desert':
        return _darkDesert;
      case 'ocean':
        return _darkOcean;
      default:
        return _darkEmerald;
    }
  }

  static RamadanThemeExtension _getLightExtension(String id) {
    switch (id) {
      case 'midnight':
        return _lightMidnight;
      case 'desert':
        return _lightDesert;
      case 'ocean':
        return _lightOcean;
      default:
        return _lightEmerald;
    }
  }

  // ─── Font Family ──────────────────────────────────────────────

  static String? _getFontFamily(Locale locale) {
    return AppTextStyles.fontCairo;
  }

  // ─── Core Theme Builder ───────────────────────────────────────

  static ThemeData _buildTheme({
    required RamadanThemeExtension ext,
    required bool isDarkMode,
    required Locale locale,
    double fontSizeMultiplier = 1.0,
  }) {
    final fontFamily = _getFontFamily(locale);
    final baseTextTheme = isDarkMode
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;

    final textTheme = _buildTextTheme(
      base: baseTextTheme,
      fontFamily: fontFamily,
      textPrimary: ext.textPrimary,
      textSecondary: ext.textSecondary,
      multiplier: fontSizeMultiplier,
    );

    final fill = isDarkMode ? const Color(0x3D767680) : const Color(0x1F767680);
    final paletteId = ext == _darkEmerald || ext == _lightEmerald
        ? 'emerald'
        : ext == _darkMidnight || ext == _lightMidnight
        ? 'midnight'
        : ext == _darkDesert || ext == _lightDesert
        ? 'desert'
        : 'ocean';
    final colorScheme = ColorScheme(
      brightness: isDarkMode ? Brightness.dark : Brightness.light,
      primary: ext.primary,
      onPrimary: isDarkMode ? const Color(0xFF14231A) : Colors.white,
      // No tinted containers: Material's "container" roles are the
      // neutral fill with label-coloured content.
      primaryContainer: fill,
      onPrimaryContainer: ext.textPrimary,
      // No second hue: Material derives tertiary from secondary (the time
      // picker's AM/PM pill), so both are neutral.
      secondary: ext.textSecondary,
      onSecondary: ext.cardSurface,
      tertiary: ext.textSecondary,
      onTertiary: ext.cardSurface,
      tertiaryContainer: fill,
      onTertiaryContainer: ext.textPrimary,
      // Material tints raised surfaces (pickers, menus) with primary.
      surfaceTint: Colors.transparent,
      // Tonal buttons are iOS "gray" buttons: a neutral fill and a
      // label-coloured label.
      secondaryContainer: fill,
      onSecondaryContainer: ext.textPrimary,
      surface: ext.cardSurface,
      onSurface: ext.textPrimary,
      // Apple's tertiarySystemFill: the neutral fill for fields, chips,
      // tracks and the selected-tab capsule. Never a tint.
      surfaceContainerHighest: fill,
      error: ext.error,
      // Dark text on the light dark-mode error red (7.97:1); white there
      // would be 2.14:1.
      onError: isDarkMode ? const Color(0xFF3B0907) : Colors.white,
      outline: ext.borderColor,
      outlineVariant: ext.borderColor.withValues(alpha: 0.5),
    );

    final tonal = fill;

    return ThemeData(
      useMaterial3: true,
      // iOS behaviour on every device: Cupertino switches (through
      // Switch.adaptive), bouncing scroll, the chevron back button and the
      // iOS text-selection controls.
      platform: TargetPlatform.iOS,
      adaptations: [_IosSwitchAdaptation(ext.primary)],
      brightness: isDarkMode ? Brightness.dark : Brightness.light,
      primaryColor: ext.primary,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: ext.background,
      cardColor: ext.cardSurface,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      textTheme: textTheme,
      extensions: [ext],
      cupertinoOverrideTheme: getCupertinoTheme(
        isDarkMode: isDarkMode,
        locale: locale,
        fontSizeMultiplier: fontSizeMultiplier,
        paletteId: paletteId,
      ),

      // ─── Card ────────────────────────────────────────────────
      cardTheme: CardThemeData(
        color: ext.cardSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),

      // ─── AppBar ───────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: ext.background,
        foregroundColor: ext.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17 * fontSizeMultiplier,
          fontWeight: FontWeight.w600,
          color: ext.textPrimary,
        ),
        // Bar icons (back, actions) are never coloured.
        iconTheme: IconThemeData(color: ext.textPrimary, size: 22),
        systemOverlayStyle: isDarkMode
            ? const SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.light,
              )
            : const SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.dark,
              ),
      ),

      // ─── Bottom Navigation ────────────────────────────────────
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: ext.background2,
        selectedItemColor: ext.primary,
        unselectedItemColor: ext.textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 10 * fontSizeMultiplier,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 10 * fontSizeMultiplier,
          fontWeight: FontWeight.w500,
        ),
      ),

      // ─── Bottom Sheet ─────────────────────────────────────────
      // Grouped background in light, so white cards inside need no outline;
      // a lifted near-black in dark, below the card tone.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDarkMode ? ext.background2 : ext.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        showDragHandle: true,
        dragHandleColor: ext.textDim,
        dragHandleSize: const Size(36, 5),
      ),

      // ─── Dialog ───────────────────────────────────────────────
      dialogTheme: DialogThemeData(
        backgroundColor: ext.cardSurface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17 * fontSizeMultiplier,
          fontWeight: FontWeight.w600,
          color: ext.textPrimary,
        ),
      ),

      // ─── Elevated Button ──────────────────────────────────────
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: ext.primary,
          foregroundColor: colorScheme.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 17 * fontSizeMultiplier,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // ─── Filled Button ────────────────────────────────────────
      // Capsules, as on iOS.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 15 * fontSizeMultiplier,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // ─── Text Button ──────────────────────────────────────────
      // A secondary action is a grey capsule with a label-coloured label
      // (as iOS 26 alert buttons): text is never tinted, and a plain label
      // would not read as a button.
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ext.textPrimary,
          backgroundColor: tonal,
          disabledBackgroundColor: tonal.withValues(alpha: .5),
          minimumSize: const Size(64, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 15 * fontSizeMultiplier,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // ─── Outlined Button ──────────────────────────────────────
      // No outline: the same grey capsule as a text button.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ext.textPrimary,
          backgroundColor: tonal,
          disabledBackgroundColor: tonal.withValues(alpha: .5),
          side: BorderSide.none,
          minimumSize: const Size(64, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          shape: const StadiumBorder(),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 15 * fontSizeMultiplier,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      // ─── Switch ───────────────────────────────────────────────
      // Off state keeps a visible outline and thumb (M3), so a switch reads
      // as a control before it is turned on.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colorScheme.onPrimary
              : ext.textDim,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? ext.primary : tonal,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.transparent
              : ext.textDim,
        ),
        trackOutlineWidth: WidgetStateProperty.all(2),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: tonal,
        selectedColor: ext.primary,
        showCheckmark: false,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        // Unselected chips are plain labels on the grey fill; the chosen one
        // is filled with the tint.
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 15 * fontSizeMultiplier,
          color: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? colorScheme.onPrimary
                : ext.textPrimary,
          ),
        ),
      ),

      // ─── Segmented Button ─────────────────────────────────────
      // An iOS segmented control: a grey track and a white thumb (grey in
      // dark), label-coloured text. A selector, not an action, so no tint.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? (isDarkMode ? const Color(0xFF636366) : Colors.white)
                : tonal,
          ),
          foregroundColor: WidgetStatePropertyAll(ext.textPrimary),
          textStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontFamily: fontFamily,
              fontSize: 15 * fontSizeMultiplier,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w600
                  : FontWeight.w400,
            ),
          ),
        ),
      ),

      // ─── List Tile ────────────────────────────────────────────
      listTileTheme: ListTileThemeData(
        // Leading/trailing glyphs are decorative: secondary label grey.
        iconColor: ext.textSecondary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 12,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17 * fontSizeMultiplier,
          fontWeight: FontWeight.w400,
          color: ext.textPrimary,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13 * fontSizeMultiplier,
          fontWeight: FontWeight.w400,
          color: ext.textSecondary,
        ),
      ),

      // ─── Divider ──────────────────────────────────────────────
      // Apple's opaque separator as a true one-pixel hairline (thickness 0).
      dividerTheme: DividerThemeData(
        color: ext.borderColor,
        thickness: 0,
        indent: 16,
        endIndent: 0,
      ),

      // ─── Input ────────────────────────────────────────────────
      // The cursor and selection are controls and keep the tint; set here
      // so iOS fields don't fall back to the (neutral) Cupertino primary.
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: ext.primary,
        selectionColor: ext.primary.withValues(alpha: .3),
        selectionHandleColor: ext.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        // The grey fill of an iOS search field; no outline, even focused
        // (the caret shows focus).
        fillColor: tonal,
        // Field glyphs (search, clear) are grey, as in iOS.
        prefixIconColor: ext.textSecondary,
        suffixIconColor: ext.textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        // A focused field's label stays grey; the caret shows focus.
        floatingLabelStyle: TextStyle(
          fontFamily: fontFamily,
          color: ext.textSecondary,
        ),
        // textSecondary, not textDim: textDim on the focused dark fill was
        // 3.6:1.
        hintStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17 * fontSizeMultiplier,
          fontWeight: FontWeight.w400,
          color: ext.textSecondary,
        ),
      ),

      // ─── TabBar ───────────────────────────────────────────────
      tabBarTheme: TabBarThemeData(
        labelColor: ext.textPrimary,
        unselectedLabelColor: ext.textSecondary,
        // A tinted capsule behind the chosen tab, not an underline.
        indicator: ShapeDecoration(color: tonal, shape: const StadiumBorder()),
        indicatorSize: TabBarIndicatorSize.tab,
        splashBorderRadius: BorderRadius.circular(100),
        labelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13 * fontSizeMultiplier,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 13 * fontSizeMultiplier,
          fontWeight: FontWeight.w400,
        ),
        dividerColor: Colors.transparent,
      ),

      // ─── Chip ─────────────────────────────────────────────────

      // ─── Slider ───────────────────────────────────────────────
      sliderTheme: SliderThemeData(
        activeTrackColor: ext.primary,
        inactiveTrackColor: isDarkMode
            ? Colors.white.withValues(alpha: 0.15)
            : const Color(0xFFE5E5EA),
        thumbColor: Colors.white,
        overlayColor: ext.primary.withValues(alpha: 0.12),
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 14,
          elevation: 3,
        ),
      ),

      // ─── SnackBar ─────────────────────────────────────────────
      snackBarTheme: SnackBarThemeData(
        // A neutral dark toast, as iOS uses; its action is white, bold.
        backgroundColor: isDarkMode
            ? const Color(0xFF2C2C2E)
            : const Color(0xFF1C1C1E),
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 14 * fontSizeMultiplier,
          color: Colors.white,
        ),
        actionTextColor: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        behavior: SnackBarBehavior.floating,
      ),

      // ─── Progress Indicator ───────────────────────────────────
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: ext.primary,
        linearMinHeight: 4,
        linearTrackColor: tonal,
        circularTrackColor: tonal,
      ),

      // ─── FAB ──────────────────────────────────────────────────
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: ext.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 2,
        highlightElevation: 3,
        shape: const StadiumBorder(),
      ),

      // ─── Icons ────────────────────────────────────────────────
      iconTheme: IconThemeData(color: ext.textPrimary, size: 22),

      // ─── Date picker ──────────────────────────────────────────
      // Today is a grey ring with plain digits; only the chosen day is
      // filled with the tint.
      datePickerTheme: DatePickerThemeData(
        backgroundColor: ext.cardSurface,
        surfaceTintColor: Colors.transparent,
        headerForegroundColor: ext.textPrimary,
        todayForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colorScheme.onPrimary
              : ext.textPrimary,
        ),
        todayBorder: BorderSide(color: ext.textSecondary),
      ),
      // Icons are never coloured: icon-only buttons take the label colour
      // (decorative icons use the secondary label colour where drawn).
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: ext.textPrimary),
      ),

      // ─── Checkbox ─────────────────────────────────────────────
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return ext.primary;
          return Colors.transparent;
        }),
        checkColor: WidgetStateProperty.all(colorScheme.onPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: ext.textDim, width: 1.5),
      ),

      // iOS feedback: no ripple; a pressed row greys, as a table cell does.
      splashFactory: NoSplash.splashFactory,
      highlightColor: isDarkMode
          ? const Color(0x14FFFFFF)
          : const Color(0x14000000),
      splashColor: Colors.transparent,

      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  // ─── Text Theme Builder ───────────────────────────────────────

  static TextTheme _buildTextTheme({
    required TextTheme base,
    required String? fontFamily,
    required Color textPrimary,
    required Color textSecondary,
    double multiplier = 1.0,
  }) {
    // No tracking: Arabic letters join, and Cairo is spaced for Latin.
    // Cairo lacks ﷺ (U+FDFA); the bundled Amiri Quran font has it.
    TextStyle make(double size, FontWeight weight, Color color) {
      return TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFallback,
        fontSize: size * multiplier,
        fontWeight: weight,
        color: color,
      );
    }

    // One ramp, Apple's text styles: 34 / 28 / 22 / 20 / 17 / 15 / 13 / 11.
    // Roles that do the same job share a size, so a screen cannot drift
    // (see .claude/skills/sakina-design-rules).
    return base.copyWith(
      // Large Title: reserved for a root screen's title.
      displayLarge: make(34, FontWeight.w700, textPrimary),
      // Title 1: the one hero value on a screen.
      displayMedium: make(28, FontWeight.w700, textPrimary),
      // Title 2: a hero's secondary value, stat numbers.
      displaySmall: make(22, FontWeight.w700, textPrimary),
      headlineLarge: make(22, FontWeight.w700, textPrimary),
      // Title 3: section titles above cards.
      headlineMedium: make(20, FontWeight.w700, textPrimary),
      headlineSmall: make(20, FontWeight.w700, textPrimary),
      // Headline: nav titles, card titles, an emphasised row.
      titleLarge: make(17, FontWeight.w600, textPrimary),
      titleMedium: make(17, FontWeight.w600, textPrimary),
      // Subheadline, emphasised.
      titleSmall: make(15, FontWeight.w600, textPrimary),
      // Body: row titles and content; Subheadline: supporting text.
      bodyLarge: make(17, FontWeight.w400, textPrimary),
      bodyMedium: make(15, FontWeight.w400, textPrimary),
      // Footnote: captions, hints, section headers and footers.
      bodySmall: make(13, FontWeight.w400, textSecondary),
      // Controls (buttons, segments, chips), badges, tab labels.
      labelLarge: make(15, FontWeight.w600, textPrimary),
      labelMedium: make(13, FontWeight.w600, textSecondary),
      labelSmall: make(11, FontWeight.w400, textSecondary),
    );
  }

  // ─── Cupertino Theme ──────────────────────────────────────────

  static CupertinoThemeData getCupertinoTheme({
    required bool isDarkMode,
    String paletteId = 'emerald',
    Locale locale = const Locale('ar'),
    double fontSizeMultiplier = 1.0,
  }) {
    final ext = isDarkMode
        ? _getDarkExtension(paletteId)
        : _getLightExtension(paletteId);
    final fontFamily = _getFontFamily(locale);
    final textColor = ext.textPrimary;

    // Cupertino's primary colours labels and icons (dialog actions, nav-bar
    // buttons), which the rules keep neutral.
    return CupertinoThemeData(
      brightness: isDarkMode ? Brightness.dark : Brightness.light,
      primaryColor: textColor,
      scaffoldBackgroundColor: ext.background,
      barBackgroundColor: ext.background2.withValues(alpha: 0.94),
      textTheme: CupertinoTextThemeData(
        primaryColor: textColor,
        navLargeTitleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 34 * fontSizeMultiplier,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
        navTitleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17 * fontSizeMultiplier,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
        textStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17 * fontSizeMultiplier,
          color: textColor,
        ),
        actionTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17 * fontSizeMultiplier,
          color: textColor,
        ),
        tabLabelTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 10 * fontSizeMultiplier,
          color: textColor,
        ),
      ),
    );
  }
}

// ─── iOS Switch ───────────────────────────────────────────────────

/// Switch.adaptive draws a Cupertino switch here (the theme's platform is
/// iOS). Flutter drops the Material switch theme for it and turns it iOS
/// green; this keeps the white thumb and grey off track but turns it the
/// palette's colour when on.
class _IosSwitchAdaptation extends Adaptation<SwitchThemeData> {
  const _IosSwitchAdaptation(this.onColor);

  final Color onColor;

  @override
  SwitchThemeData adapt(ThemeData theme, SwitchThemeData defaultValue) {
    if (theme.platform != TargetPlatform.iOS &&
        theme.platform != TargetPlatform.macOS) {
      return defaultValue;
    }
    return SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? onColor : null,
      ),
    );
  }
}

// ─── Palette Info ─────────────────────────────────────────────────

class PaletteInfo {
  const PaletteInfo({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.primary,
    required this.secondary,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final Color primary;
  final Color secondary;
}
