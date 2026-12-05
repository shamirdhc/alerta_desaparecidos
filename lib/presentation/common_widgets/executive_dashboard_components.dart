import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_theme.dart';
import '../../common/styles/app_tokens.dart';
import '../../core/performance/adaptive_performance_service.dart';
import '../../core/utils/executive_and_duplicate_helpers.dart';
import 'sintrap_textured_card.dart';

/// ============================================================================
/// COMPONENTES EJECUTIVOS DE DISEÑO INSTITUCIONAL ("COMANDO CÍVICO PNP")
/// ============================================================================
/// Reutilizables entre CitizenDashboardScreen, PoliceHomeScreen y SuperAdmin:
/// - ExecutiveHeroCard: Banner Navy -> Pizarra Táctica estilo SINTRAP.
/// - SintrapKpiCard: Tarjeta KPI sólida desaturada con lectura numérica tabular.
/// - PeruInteractiveDonutCard: Anillo segmentado + silueta vectorial del Perú.
/// - ExecutiveReadingCallout: Bloque crema cálido "LECTURA EJECUTIVA".
/// - ReportFormProgressStepper: Barra de avance 1..4 del formulario policial.
/// - PoliceSessionInactivityGuard: Auto-bloqueo policial con aviso 02:00 min.

class ExecutiveHeroAction {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const ExecutiveHeroAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });
}

class ExecutiveHeroCard extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;
  final String? badgeLine;
  final List<ExecutiveHeroAction> actions;
  final Widget? trailingFooter;

  const ExecutiveHeroCard({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.badgeLine,
    this.actions = const [],
    this.trailingFooter,
  });

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 900;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isWide ? AppSpacing.xl : AppSpacing.md),
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: AppColors.sidebarBorder.withValues(alpha: 0.7),
          width: AppBorders.hairline,
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: isWide && actions.isNotEmpty
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: _buildCopyColumn()),
                const SizedBox(width: 24),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: actions.map(_buildActionBtn).toList(),
                    ),
                    if (trailingFooter != null) ...[
                      const SizedBox(height: 10),
                      trailingFooter!,
                    ],
                  ],
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCopyColumn(),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: actions.map(_buildActionBtn).toList(),
                  ),
                ],
                if (trailingFooter != null) ...[
                  const SizedBox(height: 10),
                  trailingFooter!,
                ],
              ],
            ),
    );
  }

  Widget _buildCopyColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow.toUpperCase(),
          style: const TextStyle(
            fontFamily: AppTheme.displayFontFamily,
            color: AppColors.accentColor,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppTheme.displayFontFamily,
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.80),
            fontSize: 13,
            fontWeight: FontWeight.w400,
            height: 1.35,
          ),
        ),
        if (badgeLine != null) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: AppColors.accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  badgeLine!,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildActionBtn(ExecutiveHeroAction action) {
    return OutlinedButton.icon(
      onPressed: action.onTap,
      icon: Icon(action.icon, size: 15, color: Colors.white),
      label: Text(
        action.label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.10),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.24)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        minimumSize: const Size(48, 44),
        shape: RoundedRectangleBorder(borderRadius: AppRadii.buttonRadius),
      ),
    );
  }
}

class SintrapKpiCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const SintrapKpiCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final deeperColor = Color.lerp(color, Colors.black, 0.14) ?? color;
    return Semantics(
      button: onTap != null,
      label: '$title: $value. $subtitle',
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadii.cardRadius,
        elevation: 0,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color, deeperColor],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: AppRadii.cardRadius,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: AppBorders.hairline,
            ),
            boxShadow: AppShadows.card(isDark: isDark),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadii.cardRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: 14,
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: AppRadii.inputRadius,
                    ),
                    child: Icon(icon, color: color, size: 19),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: AppTheme.displayFontFamily,
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.65,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    value,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white.withValues(alpha: 0.82),
                      size: 18,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PeruInteractiveDonutCard extends StatelessWidget {
  final String kicker;
  final int total;
  final String totalCaption;
  final List<ExecutiveSegment> segments;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  const PeruInteractiveDonutCard({
    super.key,
    this.kicker = 'ACTIVIDAD OPERATIVA',
    required this.total,
    this.totalCaption = 'REGISTROS',
    required this.segments,
    this.actionLabel,
    this.onActionTap,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final formattedTotal = NumberFormat('#,###').format(total);

    return Semantics(
      label: '$kicker: $formattedTotal $totalCaption',
      child: SintrapTexturedCard(
        borderRadius: AppRadii.heroRadius,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              kicker.toUpperCase(),
              style: TextStyle(
                color: sem.textMuted,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: 174,
              height: 174,
              child: CustomPaint(
                painter: _PeruDonutPainter(
                  segments: segments,
                  trackColor: sem.surfaceSubtle,
                  mapFill: sem.surfaceSubtle,
                  mapBorder: sem.borderHairline,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              formattedTotal,
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                color: sem.textPrimary,
                fontSize: 32,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
                height: 1.05,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              totalCaption.toUpperCase(),
              style: TextStyle(
                color: sem.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.4,
              ),
            ),
            if (segments.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: segments.map((seg) {
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: seg.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${seg.label}: ${NumberFormat('#,###').format(seg.count)}',
                        style: TextStyle(
                          color: sem.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ],
            if (actionLabel != null && onActionTap != null) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: onActionTap,
                icon: Icon(
                  Icons.north_east_rounded,
                  size: 14,
                  color: sem.eyebrowGold,
                ),
                label: Text(
                  actionLabel!,
                  style: TextStyle(
                    color: sem.eyebrowGold,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeruDonutPainter extends CustomPainter {
  final List<ExecutiveSegment> segments;
  final Color trackColor;
  final Color mapFill;
  final Color mapBorder;

  const _PeruDonutPainter({
    required this.segments,
    required this.trackColor,
    required this.mapFill,
    required this.mapBorder,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 10;
    const strokeWidth = 10.5;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    final total = segments.fold<int>(0, (acc, s) => acc + math.max(0, s.count));
    if (total > 0) {
      double startAngle = -math.pi / 2;
      final gap = segments.where((s) => s.count > 0).length > 1 ? 0.04 : 0.0;
      for (final seg in segments) {
        if (seg.count <= 0) continue;
        final sweep = math.max(0.02, (seg.count / total) * (math.pi * 2) - gap);
        final segPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..color = seg.color;
        canvas.drawArc(rect, startAngle, sweep, false, segPaint);
        startAngle += sweep + gap;
      }
    }

    // Silueta vectorial limpia del mapa del Perú en el centro
    canvas.save();
    final mapSize = radius * 1.18;
    canvas.translate(center.dx - mapSize * 0.48, center.dy - mapSize * 0.56);
    final scale = mapSize / 100.0;
    canvas.scale(scale, scale);

    final peruPath = Path()
      ..moveTo(22, 8)
      ..lineTo(34, 4)
      ..lineTo(54, 14)
      ..lineTo(66, 10)
      ..lineTo(74, 24)
      ..lineTo(62, 36)
      ..lineTo(78, 48)
      ..lineTo(88, 60)
      ..lineTo(84, 72)
      ..lineTo(94, 80)
      ..lineTo(86, 94)
      ..lineTo(72, 96)
      ..lineTo(56, 86)
      ..lineTo(42, 76)
      ..lineTo(30, 62)
      ..lineTo(20, 48)
      ..lineTo(14, 34)
      ..lineTo(12, 20)
      ..close();

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = mapFill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = mapBorder;

    canvas.drawPath(peruPath, fillPaint);
    canvas.drawPath(peruPath, strokePaint);

    // Marcador dorado PNP sobre centro-sur del mapa
    canvas.drawCircle(
      const Offset(28, 72),
      9,
      Paint()..color = AppColors.primaryColor,
    );
    canvas.drawCircle(
      const Offset(28, 72),
      6.2,
      Paint()..color = AppColors.accentColor,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PeruDonutPainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.mapFill != mapFill;
  }
}

class ExecutiveReadingCallout extends StatelessWidget {
  final ExecutiveInsight insight;

  const ExecutiveReadingCallout({
    super.key,
    required this.insight,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.execNoteBg,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: sem.execNoteBorder, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 14,
                height: AppBorders.kpiTopStripe,
                color: sem.eyebrowGold,
              ),
              const SizedBox(width: 6),
              Text(
                'LECTURA EJECUTIVA',
                style: TextStyle(
                  color: sem.eyebrowGold,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            insight.headline,
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              color: sem.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          _buildPoint(sem, insight.concentrationLabel, insight.concentrationText),
          const SizedBox(height: 10),
          _buildPoint(sem, insight.coverageLabel, insight.coverageText),
          const SizedBox(height: 10),
          _buildPoint(sem, insight.advisoryLabel, insight.advisoryText),
        ],
      ),
    );
  }

  Widget _buildPoint(AppSemanticTheme sem, String label, String text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: sem.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          text,
          style: TextStyle(
            color: sem.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
        ),
      ],
    );
  }
}

class ReportStepStatus {
  final String number;
  final String label;
  final bool isComplete;

  const ReportStepStatus({
    required this.number,
    required this.label,
    required this.isComplete,
  });
}

/// Barra progresiva 1..4 estilo SINTRAP (`progress-wrap`) para formulario policial.
class ReportFormProgressStepper extends StatelessWidget {
  final List<ReportStepStatus> steps;

  const ReportFormProgressStepper({
    super.key,
    required this.steps,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final completed = steps.where((s) => s.isComplete).length;
    final progress = steps.isEmpty ? 0.0 : completed / steps.length;
    final pct = (progress * 100).round();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'AVANCE DEL EXPEDIENTE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: sem.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '$completed de ${steps.length} secciones ($pct%)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: completed == steps.length
                        ? sem.foundEmerald
                        : sem.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.xs),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: sem.surfaceSubtle,
              valueColor: AlwaysStoppedAnimation<Color>(
                completed == steps.length ? sem.foundEmerald : sem.goldAccent,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: steps.map((step) {
              final bg = step.isComplete
                  ? sem.foundEmerald.withValues(alpha: 0.12)
                  : sem.surfaceSubtle;
              final border = step.isComplete
                  ? sem.foundEmerald.withValues(alpha: 0.5)
                  : sem.borderHairline;
              final fg = step.isComplete ? sem.foundEmerald : sem.textSecondary;
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(color: border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      step.isComplete
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 14,
                      color: fg,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${step.number} ${step.label}',
                      style: TextStyle(
                        color: fg,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// Detector de inactividad para terminales policiales compartidas (PCs de guardia).
/// Emite aviso con cuenta regresiva 02:00 minutos antes de cerrar sesión.
class PoliceSessionInactivityGuard extends StatefulWidget {
  final Widget child;
  final Duration warningAfter;
  final int countdownSeconds;
  final Future<void> Function() onTimeoutLogout;

  const PoliceSessionInactivityGuard({
    super.key,
    required this.child,
    required this.onTimeoutLogout,
    this.warningAfter = const Duration(minutes: 13),
    this.countdownSeconds = 120,
  });

  @override
  State<PoliceSessionInactivityGuard> createState() =>
      _PoliceSessionInactivityGuardState();
}

class _PoliceSessionInactivityGuardState
    extends State<PoliceSessionInactivityGuard> {
  Timer? _idleTimer;
  Timer? _countdownTimer;
  bool _dialogVisible = false;
  late int _remainingSeconds;
  final ValueNotifier<int> _countdownNotifier = ValueNotifier<int>(120);

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.countdownSeconds;
    _countdownNotifier.value = _remainingSeconds;
    _resetIdleTimer();
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _countdownTimer?.cancel();
    _countdownNotifier.dispose();
    super.dispose();
  }

  void _resetIdleTimer() {
    if (_dialogVisible) return;
    _idleTimer?.cancel();
    _idleTimer = Timer(widget.warningAfter, _showWarningDialog);
  }

  Future<void> _showWarningDialog() async {
    if (!mounted || _dialogVisible) return;
    _dialogVisible = true;
    _remainingSeconds = widget.countdownSeconds;
    _countdownNotifier.value = _remainingSeconds;

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _remainingSeconds--;
      _countdownNotifier.value = math.max(0, _remainingSeconds);
      if (_remainingSeconds <= 0) {
        timer.cancel();
        if (_dialogVisible && Navigator.of(context, rootNavigator: true).canPop()) {
          Navigator.of(context, rootNavigator: true).pop();
        }
        _dialogVisible = false;
        widget.onTimeoutLogout();
      }
    });

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        final sem = dialogCtx.semantic;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: AppRadii.modalRadius),
          title: Row(
            children: [
              Icon(Icons.security_rounded, color: sem.emergencyCrimson),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Sesión inactiva PNP',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: ValueListenableBuilder<int>(
            valueListenable: _countdownNotifier,
            builder: (_, secs, __) {
              final mm = (secs ~/ 60).toString().padLeft(2, '0');
              final ss = (secs % 60).toString().padLeft(2, '0');
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Por seguridad en equipos de guardia PNP, la sesión se cerrará automáticamente al terminar el contador si no se registra actividad.',
                    style: TextStyle(fontSize: 13.5, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: sem.emergencyCrimson.withValues(alpha: 0.10),
                        borderRadius: AppRadii.tileRadius,
                        border: Border.all(
                          color: sem.emergencyCrimson.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        '$mm:$ss',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: sem.emergencyCrimson,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                _countdownTimer?.cancel();
                _dialogVisible = false;
                Navigator.of(dialogCtx).pop();
                widget.onTimeoutLogout();
              },
              child: const Text('Cerrar sesión'),
            ),
            ElevatedButton(
              onPressed: () {
                _countdownTimer?.cancel();
                _dialogVisible = false;
                Navigator.of(dialogCtx).pop();
                _resetIdleTimer();
              },
              style: AppTheme.lightTheme.elevatedButtonTheme.style ??
                  AppButtonStyles.primaryButtonStyle,
              child: const Text('Mantener sesión activa'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _resetIdleTimer(),
      onPointerSignal: (_) => _resetIdleTimer(),
      child: Focus(
        onKeyEvent: (_, __) {
          _resetIdleTimer();
          return KeyEventResult.ignored;
        },
        child: widget.child,
      ),
    );
  }
}

/// Patrón responsivo SINTRAP: tabla estructurada en PC (>= 900px), tarjetas en móvil.
class DesktopTableOrMobileCards<T> extends StatelessWidget {
  final List<T> items;
  final List<DataColumn> columns;
  final DataRow Function(T item) buildRow;
  final Widget Function(T item) buildMobileCard;
  final double breakpoint;

  const DesktopTableOrMobileCards({
    super.key,
    required this.items,
    required this.columns,
    required this.buildRow,
    required this.buildMobileCard,
    this.breakpoint = 900,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDesktop = MediaQuery.sizeOf(context).width >= breakpoint;
    if (!isDesktop) {
      return Column(
        children: items
            .map(
              (e) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                child: buildMobileCard(e),
              ),
            )
            .toList(),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(color: sem.borderHairline, width: AppBorders.hairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStatePropertyAll(sem.surfaceSubtle),
          columns: columns,
          rows: items.map(buildRow).toList(),
        ),
      ),
    );
  }
}

/// Tarjeta Skeleton institucional (pulso sutil Lienzo Perla / Pizarra Nocturna).
class ExecutiveSkeletonCard extends StatefulWidget {
  final double height;
  final double? width;
  final BorderRadius? borderRadius;

  const ExecutiveSkeletonCard({
    super.key,
    this.height = 96,
    this.width,
    this.borderRadius,
  });

  @override
  State<ExecutiveSkeletonCard> createState() => _ExecutiveSkeletonCardState();
}

class _ExecutiveSkeletonCardState extends State<ExecutiveSkeletonCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    AdaptivePerformanceService.repeatIfAmbient(
      _controller,
      reverse: true,
      restValue: 0.4,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final radius = widget.borderRadius ?? AppRadii.cardRadius;
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final t = Curves.easeInOut.transform(_controller.value);
        final pulse = Color.lerp(sem.surfaceCard, sem.surfaceSubtle, t) ??
            sem.surfaceSubtle;
        final barColor = Color.lerp(sem.surfaceSubtle, sem.borderHairline, t) ??
            sem.borderHairline;
        return Container(
          width: widget.width ?? double.infinity,
          height: widget.height,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: pulse,
            borderRadius: radius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: AppRadii.tileRadius,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 12,
                      width: 140,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: AppRadii.badgeRadius,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 10,
                      width: 210,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: AppRadii.badgeRadius,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Estado vacío estandarizado estilo SINTRAP con CTA opcional.
class ExecutiveEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const ExecutiveEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.all(AppSpacing.md),
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: AppRadii.heroRadius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
            boxShadow: AppShadows.card(isDark: isDark),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: sem.actionSoftBg,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: sem.goldAccent.withValues(alpha: 0.45),
                    width: AppBorders.hairline,
                  ),
                ),
                child: Icon(icon, size: 26, color: sem.eyebrowGold),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  color: sem.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: sem.textSecondary,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.lg),
                ElevatedButton(
                  onPressed: onAction,
                  style: Theme.of(context).brightness == Brightness.dark
                      ? AppButtonStyles.goldButtonStyle
                      : AppButtonStyles.primaryButtonStyle,
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
