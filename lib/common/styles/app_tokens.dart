import 'package:flutter/material.dart';

/// Grilla estricta de espaciado (múltiplos de 4px / 8px) alineada al sistema
/// ejecutivo SINTRAP-PNP (`executive.css` / `refinamiento.css` / `mobile.css`).
@immutable
class AppSpacing {
  const AppSpacing._();

  static const double xxs = 4.0;
  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double xxxl = 44.0;

  // Alturas y anchos estructurales de navegación y controles táctiles
  static const double sidebarExpandedWidth = 250.0;
  static const double sidebarCollapsedWidth = 76.0;
  static const double topbarDesktopHeight = 76.0;
  static const double topbarMobileHeight = 64.0;
  static const double bottomNavHeight = 66.0;
  static const double minTouchTarget = 48.0;
  static const double inputMinHeight = 48.0;
  static const double buttonMinHeight = 46.0;
  static const double maxContentWidth = 1180.0;
}

/// Escala unificada de radios de borde (`diritptim.pe`).
@immutable
class AppRadii {
  const AppRadii._();

  static const double xs = 6.0;
  static const double navItem = 9.0;
  static const double button = 9.0;
  static const double input = 10.0;
  static const double badge = 8.0;
  static const double tile = 12.0;
  static const double card = 14.0;
  static const double hero = 16.0;
  static const double modal = 18.0;
  static const double pill = 999.0;

  static const BorderRadius navItemRadius =
      BorderRadius.all(Radius.circular(navItem));
  static const BorderRadius buttonRadius =
      BorderRadius.all(Radius.circular(button));
  static const BorderRadius inputRadius =
      BorderRadius.all(Radius.circular(input));
  static const BorderRadius badgeRadius =
      BorderRadius.all(Radius.circular(badge));
  static const BorderRadius tileRadius =
      BorderRadius.all(Radius.circular(tile));
  static const BorderRadius cardRadius =
      BorderRadius.all(Radius.circular(card));
  static const BorderRadius heroRadius =
      BorderRadius.all(Radius.circular(hero));
  static const BorderRadius modalRadius =
      BorderRadius.all(Radius.circular(modal));
  static const BorderRadius pillRadius =
      BorderRadius.all(Radius.circular(pill));
}

/// Grosores de borde estandarizados (`1px` hairline, `2px` focus, `3px` acento lateral/superior).
@immutable
class AppBorders {
  const AppBorders._();

  static const double hairline = 1.0;
  static const double kpiTopStripe = 2.0;
  static const double focus = 1.8;
  static const double activeStripe = 3.0;
}

/// Elevaciones y sombras suaves institucionales (`--sombra-suave` / `--sombra-alta` de `refinamiento.css`).
@immutable
class AppShadows {
  const AppShadows._();

  static List<BoxShadow> card({required bool isDark}) {
    if (isDark) return const [];
    return const [
      BoxShadow(
        color: Color(0x0A102638),
        blurRadius: 2,
        offset: Offset(0, 1),
      ),
      BoxShadow(
        color: Color(0x0F102638),
        blurRadius: 18,
        offset: Offset(0, 6),
      ),
    ];
  }

  static List<BoxShadow> elevated({required bool isDark}) {
    if (isDark) {
      return const [
        BoxShadow(
          color: Color(0x40000000),
          blurRadius: 24,
          offset: Offset(0, 10),
        ),
      ];
    }
    return const [
      BoxShadow(
        color: Color(0x0F102638),
        blurRadius: 4,
        offset: Offset(0, 2),
      ),
      BoxShadow(
        color: Color(0x1C102638),
        blurRadius: 30,
        offset: Offset(0, 14),
      ),
    ];
  }

  static List<BoxShadow> hero({required bool isDark}) {
    if (isDark) return const [];
    return const [
      BoxShadow(
        color: Color(0x22102638),
        blurRadius: 30,
        offset: Offset(0, 14),
      ),
    ];
  }

  static List<BoxShadow> topBar({required bool isDark}) {
    if (isDark) return const [];
    return const [
      BoxShadow(
        color: Color(0x0A102638),
        blurRadius: 14,
        offset: Offset(0, 4),
      ),
    ];
  }

  static List<BoxShadow> bottomBar({required bool isDark}) {
    return [
      BoxShadow(
        color: Color(isDark ? 0x38000000 : 0x12102638),
        blurRadius: 20,
        offset: const Offset(0, -4),
      ),
    ];
  }

  static List<BoxShadow> sidebarActivePill() {
    return const [
      BoxShadow(
        color: Color(0x2E000000),
        blurRadius: 12,
        offset: Offset(0, 4),
      ),
    ];
  }
}

/// Curvas y duraciones estándar de transición (respetando fluidez 60fps).
@immutable
class AppDurations {
  const AppDurations._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 220);
  static const Duration medium = Duration(milliseconds: 320);
  static const Curve easeStandard = Curves.easeOutCubic;
}
