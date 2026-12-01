import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_tokens.dart';
import '../../core/performance/adaptive_performance_service.dart';

/// Aplica `BackdropFilter` únicamente cuando la GPU del dispositivo soporta desenfoque fluido.
class AdaptiveBackdropFilter extends StatelessWidget {
  final double sigmaX;
  final double sigmaY;
  final Widget child;
  final Color? lowTierFallbackColor;

  const AdaptiveBackdropFilter({
    super.key,
    required this.sigmaX,
    required this.sigmaY,
    required this.child,
    this.lowTierFallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    final perf = context.perf;
    if (!perf.enableBlur || sigmaX <= 0 || sigmaY <= 0) {
      if (lowTierFallbackColor != null) {
        return DecoratedBox(
          decoration: BoxDecoration(color: lowTierFallbackColor),
          child: child,
        );
      }
      return child;
    }
    return BackdropFilter(
      filter: ImageFilter.blur(
        sigmaX: sigmaX * perf.blurScale,
        sigmaY: sigmaY * perf.blurScale,
      ),
      child: child,
    );
  }
}

/// 🪟 GlassContainer: Contenedor con efecto de cristal esmerilado (Glassmorphism)
/// de alto rendimiento, optimizado para GPU (CanvasKit & Native Flutter)
/// con adaptación automática a Modo Claro y Modo Oscuro y borde especular táctico.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final double blur;
  final Color? customColor;
  final Border? customBorder;
  final List<BoxShadow>? customShadow;
  final VoidCallback? onTap;
  final bool showSpecularBorder;
  final bool enableBlur;

  const GlassContainer({
    super.key,
    required this.child,
    this.width,
    this.height,
    this.padding,
    this.margin,
    this.borderRadius,
    this.blur = 12.0,
    this.customColor,
    this.customBorder,
    this.customShadow,
    this.onTap,
    this.showSpecularBorder = true,
    this.enableBlur = false,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final perf = context.perf;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = borderRadius ?? AppRadii.heroRadius;
    final bool shouldBlur = enableBlur && perf.enableBlur;

    // Superficies limpias y nítidas (estilo SINTRAP): borde fino 1px sin BackdropFilter costoso en feeds
    final defaultBgColor = shouldBlur
        ? sem.surfaceCard.withValues(alpha: isDark ? 0.86 : 0.92)
        : sem.surfaceCard;

    final defaultBorder = customBorder ??
        Border.all(
          color: sem.borderHairline,
          width: AppBorders.hairline,
        );

    final defaultShadow = customShadow ??
        (perf.enableHeavyShadows ? AppShadows.card(isDark: isDark) : const <BoxShadow>[]);

    Widget innerCard = Container(
      width: width,
      height: height,
      padding: padding ?? const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: customColor ?? defaultBgColor,
        borderRadius: radius,
        border: showSpecularBorder ? defaultBorder : null,
      ),
      child: child,
    );

    Widget content = ClipRRect(
      borderRadius: radius,
      child: shouldBlur
          ? BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: blur * perf.blurScale,
                sigmaY: blur * perf.blurScale,
              ),
              child: innerCard,
            )
          : innerCard,
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () {
            HapticFeedback.lightImpact();
            onTap!();
          },
          child: content,
        ),
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: defaultShadow,
      ),
      child: content,
    );
  }
}

/// 📱 GlassCard: Tarjeta interactiva con micro-escala animada (bounce & haptic feedback on tap)
class GlassCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final Color? color;
  final Border? border;
  final List<BoxShadow>? shadow;
  final double blur;
  final bool enableHaptic;

  const GlassCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.margin,
    this.borderRadius,
    this.color,
    this.border,
    this.shadow,
    this.blur = 14.0,
    this.enableHaptic = true,
  });

  @override
  State<GlassCard> createState() => _GlassCardState();
}

class _GlassCardState extends State<GlassCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.975).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onTap != null) {
      if (widget.enableHaptic) {
        HapticFeedback.selectionClick();
      }
      _controller.forward();
    }
  }

  void _onTapUp(TapUpDetails details) {
    if (widget.onTap != null) {
      _controller.reverse();
    }
  }

  void _onTapCancel() {
    if (widget.onTap != null) {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: child,
        );
      },
      child: GestureDetector(
        onTapDown: _onTapDown,
        onTapUp: _onTapUp,
        onTapCancel: _onTapCancel,
        onTap: widget.onTap != null
            ? () {
                if (widget.enableHaptic) {
                  HapticFeedback.lightImpact();
                }
                widget.onTap!();
              }
            : null,
        behavior: HitTestBehavior.opaque,
        child: GlassContainer(
          padding: widget.padding,
          margin: widget.margin,
          borderRadius: widget.borderRadius,
          blur: widget.blur,
          customColor: widget.color,
          customBorder: widget.border,
          customShadow: widget.shadow,
          child: widget.child,
        ),
      ),
    );
  }
}
