import 'package:material_ui/material_ui.dart';

/// Brand palette, taken from the Manarat logo: deep navy, warm brass and
/// sage on a parchment ground.
abstract final class AppColors {
  static const navy = Color(0xFF1F3550);
  static const navyDeep = Color(0xFF14243A);
  static const brass = Color(0xFFA9824F);
  static const brassSoft = Color(0xFFD9BE94);
  static const sage = Color(0xFF56635A);
  static const parchment = Color(0xFFF7F4ED);
  static const ink = Color(0xFF10141A);

  static const success = Color(0xFF2F7D5B);
  static const warning = Color(0xFFB7791F);
  static const danger = Color(0xFFB3402E);
}

/// Semantic colours that are not part of [ColorScheme].
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.success,
    required this.onSuccessContainer,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.heroStart,
    required this.heroEnd,
  });

  final Color success;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color heroStart;
  final Color heroEnd;

  static const light = AppPalette(
    success: AppColors.success,
    successContainer: Color(0xFFDDEFE5),
    onSuccessContainer: Color(0xFF14462F),
    warning: AppColors.warning,
    warningContainer: Color(0xFFF8EBCF),
    onWarningContainer: Color(0xFF5C3B08),
    heroStart: AppColors.navy,
    heroEnd: AppColors.navyDeep,
  );

  static const dark = AppPalette(
    success: Color(0xFF7FCBA4),
    successContainer: Color(0xFF173A2A),
    onSuccessContainer: Color(0xFFBEE8D2),
    warning: Color(0xFFE4B768),
    warningContainer: Color(0xFF3D2C0C),
    onWarningContainer: Color(0xFFF5DFB0),
    heroStart: Color(0xFF1A2B42),
    heroEnd: Color(0xFF0D141D),
  );

  @override
  AppPalette copyWith() => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      success: Color.lerp(success, other.success, t)!,
      successContainer: Color.lerp(successContainer, other.successContainer, t)!,
      onSuccessContainer: Color.lerp(onSuccessContainer, other.onSuccessContainer, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningContainer: Color.lerp(warningContainer, other.warningContainer, t)!,
      onWarningContainer: Color.lerp(onWarningContainer, other.onWarningContainer, t)!,
      heroStart: Color.lerp(heroStart, other.heroStart, t)!,
      heroEnd: Color.lerp(heroEnd, other.heroEnd, t)!,
    );
  }
}

extension ThemeContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}

abstract final class AppTheme {
  static const bodyFont = 'IBMPlexSansArabic';
  static const displayFont = 'Amiri';

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.navy,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFDCE5F0),
    onPrimaryContainer: AppColors.navyDeep,
    secondary: AppColors.brass,
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFF3E7D3),
    onSecondaryContainer: Color(0xFF4A3516),
    tertiary: AppColors.sage,
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFE1E7E2),
    onTertiaryContainer: Color(0xFF27302A),
    error: AppColors.danger,
    onError: Colors.white,
    errorContainer: Color(0xFFF9E0DB),
    onErrorContainer: Color(0xFF5E1A10),
    surface: Colors.white,
    onSurface: AppColors.ink,
    onSurfaceVariant: Color(0xFF5A6370),
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Color(0xFFFBF9F4),
    surfaceContainer: Color(0xFFF4F0E7),
    surfaceContainerHigh: Color(0xFFEDE8DC),
    surfaceContainerHighest: Color(0xFFE6E0D2),
    outline: Color(0xFFB9B2A2),
    outlineVariant: Color(0xFFE2DCCE),
    shadow: Color(0x1A14243A),
    scrim: Color(0x8010141A),
    inverseSurface: AppColors.navyDeep,
    onInverseSurface: Colors.white,
    inversePrimary: Color(0xFFA9C1DE),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFA9C1DE),
    onPrimary: Color(0xFF0F2136),
    primaryContainer: Color(0xFF26405F),
    onPrimaryContainer: Color(0xFFDCE8F6),
    secondary: Color(0xFFD9BE94),
    onSecondary: Color(0xFF3A2A10),
    secondaryContainer: Color(0xFF4B3A1F),
    onSecondaryContainer: Color(0xFFF3E3C8),
    tertiary: Color(0xFFB4C3B8),
    onTertiary: Color(0xFF1F2A23),
    tertiaryContainer: Color(0xFF364139),
    onTertiaryContainer: Color(0xFFDCE6DE),
    error: Color(0xFFF0A092),
    onError: Color(0xFF4A120A),
    errorContainer: Color(0xFF5C2118),
    onErrorContainer: Color(0xFFFBDAD4),
    surface: Color(0xFF151C26),
    onSurface: Color(0xFFE9ECF0),
    onSurfaceVariant: Color(0xFFA5AEBB),
    surfaceContainerLowest: Color(0xFF0C1118),
    surfaceContainerLow: Color(0xFF121821),
    surfaceContainer: Color(0xFF1A222E),
    surfaceContainerHigh: Color(0xFF222B38),
    surfaceContainerHighest: Color(0xFF2B3543),
    outline: Color(0xFF596475),
    outlineVariant: Color(0xFF2C3644),
    shadow: Colors.black,
    scrim: Color(0xB3000000),
    inverseSurface: Color(0xFFE9ECF0),
    onInverseSurface: Color(0xFF151C26),
    inversePrimary: AppColors.navy,
  );

  static ThemeData get light => _build(_lightScheme, AppColors.parchment, AppPalette.light);

  static ThemeData get dark => _build(_darkScheme, const Color(0xFF0F141B), AppPalette.dark);

  static ThemeData _build(ColorScheme scheme, Color background, AppPalette palette) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamily: bodyFont,
      extensions: [palette],
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
    );

    TextStyle display(TextStyle? style, double size, {double height = 1.35}) => style!.copyWith(
          fontFamily: displayFont,
          fontSize: size,
          fontWeight: FontWeight.w700,
          height: height,
          letterSpacing: 0,
          color: scheme.onSurface,
        );

    TextStyle body(TextStyle? style, double size, FontWeight weight, {double height = 1.6}) =>
        style!.copyWith(fontSize: size, fontWeight: weight, height: height, letterSpacing: 0);

    final t = base.textTheme;
    final textTheme = t.copyWith(
      displayLarge: display(t.displayLarge, 52, height: 1.25),
      displayMedium: display(t.displayMedium, 42, height: 1.3),
      displaySmall: display(t.displaySmall, 34),
      headlineLarge: display(t.headlineLarge, 30),
      headlineMedium: display(t.headlineMedium, 26),
      headlineSmall: display(t.headlineSmall, 22),
      titleLarge: body(t.titleLarge, 19, FontWeight.w700, height: 1.5),
      titleMedium: body(t.titleMedium, 16, FontWeight.w600, height: 1.5),
      titleSmall: body(t.titleSmall, 14, FontWeight.w600, height: 1.5),
      bodyLarge: body(t.bodyLarge, 16, FontWeight.w400, height: 1.8),
      bodyMedium: body(t.bodyMedium, 14.5, FontWeight.w400, height: 1.75),
      bodySmall: body(t.bodySmall, 12.5, FontWeight.w400).copyWith(color: scheme.onSurfaceVariant),
      labelLarge: body(t.labelLarge, 14.5, FontWeight.w600, height: 1.3),
      labelMedium: body(t.labelMedium, 12.5, FontWeight.w600, height: 1.3),
      labelSmall: body(t.labelSmall, 11.5, FontWeight.w500, height: 1.3),
    );

    const radius = BorderRadius.all(Radius.circular(12));
    final buttonShape = const RoundedRectangleBorder(borderRadius: radius);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 20, vertical: 14);

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1, thickness: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: buttonShape,
          padding: buttonPadding,
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          padding: buttonPadding,
          minimumSize: const Size(48, 48),
          side: BorderSide(color: scheme.outline),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: buttonShape,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          minimumSize: const Size(44, 44),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.outlineVariant)),
        enabledBorder:
            OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.outlineVariant)),
        focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.primary, width: 1.6)),
        errorBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.error)),
        focusedErrorBorder:
            OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.error, width: 1.6)),
        labelStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        hintStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: 0.7)),
        errorMaxLines: 3,
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: textTheme.labelMedium,
        backgroundColor: scheme.surface,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(20))),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        shape: const RoundedRectangleBorder(borderRadius: radius),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelSmall),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primaryContainer,
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(color: scheme.primary),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      listTileTheme: ListTileThemeData(
        shape: const RoundedRectangleBorder(borderRadius: radius),
        titleTextStyle: textTheme.titleSmall?.copyWith(color: scheme.onSurface),
        subtitleTextStyle: textTheme.bodySmall,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.secondary,
        linearTrackColor: scheme.surfaceContainerHigh,
        circularTrackColor: scheme.surfaceContainerHigh,
      ),
      tooltipTheme: TooltipThemeData(
        textStyle: textTheme.labelSmall?.copyWith(color: scheme.onInverseSurface),
        decoration: BoxDecoration(color: scheme.inverseSurface, borderRadius: BorderRadius.circular(8)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      tabBarTheme: TabBarThemeData(
        labelStyle: textTheme.labelLarge,
        unselectedLabelStyle: textTheme.labelLarge,
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: scheme.secondary,
        dividerColor: scheme.outlineVariant,
      ),
    );
  }
}
