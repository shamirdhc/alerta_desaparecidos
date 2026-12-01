import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_tokens.dart';
import '../../core/performance/adaptive_performance_service.dart';

/// Variantes cromáticas bitono basadas en el sistema institucional SINTRAP-PNP:
/// Azul Noche (`sidebarTop`/`kpiSteelBlue`) + Latón Dorado (`goldAmber`/`goldLight`).
enum SintrapCardTone {
  /// Superficie luminosa bitono (blanco perla con matiz azul acero y crema dorado en modo claro;
  /// azul noche profundo con destello bronce en modo oscuro).
  navyGoldLight,

  /// Superficie ejecutiva crema cálido + pizarra (`Lectura Ejecutiva` y demo).
  executiveCream,

  /// Superficie oscura institucional Azul Noche con acento Latón Dorado (banners y carrusel GPS).
  navySolid,
}

/// Contenedor base estético bitono con micro-textura vectorial guilloché + trama satinada.
/// Diseñado para dar cohesión visual ejecutiva y profundidad táctil 60fps en móvil y web
/// manteniendo contraste nítido en el área central de lectura.
class SintrapTexturedCard extends StatelessWidget {
  final Widget child;
  final SintrapCardTone tone;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;
  final double? borderWidth;
  final List<BoxShadow>? boxShadow;
  final bool showCrownStripe;
  final double crownStripeHeight;
  final List<Color>? crownColors;
  final bool? showFiligreeTexture;
  final bool fillHeight;
  final VoidCallback? onTap;

  const SintrapTexturedCard({
    super.key,
    required this.child,
    this.tone = SintrapCardTone.navyGoldLight,
    this.borderRadius = AppRadii.cardRadius,
    this.margin,
    this.padding,
    this.borderColor,
    this.borderWidth,
    this.boxShadow,
    this.showCrownStripe = true,
    this.crownStripeHeight = 3.0,
    this.crownColors,
    this.showFiligreeTexture,
    this.fillHeight = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final perf = context.perf;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bool useDarkPalette = isDark || tone == SintrapCardTone.navySolid;
    final bool effectiveFiligree = showFiligreeTexture ?? perf.enableCardFiligree;

    final List<Color> gradientColors;
    final Color effectiveBorderColor;

    if (tone == SintrapCardTone.navySolid) {
      gradientColors = [
        AppColors.sidebarTop,
        AppColors.sidebarMid,
        Color.lerp(AppColors.sidebarTop, AppColors.goldDark, 0.22)!,
      ];
      effectiveBorderColor = borderColor ?? AppColors.goldSoftBorder.withValues(alpha: 0.42);
    } else if (tone == SintrapCardTone.executiveCream) {
      if (isDark) {
        gradientColors = [
          AppColors.surfaceDarkElevated,
          AppColors.sidebarMid,
          Color.lerp(AppColors.surfaceDarkElevated, AppColors.goldDark, 0.22)!,
        ];
        effectiveBorderColor = borderColor ?? AppColors.goldSoftBorder.withValues(alpha: 0.36);
      } else {
        gradientColors = [
          Color.lerp(AppColors.actionSoftBg, AppColors.surfaceWhite, 0.35)!,
          AppColors.goldLight,
          Color.lerp(AppColors.goldLight, AppColors.goldAmber, 0.14)!,
        ];
        effectiveBorderColor = borderColor ?? AppColors.goldSoftBorder;
      }
    } else {
      if (isDark) {
        gradientColors = [
          Color.lerp(AppColors.surfaceDarkElevated, AppColors.kpiSteelBlue, 0.12)!,
          sem.surfaceCard,
          Color.lerp(sem.surfaceCard, AppColors.goldDark, 0.16)!,
        ];
        effectiveBorderColor =
            borderColor ?? Color.lerp(sem.borderHairline, AppColors.goldBrass, 0.28)!;
      } else {
        gradientColors = [
          Color.lerp(AppColors.surfaceWhite, AppColors.kpiSteelBlue, 0.065)!,
          AppColors.surfaceWhite,
          Color.lerp(AppColors.surfaceWhite, AppColors.goldAmber, 0.13)!,
        ];
        effectiveBorderColor =
            borderColor ?? Color.lerp(sem.borderHairline, AppColors.goldSoftBorder, 0.65)!;
      }
    }

    final List<Color> effectiveCrownColors = crownColors ??
        const [
          AppColors.sidebarTop,
          AppColors.kpiSteelBlue,
          AppColors.goldBrass,
          AppColors.goldAmber,
        ];

    final effectiveShadows = boxShadow ??
        (perf.enableHeavyShadows
            ? (tone == SintrapCardTone.navySolid
                ? AppShadows.elevated(isDark: true)
                : AppShadows.card(isDark: isDark))
            : const <BoxShadow>[]);

    final innerBody = padding != null ? Padding(padding: padding!, child: child) : child;

    Widget cardContent = Column(
      mainAxisSize: fillHeight ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showCrownStripe)
          Container(
            height: crownStripeHeight,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: effectiveCrownColors,
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
          ),
        if (fillHeight) Expanded(child: innerBody) else innerBody,
      ],
    );

    if (onTap != null) {
      cardContent = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: cardContent,
        ),
      );
    }

    return RepaintBoundary(
      child: Container(
        margin: margin,
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          border: Border.all(
            color: effectiveBorderColor,
            width: borderWidth ?? AppBorders.hairline,
          ),
          boxShadow: effectiveShadows,
        ),
        child: ClipRRect(
          borderRadius: borderRadius,
          child: CustomPaint(
            painter: _SintrapTexturePainter(
              gradientColors: gradientColors,
              useDarkPalette: useDarkPalette,
              showFiligreeTexture: effectiveFiligree,
            ),
            child: cardContent,
          ),
        ),
      ),
    );
  }
}

class _SintrapTexturePainter extends CustomPainter {
  final List<Color> gradientColors;
  final bool useDarkPalette;
  final bool showFiligreeTexture;

  const _SintrapTexturePainter({
    required this.gradientColors,
    required this.useDarkPalette,
    required this.showFiligreeTexture,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Degradado satinado diagonal bitono (Azul Noche <-> Latón Dorado)
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradientColors,
        stops: const [0.0, 0.52, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, bgPaint);

    // 2. Halo bitono ambiental en esquinas opuestas (profundidad sin restar legibilidad)
    final navyGlowCenter = Offset(size.width * 0.08, size.height * 0.14);
    final navyGlowRadius = math.max(size.width, size.height) * 0.65;
    final navyGlowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.kpiSteelBlue.withValues(alpha: useDarkPalette ? 0.18 : 0.065),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: navyGlowCenter, radius: navyGlowRadius));
    canvas.drawRect(rect, navyGlowPaint);

    final goldGlowCenter = Offset(size.width * 0.94, size.height * 0.88);
    final goldGlowRadius = math.max(size.width, size.height) * 0.68;
    final goldGlowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.goldAmber.withValues(alpha: useDarkPalette ? 0.15 : 0.11),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: goldGlowCenter, radius: goldGlowRadius));
    canvas.drawRect(rect, goldGlowPaint);

    if (showFiligreeTexture && size.width > 40 && size.height > 32) {
      // 3. Micro-trama diagonal satinada sutil (efecto papel de seguridad / acabado cepillado)
      const double step = 12.0;
      final diagonalPaint = Paint()
        ..strokeWidth = 0.65
        ..style = PaintingStyle.stroke
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.kpiSteelBlue.withValues(alpha: useDarkPalette ? 0.16 : 0.055),
            Colors.transparent,
            AppColors.goldBrass.withValues(alpha: useDarkPalette ? 0.18 : 0.075),
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(rect);

      final path = Path();
      for (double offset = -size.height; offset <= size.width + size.height; offset += step) {
        path.moveTo(offset, 0);
        path.lineTo(offset + size.height * 0.65, size.height);
      }
      canvas.drawPath(path, diagonalPaint);

      // 4. Filigrana guilloché concéntrica en esquina superior derecha
      final guillocheOrigin = Offset(size.width - 14, 14);
      final guillochePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75;

      for (int i = 1; i <= 5; i++) {
        final double radius = 16.0 * i;
        final double alpha = (useDarkPalette ? 0.16 : 0.10) * (1.0 - (i - 1) * 0.16);
        guillochePaint.color = (i.isEven ? AppColors.kpiSteelBlue : AppColors.goldBrass)
            .withValues(alpha: alpha);
        canvas.drawCircle(guillocheOrigin, radius, guillochePaint);
      }

      // 5. Detalle geométrico sutil en esquina inferior izquierda
      final lowerOrigin = Offset(10, size.height - 8);
      for (int j = 1; j <= 3; j++) {
        guillochePaint.color = AppColors.kpiSteelBlue
            .withValues(alpha: (useDarkPalette ? 0.13 : 0.055) * (1.0 - (j - 1) * 0.25));
        canvas.drawCircle(lowerOrigin, 14.0 * j, guillochePaint);
      }
    }

    // 6. Bisel superior especular de 1px
    final topBevel = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.transparent,
          (useDarkPalette ? AppColors.goldLight : Colors.white)
              .withValues(alpha: useDarkPalette ? 0.18 : 0.68),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, 1.2))
      ..strokeWidth = 1.0;
    canvas.drawLine(const Offset(0, 0.5), Offset(size.width, 0.5), topBevel);
  }

  @override
  bool shouldRepaint(covariant _SintrapTexturePainter oldDelegate) {
    return oldDelegate.useDarkPalette != useDarkPalette ||
        oldDelegate.showFiligreeTexture != showFiligreeTexture ||
        oldDelegate.gradientColors != gradientColors;
  }
}
