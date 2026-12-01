import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_tokens.dart';

/// Sistema Centralizado de Temas Institucionales SINTRAP-PNP
/// Modos: Claro Ejecutivo (`lightTheme`) & Vigilia Nocturna (`darkTheme`).
/// Pareja tipográfica: `LibreFranklin` (display/titulares) + `Inter` (UI/tablas).
class AppTheme {
  const AppTheme._();

  static const String bodyFontFamily = 'Inter';
  static const String displayFontFamily = 'LibreFranklin';

  // ---------------------------------------------------------------------------
  // TEMA CLARO EJECUTIVO ("SINTRAP Editorial — Lienzo Perla & Azul Noche")
  // ---------------------------------------------------------------------------
  static final ThemeData lightTheme = _buildTheme(
    brightness: Brightness.light,
    semantic: AppSemanticTheme.light,
  );

  // ---------------------------------------------------------------------------
  // TEMA OSCURO INSTITUCIONAL ("Vigilia Nocturna PNP")
  // ---------------------------------------------------------------------------
  static final ThemeData darkTheme = _buildTheme(
    brightness: Brightness.dark,
    semantic: AppSemanticTheme.dark,
  );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required AppSemanticTheme semantic,
  }) {
    final bool isDark = brightness == Brightness.dark;
    final ColorScheme colorScheme = ColorScheme(
      brightness: brightness,
      primary: isDark ? semantic.goldAccent : semantic.actionPrimary,
      onPrimary: isDark ? AppColors.primaryDark : Colors.white,
      secondary: semantic.goldAccent,
      onSecondary: AppColors.primaryDark,
      error: semantic.emergencyCrimson,
      onError: Colors.white,
      surface: semantic.surfaceCard,
      onSurface: semantic.textPrimary,
      surfaceContainerHighest: semantic.surfaceSubtle,
      onSurfaceVariant: semantic.textSecondary,
      outline: semantic.borderHairline,
      outlineVariant: semantic.inputBorder,
    );

    final TextTheme textTheme = TextTheme(
      headlineLarge: TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: semantic.textPrimary,
        letterSpacing: -0.6,
        height: 1.15,
      ),
      headlineMedium: TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: semantic.textPrimary,
        letterSpacing: -0.4,
        height: 1.2,
      ),
      headlineSmall: TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: semantic.textPrimary,
        letterSpacing: -0.25,
        height: 1.25,
      ),
      titleLarge: TextStyle(
        fontFamily: displayFontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: semantic.textPrimary,
        letterSpacing: -0.15,
      ),
      titleMedium: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: semantic.textPrimary,
      ),
      titleSmall: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: semantic.textSecondary,
      ),
      bodyLarge: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: semantic.textPrimary,
        height: 1.48,
      ),
      bodyMedium: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        color: semantic.textSecondary,
        height: 1.45,
      ),
      bodySmall: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: semantic.textMuted,
        height: 1.4,
      ),
      labelLarge: const TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      labelSmall: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        color: semantic.eyebrowGold,
        letterSpacing: 1.3,
      ),
    );

    final OutlineInputBorder baseInputBorder = OutlineInputBorder(
      borderRadius: AppRadii.inputRadius,
      borderSide: BorderSide(
        color: semantic.inputBorder,
        width: AppBorders.hairline,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: bodyFontFamily,
      colorScheme: colorScheme,
      extensions: <ThemeExtension<dynamic>>[semantic],
      primaryColor: AppColors.primaryColor,
      primaryColorLight: AppColors.primaryColorLight,
      scaffoldBackgroundColor: semantic.canvasBg,
      textTheme: textTheme,
      dividerTheme: DividerThemeData(
        color: semantic.borderHairline,
        thickness: AppBorders.hairline,
        space: AppSpacing.md,
      ),
      iconTheme: IconThemeData(
        color: semantic.textSecondary,
        size: 20,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: semantic.surfaceCard,
        foregroundColor: semantic.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: semantic.textPrimary,
          letterSpacing: -0.25,
        ),
        iconTheme: IconThemeData(color: semantic.textPrimary, size: 22),
        shape: Border(
          bottom: BorderSide(
            color: semantic.topbarBorder,
            width: AppBorders.hairline,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: semantic.surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs / 1.3),
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.cardRadius,
          side: BorderSide(
            color: semantic.borderHairline,
            width: AppBorders.hairline,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: isDark
            ? AppButtonStyles.goldButtonStyle
            : AppButtonStyles.primaryButtonStyle,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: isDark
            ? AppButtonStyles.goldButtonStyle
            : AppButtonStyles.primaryButtonStyle,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor:
              isDark ? semantic.goldAccent : semantic.actionPrimary,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
          textStyle: const TextStyle(
            fontFamily: bodyFontFamily,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: semantic.inputFill,
        isDense: false,
        constraints: const BoxConstraints(minHeight: AppSpacing.inputMinHeight),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 2,
        ),
        hintStyle: TextStyle(color: semantic.textMuted, fontSize: 14),
        labelStyle: TextStyle(color: semantic.textSecondary, fontSize: 13.5),
        floatingLabelStyle: TextStyle(
          color: semantic.inputFocusBorder,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        prefixIconColor: semantic.textSecondary,
        suffixIconColor: semantic.textSecondary,
        border: baseInputBorder,
        enabledBorder: baseInputBorder,
        disabledBorder: OutlineInputBorder(
          borderRadius: AppRadii.inputRadius,
          borderSide: BorderSide(
            color: semantic.borderHairline.withValues(alpha: 0.6),
            width: AppBorders.hairline,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadii.inputRadius,
          borderSide: BorderSide(
            color: semantic.inputFocusBorder,
            width: AppBorders.focus,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadii.inputRadius,
          borderSide: BorderSide(
            color: semantic.emergencyCrimson,
            width: AppBorders.hairline,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadii.inputRadius,
          borderSide: BorderSide(
            color: semantic.emergencyCrimson,
            width: AppBorders.focus,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: semantic.actionSoftBg,
        selectedColor: semantic.brandNavy,
        secondarySelectedColor: semantic.brandNavy,
        side: BorderSide(
          color: semantic.borderHairline,
          width: AppBorders.hairline,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.pillRadius),
        labelStyle: TextStyle(
          fontFamily: bodyFontFamily,
          color: semantic.textPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xxs,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: semantic.surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.modalRadius,
          side: BorderSide(
            color: semantic.borderHairline,
            width: AppBorders.hairline,
          ),
        ),
        titleTextStyle: TextStyle(
          fontFamily: displayFontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: semantic.textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontFamily: bodyFontFamily,
          fontSize: 13.5,
          color: semantic.textSecondary,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: semantic.surfaceCard,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: semantic.surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadii.modal),
          ),
          side: BorderSide(
            color: semantic.borderHairline,
            width: AppBorders.hairline,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.sidebarTop,
        contentTextStyle: const TextStyle(
          fontFamily: bodyFontFamily,
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.inputRadius,
          side: BorderSide(
            color: AppColors.goldBrass.withValues(alpha: 0.4),
            width: AppBorders.hairline,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: semantic.goldAccent,
        labelColor: isDark ? semantic.goldAccent : semantic.brandNavy,
        unselectedLabelColor: semantic.textSecondary,
        dividerColor: semantic.borderHairline,
        labelStyle: const TextStyle(
          fontFamily: bodyFontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: bodyFontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: semantic.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.tileRadius,
          side: BorderSide(
            color: semantic.borderHairline,
            width: AppBorders.hairline,
          ),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.primaryDark,
          borderRadius: AppRadii.badgeRadius,
          border: Border.all(
            color: AppColors.sidebarBorder,
            width: AppBorders.hairline,
          ),
        ),
        textStyle: const TextStyle(
          fontFamily: bodyFontFamily,
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: isDark ? semantic.goldAccent : semantic.actionPrimary,
        linearTrackColor: semantic.actionSoftBg,
        circularTrackColor: semantic.actionSoftBg,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: isDark ? semantic.goldAccent : semantic.actionPrimary,
        selectionColor: (isDark ? semantic.goldAccent : semantic.actionPrimary)
            .withValues(alpha: 0.24),
        selectionHandleColor:
            isDark ? semantic.goldAccent : semantic.actionPrimary,
      ),
    );
  }
}

/// Presets globales de botones alineados a `executive.css` y `refinamiento.css`.
class AppButtonStyles {
  const AppButtonStyles._();

  static final ButtonStyle primaryButtonStyle = ElevatedButton.styleFrom(
    foregroundColor: AppColors.buttonTextColor,
    backgroundColor: AppColors.actionBlue,
    disabledForegroundColor: AppColors.textColorMuted,
    disabledBackgroundColor: AppColors.actionSoftBg,
    minimumSize: const Size(0, AppSpacing.buttonMinHeight),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm + 1,
    ),
    textStyle: const TextStyle(
      fontFamily: AppTheme.bodyFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w700,
    ),
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
  ).copyWith(
    overlayColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.hovered)) {
        return AppColors.actionBlueHover.withValues(alpha: 0.16);
      }
      if (states.contains(WidgetState.pressed)) {
        return Colors.white.withValues(alpha: 0.12);
      }
      return null;
    }),
  );

  static ButtonStyle secondaryButtonStyle({bool isDark = false}) {
    final semantic = isDark ? AppSemanticTheme.dark : AppSemanticTheme.light;
    return OutlinedButton.styleFrom(
      foregroundColor: semantic.textPrimary,
      backgroundColor: isDark ? semantic.surfaceSubtle : semantic.surfaceCard,
      minimumSize: const Size(0, AppSpacing.buttonMinHeight),
      side: BorderSide(
        color: isDark ? AppColors.borderDarkInput : AppColors.borderMedium,
        width: AppBorders.hairline,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
      textStyle: const TextStyle(
        fontFamily: AppTheme.bodyFontFamily,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
      ),
    ).copyWith(
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.hovered) ||
            states.contains(WidgetState.focused)) {
          return BorderSide(
            color: AppColors.goldBrass,
            width: AppBorders.hairline,
          );
        }
        return BorderSide(
          color: isDark ? AppColors.borderDarkInput : AppColors.borderMedium,
          width: AppBorders.hairline,
        );
      }),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.hovered)) {
          return isDark
              ? AppColors.surfaceDarkSubtle
              : AppColors.actionSoftHoverBg;
        }
        return isDark ? semantic.surfaceSubtle : semantic.surfaceCard;
      }),
    );
  }

  static final ButtonStyle goldButtonStyle = ElevatedButton.styleFrom(
    foregroundColor: AppColors.primaryDark,
    backgroundColor: AppColors.accentColor,
    minimumSize: const Size(0, AppSpacing.buttonMinHeight),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm + 1,
    ),
    textStyle: const TextStyle(
      fontFamily: AppTheme.bodyFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w800,
    ),
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
  );

  static final ButtonStyle dangerButtonStyle = ElevatedButton.styleFrom(
    foregroundColor: Colors.white,
    backgroundColor: AppColors.errorColor,
    minimumSize: const Size(0, AppSpacing.buttonMinHeight),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.sm + 1,
    ),
    textStyle: const TextStyle(
      fontFamily: AppTheme.bodyFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w700,
    ),
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
  );
}
