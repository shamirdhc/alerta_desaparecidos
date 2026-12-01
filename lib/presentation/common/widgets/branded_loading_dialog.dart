import 'dart:async';
import 'package:flutter/material.dart';
import '../../../common/styles/app_colors.dart';
import '../../../common/styles/app_theme.dart';
import '../../../common/styles/app_tokens.dart';
import '../../../core/performance/adaptive_performance_service.dart';
import '../../common_widgets/glass_container.dart';

/// Diálogo y widget de carga institucional con el logo circular de la Policía y Alerta Desaparecidos
class BrandedLoadingWidget extends StatefulWidget {
  final String? message;
  final String? submessage;
  final double size;

  const BrandedLoadingWidget({
    super.key,
    this.message,
    this.submessage,
    this.size = 68,
  });

  @override
  State<BrandedLoadingWidget> createState() => _BrandedLoadingWidgetState();
}

class _BrandedLoadingWidgetState extends State<BrandedLoadingWidget> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (AdaptivePerformanceService.currentConfig.enableAmbientAnimations) {
      _animController.repeat(reverse: true);
    } else {
      _animController.value = 0.5;
    }

    _scaleAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );

    _glowAnimation = Tween<double>(begin: 0.35, end: 0.85).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: _animController,
      builder: (context, child) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: widget.size * 1.55,
                  height: widget.size * 1.55,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: sem.brandNavy.withValues(alpha: _glowAnimation.value * 0.25),
                        blurRadius: 28,
                        spreadRadius: 2,
                      ),
                      BoxShadow(
                        color: sem.goldAccent.withValues(alpha: _glowAnimation.value * 0.28),
                        blurRadius: 34,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: widget.size + 26,
                  height: widget.size + 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.6,
                    valueColor: AlwaysStoppedAnimation<Color>(sem.goldAccent),
                    backgroundColor: sem.borderHairline,
                  ),
                ),
                Transform.scale(
                  scale: _scaleAnimation.value,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sem.brandNavy,
                      border: Border.all(
                        color: sem.goldAccent,
                        width: 2.0,
                      ),
                      boxShadow: AppShadows.elevated(isDark: isDark),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/icons/icon_police.png',
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.shield_rounded,
                          color: sem.goldAccent,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.message != null && widget.message!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                widget.message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: sem.textPrimary,
                  letterSpacing: 0.1,
                ),
              ),
            ],
            if (widget.submessage != null && widget.submessage!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                widget.submessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: sem.textSecondary,
                  height: 1.35,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Administrador estático para mostrar/ocultar el diálogo de carga institucional
/// Implementado con OverlayEntry síncrono, filtro de cristal y temporizador de seguridad.
class BrandedLoadingOverlay {
  static OverlayEntry? _currentEntry;
  static bool _isVisible = false;
  static Timer? _safetyTimer;
  static final ValueNotifier<String> _messageNotifier = ValueNotifier<String>('Cargando...');
  static final ValueNotifier<String?> _submessageNotifier = ValueNotifier<String?>(null);

  static bool get isVisible => _isVisible;

  static void show(
    BuildContext context, {
    String message = 'Cargando...',
    String? submessage,
    int timeoutSeconds = 12,
  }) {
    hide();

    try {
      final overlay = Overlay.maybeOf(context, rootOverlay: true);
      if (overlay == null) return;

      _messageNotifier.value = message;
      _submessageNotifier.value = submessage;

      final sem = context.semantic;
      final isDark = Theme.of(context).brightness == Brightness.dark;

      _currentEntry = OverlayEntry(
        builder: (ctx) => Stack(
          children: [
            Positioned.fill(
              child: AdaptiveBackdropFilter(
                sigmaX: 6,
                sigmaY: 6,
                lowTierFallbackColor: AppColors.primaryDark.withValues(alpha: 0.78),
                child: Container(
                  color: AppColors.primaryDark.withValues(alpha: 0.62),
                ),
              ),
            ),
            Center(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 28),
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 30),
                  constraints: const BoxConstraints(maxWidth: 380),
                  decoration: BoxDecoration(
                    color: sem.surfaceCard.withValues(alpha: 0.98),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: sem.goldAccent.withValues(alpha: 0.35),
                      width: AppBorders.hairline + 0.3,
                    ),
                    boxShadow: AppShadows.elevated(isDark: isDark),
                  ),
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_messageNotifier, _submessageNotifier]),
                    builder: (context, _) {
                      return BrandedLoadingWidget(
                        message: _messageNotifier.value,
                        submessage: _submessageNotifier.value,
                        size: 72,
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      );

      overlay.insert(_currentEntry!);
      _isVisible = true;

      // Temporizador de seguridad: si tras timeoutSeconds no se cerró, se auto-destruye
      _safetyTimer?.cancel();
      _safetyTimer = Timer(Duration(seconds: timeoutSeconds), () {
        if (_isVisible) {
          hide();
        }
      });
    } catch (e) {
      debugPrint('Aviso en BrandedLoadingOverlay.show: $e');
    }
  }

  /// Actualiza los mensajes del overlay activo en tiempo real sin parpadeos
  static void update({required String message, String? submessage}) {
    if (_isVisible) {
      _messageNotifier.value = message;
      _submessageNotifier.value = submessage;
    }
  }

  static void hide() {
    _safetyTimer?.cancel();
    _safetyTimer = null;
    _isVisible = false;
    if (_currentEntry != null) {
      try {
        _currentEntry?.remove();
      } catch (_) {}
      _currentEntry = null;
    }
  }
}
