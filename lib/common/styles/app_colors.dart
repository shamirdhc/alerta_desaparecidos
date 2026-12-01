import 'package:flutter/material.dart';

/// Sistema de Color Unificado Institucional "SINTRAP-PNP · Comando Cívico"
/// Extraído directamente de la referencia oficial `diritptim.pe` (`executive.css`,
/// `refinamiento.css`, `overview.css`, `login.css`, `mobile.css`):
/// Azul Noche (`#0E2336` / `#143046` / `#071520`), Latón Dorado (`#D3AE68` / `#C9AB6E`),
/// Lienzo Perla (`#F3F6F9` / `#EDF1F6`) y semántica reservada de emergencia 114/AMBER.
class AppColors {
  const AppColors._();

  // Identidad Principal PNP (Azul Noche Institucional SINTRAP)
  static const Color primaryColor = Color(0xFF0E2336);
  static const Color primaryColorLight = Color(0xFF1C394E);
  static const Color primaryDark = Color(0xFF071520);
  static const Color policeNavy = Color(0xFF0E2336);
  static const Color policeBlue = Color(0xFF173044);
  static const Color tacticalSlate = Color(0xFF28465C);
  static const Color obsidianNavy = Color(0xFF07111B);

  // Escalera Azul Acero de Acciones Primarias (`executive.css` / `refinamiento.css`)
  static const Color actionBlue = Color(0xFF294E6A);
  static const Color actionBlueHover = Color(0xFF1D3C54);
  static const Color actionBlueTop = Color(0xFF30587A);
  static const Color actionBlueBottom = Color(0xFF264A67);
  static const Color actionSoftBg = Color(0xFFEDF2F6);
  static const Color actionSoftHoverBg = Color(0xFFFBF8F1);

  // Degradado Menú Lateral (`refinamiento.css`: 175deg #143046 -> #0C2132 -> #071520)
  static const Color sidebarTop = Color(0xFF143046);
  static const Color sidebarMid = Color(0xFF0C2132);
  static const Color sidebarBottom = Color(0xFF071520);
  static const Color sidebarBorder = Color(0xFF263D4E);
  static const Color sidebarDivider = Color(0x1FFFFFFF);
  static const Color sidebarActiveStart = Color(0xFF334F64);
  static const Color sidebarActiveEnd = Color(0xFF243C4F);
  static const Color sidebarHoverBg = Color(0xFF203A4D);
  static const Color sidebarItemFg = Color(0xFFC3D1DD);
  static const Color sidebarMutedFg = Color(0xFF8EA2B5);
  static const Color sidebarBrandSubFg = Color(0xFFA6B7C5);
  static const Color sidebarActiveFg = Color(0xFFF4DFAA);
  static const Color sidebarBrassStripe = Color(0xFFD0B06E);

  // Distintivo Latón / Dorado Arena Mate (`executive.css` --gold & highlights)
  static const Color accentColor = Color(0xFFD3AE68);
  static const Color goldLight = Color(0xFFF5F2EB); // Fondo "Lectura Ejecutiva"
  static const Color goldSoftBorder = Color(0xFFE4DDCE);
  static const Color goldDark = Color(0xFF8C713D);
  static const Color goldBrass = Color(0xFFB99958);
  static const Color goldAmber = Color(0xFFD0B06E);
  static const Color goldBadgeFg = Color(0xFF9A7C43);
  static const Color goldBadgeBg = Color(0xFFF5F0E4);

  // Estados Semánticos Estrictos (Reservados para alerta real, retorno o error)
  static const Color errorColor = Color(0xFFE11D48); // Emergency Crimson (AMBER / 114)
  static const Color dangerDark = Color(0xFFB42318);
  static const Color emergencyLight = Color(0xFFFFF1F2);
  static const Color successColor = Color(0xFF059669); // Esmeralda Retorno
  static const Color successLight = Color(0xFFECFDF5);
  static const Color warningColor = Color(0xFFD97706); // Ámbar preventivo
  static const Color warningLight = Color(0xFFFEF3C7);
  static const Color infoColor = Color(0xFF315B78); // Azul Acero Institucional

  // Tonos KPI Ejecutivos Desaturados (`overview.css` / `executive.css`)
  static const Color kpiSteelBlue = Color(0xFF315B78);
  static const Color kpiSlateNavy = Color(0xFF3D5B75);
  static const Color kpiMutedPurple = Color(0xFF5E5071);
  static const Color kpiTerracotta = Color(0xFF936A70);
  static const Color kpiBronzeGold = Color(0xFF958450);

  // Tipografía y Contrastes WCAG AA/AAA
  static const Color textColorPrimary = Color(0xFF203346);
  static const Color textColorHeading = Color(0xFF13293B);
  static const Color textColorSecondary = Color(0xFF526475);
  static const Color textColorMuted = Color(0xFF718496);
  static const Color textColorInverse = Color(0xFFFFFFFF);
  static const Color buttonTextColor = Color(0xFFFFFFFF);

  // Superficies y Fondos Ejecutivos (Modo Claro + Vigilia Oscura)
  static const Color backgroundColor = Color(0xFFF3F6F9); // Lienzo Perla Oficial
  static const Color canvasSubtleRefined = Color(0xFFEDF1F6);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF8FAFC);
  static const Color surfaceDark = Color(0xFF071520);
  static const Color surfaceDarkElevated = Color(0xFF0E2132);
  static const Color surfaceDarkSubtle = Color(0xFF142B3F);
  static const Color surfaceGlass = Color(0xE8FFFFFF);
  static const Color surfaceGlassUltraLight = Color(0xFAFFFFFF);
  static const Color surfaceGlassDark = Color(0xEB0C2132);
  static const Color surfaceGlassNavy = Color(0xF00E2336);

  // Bordes Finos (1px Hairline) y Estados de Enfoque
  static const Color borderSubtle = Color(0xFFDCE4EB);
  static const Color borderMedium = Color(0xFFD0DBE4);
  static const Color borderInput = Color(0xFFCFD8E3);
  static const Color borderFocus = Color(0xFF4A6F8C);
  static const Color borderDarkSubtle = Color(0xFF22384C);
  static const Color borderDarkInput = Color(0xFF2E4963);
  static const Color glassBorder = Color(0x26FFFFFF);
  static const Color glassBorderLight = Color(0xFFDCE4EB);
  static const Color glassHighlight = Color(0x55FFFFFF);
  static const Color ambientGlowCyan = Color(0x14315B78);
  static const Color ambientGlowGold = Color(0x24C9AB6E);

  // Gradientes Oficiales SINTRAP-PNP
  static const LinearGradient sidebarGradient = LinearGradient(
    colors: [sidebarTop, sidebarMid, sidebarBottom],
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient sidebarActivePillGradient = LinearGradient(
    colors: [sidebarActiveStart, sidebarActiveEnd],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient policeHeroGradient = LinearGradient(
    colors: [Color(0xFF13293B), Color(0xFF1F3A50), Color(0xFF2C4D66)],
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient policeCardGradient = LinearGradient(
    colors: [Color(0xFF143046), Color(0xFF0C2132)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient primaryButtonGradient = LinearGradient(
    colors: [actionBlueTop, actionBlueBottom],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient loginGoldButtonGradient = LinearGradient(
    colors: [Color(0xFFEACB80), Color(0xFFC59A4D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient emergencyCardGradient = LinearGradient(
    colors: [Color(0xFFBE123C), Color(0xFFE11D48)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient goldBadgeGradient = LinearGradient(
    colors: [Color(0xFFD3AE68), Color(0xFFC59B47)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient surfaceCardGradient = LinearGradient(
    colors: [Color(0xFFFFFFFF), Color(0xFFF8FAFC)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient glassSpecularGradient = LinearGradient(
    colors: [Color(0x40FFFFFF), Color(0x12FFFFFF), Color(0x04FFFFFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Tokens semánticos reactivos a Modo Claro / Modo Oscuro accesible vía `context.semantic`.
/// Centraliza colores de navegación, superficies, inputs, botones, KPIs y estados.
@immutable
class AppSemanticTheme extends ThemeExtension<AppSemanticTheme> {
  // Superficies & Lienzos
  final Color canvasBg;
  final Color surfaceCard;
  final Color surfaceSubtle;
  final Color borderHairline;

  // Identidad & Lectura Ejecutiva
  final Color brandNavy;
  final Color sidebarActivePill;
  final Color goldAccent;
  final Color eyebrowGold;
  final Color execNoteBg;
  final Color execNoteBorder;

  // Tipografía
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  // Semántica Estricta
  final Color emergencyCrimson;
  final Color foundEmerald;
  final Color warningAmber;

  // Tonos KPI Desaturados
  final Color kpiSteelBlue;
  final Color kpiSlateNavy;
  final Color kpiMutedPurple;
  final Color kpiTerracotta;
  final Color kpiBronzeGold;

  // Navegación Sidebar / Drawer / Topbar / Bottom Bar
  final Color sidebarTop;
  final Color sidebarMid;
  final Color sidebarBottom;
  final Color sidebarBorder;
  final Color sidebarItemText;
  final Color sidebarItemMuted;
  final Color sidebarActiveStart;
  final Color sidebarActiveEnd;
  final Color sidebarActiveText;
  final Color sidebarAccentStripe;
  final Color sidebarHoverBg;

  final Color topbarBg;
  final Color topbarBorder;
  final Color bottomNavBg;
  final Color bottomNavBorder;
  final Color bottomNavActivePill;
  final Color bottomNavActiveFg;
  final Color bottomNavActiveIndicator;
  final Color bottomNavInactiveFg;

  // Acciones & Controles
  final Color actionPrimary;
  final Color actionPrimaryHover;
  final Color actionSoftBg;
  final Color inputFill;
  final Color inputBorder;
  final Color inputFocusBorder;

  const AppSemanticTheme({
    required this.canvasBg,
    required this.surfaceCard,
    required this.surfaceSubtle,
    required this.borderHairline,
    required this.brandNavy,
    required this.sidebarActivePill,
    required this.goldAccent,
    required this.eyebrowGold,
    required this.execNoteBg,
    required this.execNoteBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.emergencyCrimson,
    required this.foundEmerald,
    required this.warningAmber,
    required this.kpiSteelBlue,
    required this.kpiSlateNavy,
    required this.kpiMutedPurple,
    required this.kpiTerracotta,
    required this.kpiBronzeGold,
    required this.sidebarTop,
    required this.sidebarMid,
    required this.sidebarBottom,
    required this.sidebarBorder,
    required this.sidebarItemText,
    required this.sidebarItemMuted,
    required this.sidebarActiveStart,
    required this.sidebarActiveEnd,
    required this.sidebarActiveText,
    required this.sidebarAccentStripe,
    required this.sidebarHoverBg,
    required this.topbarBg,
    required this.topbarBorder,
    required this.bottomNavBg,
    required this.bottomNavBorder,
    required this.bottomNavActivePill,
    required this.bottomNavActiveFg,
    required this.bottomNavActiveIndicator,
    required this.bottomNavInactiveFg,
    required this.actionPrimary,
    required this.actionPrimaryHover,
    required this.actionSoftBg,
    required this.inputFill,
    required this.inputBorder,
    required this.inputFocusBorder,
  });

  static const AppSemanticTheme light = AppSemanticTheme(
    canvasBg: Color(0xFFF3F6F9),
    surfaceCard: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF8FAFC),
    borderHairline: Color(0xFFDCE4EB),
    brandNavy: Color(0xFF0E2336),
    sidebarActivePill: Color(0xFF294255),
    goldAccent: Color(0xFFD3AE68),
    eyebrowGold: Color(0xFF8C713D),
    execNoteBg: Color(0xFFF5F2EB),
    execNoteBorder: Color(0xFFE4DDCE),
    textPrimary: Color(0xFF203346),
    textSecondary: Color(0xFF526475),
    textMuted: Color(0xFF718496),
    emergencyCrimson: Color(0xFFE11D48),
    foundEmerald: Color(0xFF059669),
    warningAmber: Color(0xFFD97706),
    kpiSteelBlue: Color(0xFF315B78),
    kpiSlateNavy: Color(0xFF3D5B75),
    kpiMutedPurple: Color(0xFF5E5071),
    kpiTerracotta: Color(0xFF936A70),
    kpiBronzeGold: Color(0xFF958450),
    sidebarTop: AppColors.sidebarTop,
    sidebarMid: AppColors.sidebarMid,
    sidebarBottom: AppColors.sidebarBottom,
    sidebarBorder: AppColors.sidebarBorder,
    sidebarItemText: AppColors.sidebarItemFg,
    sidebarItemMuted: AppColors.sidebarMutedFg,
    sidebarActiveStart: AppColors.sidebarActiveStart,
    sidebarActiveEnd: AppColors.sidebarActiveEnd,
    sidebarActiveText: AppColors.sidebarActiveFg,
    sidebarAccentStripe: AppColors.sidebarBrassStripe,
    sidebarHoverBg: AppColors.sidebarHoverBg,
    topbarBg: Color(0xE8FFFFFF),
    topbarBorder: Color(0xFFE3E9EF),
    bottomNavBg: Color(0xF5FFFFFF),
    bottomNavBorder: Color(0xFFD7E1E9),
    bottomNavActivePill: Color(0xFF143046),
    bottomNavActiveFg: Color(0xFFF4DFAA),
    bottomNavActiveIndicator: Color(0xFFD0B06E),
    bottomNavInactiveFg: Color(0xFF4A657B),
    actionPrimary: Color(0xFF294E6A),
    actionPrimaryHover: Color(0xFF1D3C54),
    actionSoftBg: Color(0xFFEDF2F6),
    inputFill: Color(0xFFFFFFFF),
    inputBorder: Color(0xFFCFD8E3),
    inputFocusBorder: Color(0xFF4A6F8C),
  );

  static const AppSemanticTheme dark = AppSemanticTheme(
    canvasBg: Color(0xFF071520),
    surfaceCard: Color(0xFF0E2132),
    surfaceSubtle: Color(0xFF142B3F),
    borderHairline: Color(0xFF22384C),
    brandNavy: Color(0xFF102638),
    sidebarActivePill: Color(0xFF243C4F),
    goldAccent: Color(0xFFD3AE68),
    eyebrowGold: Color(0xFFD0B06E),
    execNoteBg: Color(0xFF172636),
    execNoteBorder: Color(0xFF2B3F52),
    textPrimary: Color(0xFFF4F7FA),
    textSecondary: Color(0xFFB3C3D4),
    textMuted: Color(0xFF7B90A6),
    emergencyCrimson: Color(0xFFF43F5E),
    foundEmerald: Color(0xFF10B981),
    warningAmber: Color(0xFFF59E0B),
    kpiSteelBlue: Color(0xFF3E6F91),
    kpiSlateNavy: Color(0xFF496987),
    kpiMutedPurple: Color(0xFF6A5C7E),
    kpiTerracotta: Color(0xFF966E74),
    kpiBronzeGold: Color(0xFF9C8A55),
    sidebarTop: Color(0xFF102638),
    sidebarMid: Color(0xFF0A1B29),
    sidebarBottom: Color(0xFF050F18),
    sidebarBorder: Color(0xFF22384C),
    sidebarItemText: Color(0xFFC3D1DD),
    sidebarItemMuted: Color(0xFF7B90A6),
    sidebarActiveStart: Color(0xFF2A455B),
    sidebarActiveEnd: Color(0xFF1B3244),
    sidebarActiveText: Color(0xFFF4DFAA),
    sidebarAccentStripe: Color(0xFFD0B06E),
    sidebarHoverBg: Color(0xFF173044),
    topbarBg: Color(0xEB0C2132),
    topbarBorder: Color(0xFF22384C),
    bottomNavBg: Color(0xF50C2132),
    bottomNavBorder: Color(0xFF22384C),
    bottomNavActivePill: Color(0xFF243C4F),
    bottomNavActiveFg: Color(0xFFF4DFAA),
    bottomNavActiveIndicator: Color(0xFFD0B06E),
    bottomNavInactiveFg: Color(0xFF98ADC2),
    actionPrimary: Color(0xFF315B78),
    actionPrimaryHover: Color(0xFF3D6E90),
    actionSoftBg: Color(0xFF172D41),
    inputFill: Color(0xFF0A1724),
    inputBorder: Color(0xFF2E4963),
    inputFocusBorder: Color(0xFFD0B06E),
  );

  @override
  AppSemanticTheme copyWith({
    Color? canvasBg,
    Color? surfaceCard,
    Color? surfaceSubtle,
    Color? borderHairline,
    Color? brandNavy,
    Color? sidebarActivePill,
    Color? goldAccent,
    Color? eyebrowGold,
    Color? execNoteBg,
    Color? execNoteBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? emergencyCrimson,
    Color? foundEmerald,
    Color? warningAmber,
    Color? kpiSteelBlue,
    Color? kpiSlateNavy,
    Color? kpiMutedPurple,
    Color? kpiTerracotta,
    Color? kpiBronzeGold,
    Color? sidebarTop,
    Color? sidebarMid,
    Color? sidebarBottom,
    Color? sidebarBorder,
    Color? sidebarItemText,
    Color? sidebarItemMuted,
    Color? sidebarActiveStart,
    Color? sidebarActiveEnd,
    Color? sidebarActiveText,
    Color? sidebarAccentStripe,
    Color? sidebarHoverBg,
    Color? topbarBg,
    Color? topbarBorder,
    Color? bottomNavBg,
    Color? bottomNavBorder,
    Color? bottomNavActivePill,
    Color? bottomNavActiveFg,
    Color? bottomNavActiveIndicator,
    Color? bottomNavInactiveFg,
    Color? actionPrimary,
    Color? actionPrimaryHover,
    Color? actionSoftBg,
    Color? inputFill,
    Color? inputBorder,
    Color? inputFocusBorder,
  }) {
    return AppSemanticTheme(
      canvasBg: canvasBg ?? this.canvasBg,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      borderHairline: borderHairline ?? this.borderHairline,
      brandNavy: brandNavy ?? this.brandNavy,
      sidebarActivePill: sidebarActivePill ?? this.sidebarActivePill,
      goldAccent: goldAccent ?? this.goldAccent,
      eyebrowGold: eyebrowGold ?? this.eyebrowGold,
      execNoteBg: execNoteBg ?? this.execNoteBg,
      execNoteBorder: execNoteBorder ?? this.execNoteBorder,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      emergencyCrimson: emergencyCrimson ?? this.emergencyCrimson,
      foundEmerald: foundEmerald ?? this.foundEmerald,
      warningAmber: warningAmber ?? this.warningAmber,
      kpiSteelBlue: kpiSteelBlue ?? this.kpiSteelBlue,
      kpiSlateNavy: kpiSlateNavy ?? this.kpiSlateNavy,
      kpiMutedPurple: kpiMutedPurple ?? this.kpiMutedPurple,
      kpiTerracotta: kpiTerracotta ?? this.kpiTerracotta,
      kpiBronzeGold: kpiBronzeGold ?? this.kpiBronzeGold,
      sidebarTop: sidebarTop ?? this.sidebarTop,
      sidebarMid: sidebarMid ?? this.sidebarMid,
      sidebarBottom: sidebarBottom ?? this.sidebarBottom,
      sidebarBorder: sidebarBorder ?? this.sidebarBorder,
      sidebarItemText: sidebarItemText ?? this.sidebarItemText,
      sidebarItemMuted: sidebarItemMuted ?? this.sidebarItemMuted,
      sidebarActiveStart: sidebarActiveStart ?? this.sidebarActiveStart,
      sidebarActiveEnd: sidebarActiveEnd ?? this.sidebarActiveEnd,
      sidebarActiveText: sidebarActiveText ?? this.sidebarActiveText,
      sidebarAccentStripe: sidebarAccentStripe ?? this.sidebarAccentStripe,
      sidebarHoverBg: sidebarHoverBg ?? this.sidebarHoverBg,
      topbarBg: topbarBg ?? this.topbarBg,
      topbarBorder: topbarBorder ?? this.topbarBorder,
      bottomNavBg: bottomNavBg ?? this.bottomNavBg,
      bottomNavBorder: bottomNavBorder ?? this.bottomNavBorder,
      bottomNavActivePill: bottomNavActivePill ?? this.bottomNavActivePill,
      bottomNavActiveFg: bottomNavActiveFg ?? this.bottomNavActiveFg,
      bottomNavActiveIndicator:
          bottomNavActiveIndicator ?? this.bottomNavActiveIndicator,
      bottomNavInactiveFg: bottomNavInactiveFg ?? this.bottomNavInactiveFg,
      actionPrimary: actionPrimary ?? this.actionPrimary,
      actionPrimaryHover: actionPrimaryHover ?? this.actionPrimaryHover,
      actionSoftBg: actionSoftBg ?? this.actionSoftBg,
      inputFill: inputFill ?? this.inputFill,
      inputBorder: inputBorder ?? this.inputBorder,
      inputFocusBorder: inputFocusBorder ?? this.inputFocusBorder,
    );
  }

  @override
  AppSemanticTheme lerp(ThemeExtension<AppSemanticTheme>? other, double t) {
    if (other is! AppSemanticTheme) return this;
    return AppSemanticTheme(
      canvasBg: Color.lerp(canvasBg, other.canvasBg, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      borderHairline: Color.lerp(borderHairline, other.borderHairline, t)!,
      brandNavy: Color.lerp(brandNavy, other.brandNavy, t)!,
      sidebarActivePill:
          Color.lerp(sidebarActivePill, other.sidebarActivePill, t)!,
      goldAccent: Color.lerp(goldAccent, other.goldAccent, t)!,
      eyebrowGold: Color.lerp(eyebrowGold, other.eyebrowGold, t)!,
      execNoteBg: Color.lerp(execNoteBg, other.execNoteBg, t)!,
      execNoteBorder: Color.lerp(execNoteBorder, other.execNoteBorder, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      emergencyCrimson: Color.lerp(emergencyCrimson, other.emergencyCrimson, t)!,
      foundEmerald: Color.lerp(foundEmerald, other.foundEmerald, t)!,
      warningAmber: Color.lerp(warningAmber, other.warningAmber, t)!,
      kpiSteelBlue: Color.lerp(kpiSteelBlue, other.kpiSteelBlue, t)!,
      kpiSlateNavy: Color.lerp(kpiSlateNavy, other.kpiSlateNavy, t)!,
      kpiMutedPurple: Color.lerp(kpiMutedPurple, other.kpiMutedPurple, t)!,
      kpiTerracotta: Color.lerp(kpiTerracotta, other.kpiTerracotta, t)!,
      kpiBronzeGold: Color.lerp(kpiBronzeGold, other.kpiBronzeGold, t)!,
      sidebarTop: Color.lerp(sidebarTop, other.sidebarTop, t)!,
      sidebarMid: Color.lerp(sidebarMid, other.sidebarMid, t)!,
      sidebarBottom: Color.lerp(sidebarBottom, other.sidebarBottom, t)!,
      sidebarBorder: Color.lerp(sidebarBorder, other.sidebarBorder, t)!,
      sidebarItemText: Color.lerp(sidebarItemText, other.sidebarItemText, t)!,
      sidebarItemMuted: Color.lerp(sidebarItemMuted, other.sidebarItemMuted, t)!,
      sidebarActiveStart:
          Color.lerp(sidebarActiveStart, other.sidebarActiveStart, t)!,
      sidebarActiveEnd: Color.lerp(sidebarActiveEnd, other.sidebarActiveEnd, t)!,
      sidebarActiveText:
          Color.lerp(sidebarActiveText, other.sidebarActiveText, t)!,
      sidebarAccentStripe:
          Color.lerp(sidebarAccentStripe, other.sidebarAccentStripe, t)!,
      sidebarHoverBg: Color.lerp(sidebarHoverBg, other.sidebarHoverBg, t)!,
      topbarBg: Color.lerp(topbarBg, other.topbarBg, t)!,
      topbarBorder: Color.lerp(topbarBorder, other.topbarBorder, t)!,
      bottomNavBg: Color.lerp(bottomNavBg, other.bottomNavBg, t)!,
      bottomNavBorder: Color.lerp(bottomNavBorder, other.bottomNavBorder, t)!,
      bottomNavActivePill:
          Color.lerp(bottomNavActivePill, other.bottomNavActivePill, t)!,
      bottomNavActiveFg:
          Color.lerp(bottomNavActiveFg, other.bottomNavActiveFg, t)!,
      bottomNavActiveIndicator: Color.lerp(
          bottomNavActiveIndicator, other.bottomNavActiveIndicator, t)!,
      bottomNavInactiveFg:
          Color.lerp(bottomNavInactiveFg, other.bottomNavInactiveFg, t)!,
      actionPrimary: Color.lerp(actionPrimary, other.actionPrimary, t)!,
      actionPrimaryHover:
          Color.lerp(actionPrimaryHover, other.actionPrimaryHover, t)!,
      actionSoftBg: Color.lerp(actionSoftBg, other.actionSoftBg, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      inputBorder: Color.lerp(inputBorder, other.inputBorder, t)!,
      inputFocusBorder: Color.lerp(inputFocusBorder, other.inputFocusBorder, t)!,
    );
  }
}

extension AppSemanticContext on BuildContext {
  AppSemanticTheme get semantic {
    final ext = Theme.of(this).extension<AppSemanticTheme>();
    if (ext != null) return ext;
    return Theme.of(this).brightness == Brightness.dark
        ? AppSemanticTheme.dark
        : AppSemanticTheme.light;
  }
}
