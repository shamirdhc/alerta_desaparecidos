import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../common/constants/peru_locations.dart';
import '../../common/styles/app_colors.dart';
import '../../common/styles/app_theme.dart';
import '../../common/styles/app_tokens.dart';
import '../../core/performance/adaptive_performance_service.dart';
import '../../services/peru_department_stats_service.dart';
import 'sintrap_textured_card.dart';

/// =============================================================================
/// PERÚ ROMPECABEZAS 3D INTERACTIVO + COMBOBOX + LEYENDA POR DEPARTAMENTO
/// =============================================================================
/// Divide al Perú en sus 25 jurisdicciones oficiales (24 departamentos + Callao).
/// - Selecciona por defecto el departamento del usuario (o permite cambiar
///   tocando directamente la pieza del mapa o desde el ComboBox superior).
/// - La pieza seleccionada sobresale en relieve 3D con acabado Latón Dorado PNP.
/// - Muestra en vivo desaparecidos activos, ubicados en lo que va del año 2026,
///   alertas AMBER D.L. 1428, ingresos de los últimos 7 días y tasa de retorno.
class PeruPuzzleMapSection extends StatefulWidget {
  final PeruStatsSnapshot snapshot;
  final String? selectedDepartment;
  final String? userHomeDepartment;
  final ValueChanged<String?> onSelectDepartment;
  final Future<void> Function()? onDetectMyLocationTap;
  final bool isDetectingLocation;
  final VoidCallback? onExploreActiveTap;
  final VoidCallback? onExploreFoundTap;
  final VoidCallback? onExploreAmberTap;
  final bool isPoliceMode;
  final bool isQuechua;

  const PeruPuzzleMapSection({
    super.key,
    required this.snapshot,
    required this.selectedDepartment,
    required this.userHomeDepartment,
    required this.onSelectDepartment,
    this.onDetectMyLocationTap,
    this.isDetectingLocation = false,
    this.onExploreActiveTap,
    this.onExploreFoundTap,
    this.onExploreAmberTap,
    this.isPoliceMode = false,
    this.isQuechua = false,
  });

  @override
  State<PeruPuzzleMapSection> createState() => _PeruPuzzleMapSectionState();
}

class _PeruPuzzleMapSectionState extends State<PeruPuzzleMapSection>
    with SingleTickerProviderStateMixin {
  PeruPuzzleGeometry? _geometry = PeruDepartmentStatsService.cachedGeometry;
  bool _geometryLoadFailed = false;
  String? _hoveredDept;

  late final AnimationController _liftController;
  late final Animation<double> _liftAnimation;

  @override
  void initState() {
    super.initState();
    _liftController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      value: 1.0,
    );
    _liftAnimation = CurvedAnimation(
      parent: _liftController,
      curve: Curves.easeOutCubic,
    );
    if (_geometry == null) {
      _loadGeometry();
    }
  }

  Future<void> _loadGeometry() async {
    try {
      final geo = await PeruDepartmentStatsService.loadPuzzleGeometry();
      if (mounted) {
        setState(() {
          _geometry = geo;
          _geometryLoadFailed = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _geometryLoadFailed = true);
      }
    }
  }

  @override
  void didUpdateWidget(covariant PeruPuzzleMapSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDepartment != widget.selectedDepartment) {
      if (!AdaptivePerformanceService.currentConfig.enableAmbientAnimations) {
        _liftController.value = 1.0;
      } else {
        _liftController.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _liftController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeStats = widget.snapshot.statsFor(widget.selectedDepartment);
    final isHomeMatch = widget.userHomeDepartment != null &&
        widget.selectedDepartment == widget.userHomeDepartment;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 820;

        final mapCard = _buildPuzzleMapCard(context, sem, isDark, isWide);
        final legendCard = _buildDepartmentLegendCard(
          context,
          sem,
          isDark,
          activeStats,
          isHomeMatch,
        );

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: mapCard),
              const SizedBox(width: 16),
              Expanded(flex: 5, child: legendCard),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            mapCard,
            const SizedBox(height: 12),
            legendCard,
          ],
        );
      },
    );
  }

  Widget _buildPuzzleMapCard(
    BuildContext context,
    AppSemanticTheme sem,
    bool isDark,
    bool isWide,
  ) {
    final sortedDepts = List<String>.from(PeruLocations.departamentos)
      ..sort(
        (a, b) => PeruDepartmentStatsService.displayLabelFor(a)
            .compareTo(PeruDepartmentStatsService.displayLabelFor(b)),
      );

    final comboValue =
        widget.selectedDepartment != null &&
            sortedDepts.contains(widget.selectedDepartment)
        ? widget.selectedDepartment!
        : '';

    return SintrapTexturedCard(
      borderRadius: AppRadii.heroRadius,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Encabezado + ComboBox sincronizado
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: sem.brandNavy,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: sem.goldAccent.withValues(alpha: 0.6),
                  ),
                ),
                child: Icon(
                  Icons.extension_rounded,
                  color: sem.goldAccent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isQuechua
                          ? 'PERÚ SUYU MAPA 3D • 25 SUYUKUNA'
                          : 'MAPA INTERACTIVO DEL PERÚ 3D',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: sem.textPrimary,
                      ),
                    ),
                    Text(
                      widget.isQuechua
                          ? '24 departamentokuna + Callao • Suyuykita akllay'
                          : '24 departamentos + Callao • Toca una pieza o elige abajo',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: sem.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.userHomeDepartment != null &&
                  widget.selectedDepartment != widget.userHomeDepartment)
                TextButton.icon(
                  onPressed: () =>
                      widget.onSelectDepartment(widget.userHomeDepartment),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    backgroundColor: sem.goldAccent.withValues(alpha: 0.16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: Icon(
                    Icons.my_location_rounded,
                    size: 14,
                    color: sem.eyebrowGold,
                  ),
                  label: Text(
                    PeruDepartmentStatsService.displayLabelFor(
                      widget.userHomeDepartment!,
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: sem.eyebrowGold,
                    ),
                  ),
                )
              else if (widget.onDetectMyLocationTap != null)
                Tooltip(
                  message: 'Detectar mi departamento con GPS',
                  child: IconButton(
                    onPressed: widget.isDetectingLocation
                        ? null
                        : () => widget.onDetectMyLocationTap!.call(),
                    style: IconButton.styleFrom(
                      backgroundColor: sem.surfaceSubtle,
                      side: BorderSide(
                        color: sem.borderHairline,
                        width: AppBorders.hairline,
                      ),
                    ),
                    icon: widget.isDetectingLocation
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: sem.eyebrowGold,
                            ),
                          )
                        : Icon(
                            Icons.my_location_rounded,
                            size: 18,
                            color: sem.textSecondary,
                          ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // ComboBox selector de jurisdicción sincronizado con el mapa
          DropdownButtonFormField<String>(
            key: ValueKey('dept_combo_$comboValue'),
            value: comboValue,
            isExpanded: true,
            icon: Icon(
              Icons.keyboard_arrow_down_rounded,
              color: sem.textSecondary,
            ),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              prefixIcon: Icon(
                Icons.location_city_rounded,
                size: 18,
                color: sem.eyebrowGold,
              ),
              filled: true,
              fillColor: sem.surfaceSubtle,
              border: OutlineInputBorder(
                borderRadius: AppRadii.buttonRadius,
                borderSide: BorderSide(
                  color: sem.borderHairline,
                  width: AppBorders.hairline,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppRadii.buttonRadius,
                borderSide: BorderSide(
                  color: sem.borderHairline,
                  width: AppBorders.hairline,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: AppRadii.buttonRadius,
                borderSide: BorderSide(
                  color: sem.goldAccent,
                  width: 1.4,
                ),
              ),
            ),
            dropdownColor: sem.surfaceCard,
            style: TextStyle(
              fontFamily: AppTheme.bodyFontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: sem.textPrimary,
            ),
            items: [
              DropdownMenuItem<String>(
                value: '',
                child: Row(
                  children: [
                    Icon(
                      Icons.public_rounded,
                      size: 16,
                      color: sem.actionPrimary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.isQuechua
                            ? 'Lliw Perú (Tukuy suyu)'
                            : 'Todo el Perú (Consolidado Nacional)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      NumberFormat('#,###').format(
                        widget.snapshot.nacional.activos,
                      ),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: sem.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              ...sortedDepts.map((depKey) {
                final stats = widget.snapshot.statsFor(depKey);
                final isUserDep = depKey == widget.userHomeDepartment;
                return DropdownMenuItem<String>(
                  value: depKey,
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isUserDep
                              ? sem.goldAccent
                              : (stats.amberActivos > 0
                                    ? AppColors.errorColor
                                    : sem.actionPrimary.withValues(alpha: 0.45)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isUserDep
                              ? '${stats.label} (Tu zona)'
                              : stats.label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${NumberFormat('#,###').format(stats.activos)} act.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: sem.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
            onChanged: (val) {
              if (val == null || val.isEmpty) {
                widget.onSelectDepartment(null);
              } else {
                widget.onSelectDepartment(val);
              }
            },
          ),

          const SizedBox(height: 12),

          // Área del Rompecabezas 3D del Perú
          Container(
            height: isWide ? 360 : 300,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.surfaceDark.withValues(alpha: 0.72)
                  : AppColors.backgroundColor.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: sem.borderHairline,
                width: AppBorders.hairline,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: _buildMapCanvasArea(context, sem, isDark),
          ),

          const SizedBox(height: 10),

          // Escala visual cromática del mapa
          Wrap(
            spacing: 12,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _MapScaleSwatch(
                color: isDark
                    ? const Color(0xFF28465C)
                    : const Color(0xFFDCE7F1),
                label: 'Menor carga',
                textColor: sem.textSecondary,
              ),
              _MapScaleSwatch(
                color: isDark
                    ? const Color(0xFF427397)
                    : AppColors.kpiSteelBlue,
                label: 'Mayor carga activa',
                textColor: sem.textSecondary,
              ),
              _MapScaleSwatch(
                color: AppColors.accentColor,
                borderColor: AppColors.goldDark,
                label: 'Pieza 3D seleccionada',
                textColor: sem.textPrimary,
              ),
              _MapScaleSwatch(
                color: AppColors.errorColor,
                isCircle: true,
                label: 'Alerta AMBER activa',
                textColor: sem.textSecondary,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMapCanvasArea(
    BuildContext context,
    AppSemanticTheme sem,
    bool isDark,
  ) {
    if (_geometryLoadFailed) {
      return Center(
        child: TextButton.icon(
          onPressed: _loadGeometry,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Reintentar carga del mapa'),
        ),
      );
    }

    final geo = _geometry;
    if (geo == null) {
      return Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: sem.goldAccent,
          ),
        ),
      );
    }

    final maxActivos = widget.snapshot.maxDeptActivos;
    final hoveredStats =
        _hoveredDept != null ? widget.snapshot.statsFor(_hoveredDept) : null;
    final isCallaoSelected = widget.selectedDepartment == 'CALLAO';
    final callaoStats = widget.snapshot.statsFor('CALLAO');

    return LayoutBuilder(
      builder: (context, box) {
        final canvasSize = Size(box.maxWidth, box.maxHeight);
        final transform = _PuzzleTransform.compute(geo, canvasSize);
        final callaoPoint = transform.mapPoint(
          geo.byKey['CALLAO']?.center ?? const Offset(305, 818),
        );

        return Stack(
          children: [
            // Lienzo táctil + hover del mapa vectorial 3D
            Positioned.fill(
              child: MouseRegion(
                cursor: _hoveredDept != null
                    ? SystemMouseCursors.click
                    : MouseCursor.defer,
                onHover: (event) {
                  final hit = _hitTestDepartment(
                    geo,
                    transform,
                    event.localPosition,
                  );
                  if (hit != _hoveredDept) {
                    setState(() => _hoveredDept = hit);
                  }
                },
                onExit: (_) {
                  if (_hoveredDept != null) {
                    setState(() => _hoveredDept = null);
                  }
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    final hit = _hitTestDepartment(
                      geo,
                      transform,
                      details.localPosition,
                    );
                    if (hit != null) {
                      if (hit == widget.selectedDepartment) {
                        // Tocar nuevamente la misma pieza vuelve o confirma según preferencia;
                        // mantener seleccionada brinda estabilidad, doble toque o botón va a nacional
                        widget.onSelectDepartment(hit);
                      } else {
                        widget.onSelectDepartment(hit);
                      }
                    }
                  },
                  child: AnimatedBuilder(
                    animation: _liftAnimation,
                    builder: (context, _) {
                      return CustomPaint(
                        key: const Key('peru_puzzle_canvas'),
                        size: canvasSize,
                        painter: _PeruPuzzle3DPainter(
                          geometry: geo,
                          transform: transform,
                          snapshot: widget.snapshot,
                          maxActivos: maxActivos,
                          selectedDept: widget.selectedDepartment,
                          hoveredDept: _hoveredDept,
                          liftT: _liftAnimation.value,
                          isDark: isDark,
                          lowEndMode:
                              !AdaptivePerformanceService.currentConfig.enableBlur,
                          seamColor: isDark
                              ? AppColors.surfaceDark
                              : AppColors.backgroundColor,
                          callaoChipTarget: Offset(
                            math.max(20, callaoPoint.dx - 44),
                            callaoPoint.dy + 6,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

            // Botón flotante táctil para CALLAO (25.ª pieza constitucional, pequeña en costa)
            Positioned(
              left: math.max(10.0, callaoPoint.dx - 118.0),
              top: (callaoPoint.dy - 14.0).clamp(12.0, box.maxHeight - 44.0),
              child: Material(
                key: const Key('callao_puzzle_chip'),
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => widget.onSelectDepartment('CALLAO'),
                  borderRadius: BorderRadius.circular(999),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isCallaoSelected
                          ? AppColors.accentColor
                          : (isDark
                                ? AppColors.surfaceDarkElevated
                                : AppColors.surfaceWhite),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isCallaoSelected
                            ? AppColors.goldDark
                            : sem.borderHairline,
                        width: isCallaoSelected ? 1.5 : 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isCallaoSelected ? 0.24 : 0.1,
                          ),
                          blurRadius: isCallaoSelected ? 8 : 4,
                          offset: Offset(0, isCallaoSelected ? 3 : 1.5),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: callaoStats.amberActivos > 0 ? 8 : 6,
                          height: callaoStats.amberActivos > 0 ? 8 : 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: callaoStats.amberActivos > 0
                                ? AppColors.errorColor
                                : (isCallaoSelected
                                      ? AppColors.primaryColor
                                      : AppColors.kpiSteelBlue),
                            border: callaoStats.amberActivos > 0
                                ? Border.all(color: Colors.white, width: 1.2)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Callao • ${callaoStats.activos}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: isCallaoSelected
                                ? AppColors.primaryDark
                                : sem.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Pill de Vista Rápida Nacional en esquina superior derecha del lienzo
            Positioned(
              top: 10,
              right: 10,
              child: Material(
                key: const Key('national_puzzle_chip'),
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => widget.onSelectDepartment(null),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: widget.selectedDepartment == null
                          ? sem.brandNavy
                          : sem.surfaceCard.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: widget.selectedDepartment == null
                            ? sem.goldAccent
                            : sem.borderHairline,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.public_rounded,
                          size: 13,
                          color: widget.selectedDepartment == null
                              ? AppColors.goldLight
                              : sem.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          widget.isQuechua ? 'Perú' : 'Nacional',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: widget.selectedDepartment == null
                                ? AppColors.goldLight
                                : sem.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Tooltip flotante de hover (Desktop/Web)
            if (hoveredStats != null)
              Positioned(
                top: 10,
                left: 10,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryColor.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppColors.accentColor.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Text(
                      '${hoveredStats.label}: ${hoveredStats.activos} activos • ${hoveredStats.ubicadosAnio} ubic. ${widget.snapshot.anioActual}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  String? _hitTestDepartment(
    PeruPuzzleGeometry geo,
    _PuzzleTransform transform,
    Offset localPos,
  ) {
    // Convertir coordenada local del widget al espacio del viewBox para hit-test rápido
    final vbPoint = transform.inversePoint(localPos);

    // 1. Revisar primero la pieza seleccionada (sobresale por encima de las vecinas)
    if (widget.selectedDepartment != null) {
      final selPiece = geo.byKey[widget.selectedDepartment];
      if (selPiece != null) {
        final liftedPoint = Offset(
          selPiece.center.dx + (vbPoint.dx - selPiece.center.dx) / 1.035,
          selPiece.center.dy +
              (vbPoint.dy + (6.5 / transform.scale) - selPiece.center.dy) /
                  1.035,
        );
        if (_pieceContainsPoint(selPiece, liftedPoint)) {
          return selPiece.key;
        }
      }
    }

    // 2. Recorrer de sur a norte (inverso al pintado) para coincidir con el orden visual
    for (int i = geo.pieces.length - 1; i >= 0; i--) {
      final piece = geo.pieces[i];
      if (_pieceContainsPoint(piece, vbPoint)) {
        return piece.key;
      }
    }
    return null;
  }

  bool _pieceContainsPoint(PeruPuzzlePiece piece, Offset point) {
    for (final ring in piece.rings) {
      if (_pointInPolygon(point, ring)) {
        return true;
      }
    }
    return false;
  }

  /// Algoritmo Ray-Casting estándar O(n) sin crear objetos Path en cada hover
  bool _pointInPolygon(Offset pt, List<Offset> poly) {
    bool inside = false;
    final int n = poly.length;
    for (int i = 0, j = n - 1; i < n; j = i++) {
      final xi = poly[i].dx;
      final yi = poly[i].dy;
      final xj = poly[j].dx;
      final yj = poly[j].dy;

      final intersect =
          ((yi > pt.dy) != (yj > pt.dy)) &&
          (pt.dx < (xj - xi) * (pt.dy - yi) / ((yj - yi) + 1e-9) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  Widget _buildDepartmentLegendCard(
    BuildContext context,
    AppSemanticTheme sem,
    bool isDark,
    DepartmentCaseStats stats,
    bool isHomeMatch,
  ) {
    final anio = widget.snapshot.anioActual;
    final isNational = widget.selectedDepartment == null;
    final numFmt = NumberFormat('#,###');
    final denom = stats.activos + stats.ubicadosAnio;
    final foundRatio = denom > 0 ? stats.ubicadosAnio / denom : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: isNational ? sem.borderHairline : sem.goldAccent,
          width: isNational ? AppBorders.hairline : 1.35,
        ),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Encabezado de Leyenda Departamental
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isNational
                      ? sem.brandNavy
                      : AppColors.accentColor.withValues(alpha: 0.22),
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(
                    color: isNational
                        ? sem.goldAccent.withValues(alpha: 0.55)
                        : AppColors.goldDark.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isNational ? Icons.public_rounded : Icons.place_rounded,
                      size: 12,
                      color: isNational ? AppColors.goldLight : sem.eyebrowGold,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isNational
                          ? 'VISTA NACIONAL'
                          : (isHomeMatch
                                ? 'TU DEPARTAMENTO'
                                : 'LEYENDA REGIONAL'),
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: isNational
                            ? AppColors.goldLight
                            : sem.eyebrowGold,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (widget.snapshot.fechaHora != null &&
                  widget.snapshot.fechaHora!.isNotEmpty)
                Text(
                  'En vivo',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.successColor,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Título grande del departamento seleccionado
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: Row(
              key: ValueKey('${stats.key}_${stats.activos}_${stats.ubicadosAnio}'),
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stats.label,
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: sem.textPrimary,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isNational
                            ? 'Consolidado oficial de los 24 departamentos + Callao'
                            : 'Jurisdicción ${stats.key} • Corte acumulado $anio',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: sem.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 2 KPIs Protagonistas: Desaparecidos Activos vs Ubicados en 2026
          Row(
            children: [
              Expanded(
                child: _LegendMetricTile(
                  label: widget.isQuechua ? 'Chinkasqakuna' : 'Desaparecidos activos',
                  value: numFmt.format(stats.activos),
                  caption: 'En búsqueda vigente',
                  accentColor: AppColors.errorColor,
                  bgTint: isDark
                      ? AppColors.errorColor.withValues(alpha: 0.14)
                      : AppColors.emergencyLight,
                  icon: Icons.campaign_rounded,
                  onTap: widget.onExploreActiveTap,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _LegendMetricTile(
                  label: widget.isQuechua
                      ? 'Tarisqakuna $anio'
                      : 'Ubicados en $anio',
                  value: numFmt.format(stats.ubicadosAnio),
                  caption: stats.ubicadosTotal > stats.ubicadosAnio
                      ? 'Total histórico: ${numFmt.format(stats.ubicadosTotal)}'
                      : 'Retornos confirmados',
                  accentColor: AppColors.successColor,
                  bgTint: isDark
                      ? AppColors.successColor.withValues(alpha: 0.14)
                      : AppColors.successLight,
                  icon: Icons.verified_user_rounded,
                  onTap: widget.onExploreFoundTap,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 2 Métricas Secundarias de alto valor: AMBER + Últimos 7 días
          Row(
            children: [
              Expanded(
                child: _CompactSecondaryStat(
                  icon: Icons.warning_amber_rounded,
                  iconColor: stats.amberActivos > 0
                      ? AppColors.errorColor
                      : sem.textMuted,
                  label: 'Alertas AMBER activas',
                  value: '${stats.amberActivos}',
                  bgColor: sem.surfaceSubtle,
                  borderColor: sem.borderHairline,
                  onTap: stats.amberActivos > 0 ? widget.onExploreAmberTap : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _CompactSecondaryStat(
                  icon: Icons.schedule_rounded,
                  iconColor: AppColors.kpiSteelBlue,
                  label: 'Nuevos últimos 7 días',
                  value: '+${numFmt.format(stats.nuevos7d)}',
                  bgColor: sem.surfaceSubtle,
                  borderColor: sem.borderHairline,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Barra visual de Resolución / Retorno del año
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark ? sem.surfaceSubtle : AppColors.goldLight,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? sem.borderHairline : AppColors.goldSoftBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tasa de casos ubicados ($anio)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: sem.textSecondary,
                      ),
                    ),
                    Text(
                      '${stats.tasaResolucionAnioPct}%',
                      style: TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.successColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 7,
                    child: Row(
                      children: [
                        if (foundRatio > 0)
                          Expanded(
                            flex: math.max(1, (foundRatio * 1000).round()),
                            child: Container(color: AppColors.successColor),
                          ),
                        if (foundRatio < 1.0)
                          Expanded(
                            flex: math.max(
                              1,
                              ((1.0 - foundRatio) * 1000).round(),
                            ),
                            child: Container(
                              color: AppColors.errorColor.withValues(alpha: 0.72),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (widget.onExploreActiveTap != null) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: widget.onExploreActiveTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: sem.brandNavy,
                foregroundColor: AppColors.goldLight,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadii.buttonRadius,
                  side: BorderSide(
                    color: sem.goldAccent.withValues(alpha: 0.65),
                  ),
                ),
              ),
              icon: const Icon(Icons.travel_explore_rounded, size: 17),
              label: Text(
                widget.isPoliceMode
                    ? (isNational
                          ? 'Gestionar padrón nacional'
                          : 'Gestionar casos de ${stats.label}')
                    : (isNational
                          ? 'Explorar alertas nacionales'
                          : 'Ver desaparecidos en ${stats.label}'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PuzzleTransform {
  final double scale;
  final double offsetX;
  final double offsetY;

  const _PuzzleTransform({
    required this.scale,
    required this.offsetX,
    required this.offsetY,
  });

  factory _PuzzleTransform.compute(PeruPuzzleGeometry geo, Size size) {
    const pad = 16.0;
    final availW = math.max(40.0, size.width - pad * 2);
    final availH = math.max(40.0, size.height - pad * 2);
    final scale = math.min(
      availW / geo.viewBoxWidth,
      availH / geo.viewBoxHeight,
    );
    final drawnW = geo.viewBoxWidth * scale;
    final drawnH = geo.viewBoxHeight * scale;
    // Ligeramente desplazado a la derecha para dar espacio al chip táctil del Callao
    final extraLeftRoom = math.min(22.0, (size.width - drawnW) * 0.18);
    final offsetX = (size.width - drawnW) / 2 + math.max(0.0, extraLeftRoom);
    final offsetY = (size.height - drawnH) / 2 + 2.0;

    return _PuzzleTransform(scale: scale, offsetX: offsetX, offsetY: offsetY);
  }

  Offset mapPoint(Offset vbPt) => Offset(
        vbPt.dx * scale + offsetX,
        vbPt.dy * scale + offsetY,
      );

  Offset inversePoint(Offset canvasPt) => Offset(
        (canvasPt.dx - offsetX) / scale,
        (canvasPt.dy - offsetY) / scale,
      );
}

class _PeruPuzzle3DPainter extends CustomPainter {
  final PeruPuzzleGeometry geometry;
  final _PuzzleTransform transform;
  final PeruStatsSnapshot snapshot;
  final int maxActivos;
  final String? selectedDept;
  final String? hoveredDept;
  final double liftT;
  final bool isDark;
  final bool lowEndMode;
  final Color seamColor;
  final Offset callaoChipTarget;

  const _PeruPuzzle3DPainter({
    required this.geometry,
    required this.transform,
    required this.snapshot,
    required this.maxActivos,
    required this.selectedDept,
    required this.hoveredDept,
    required this.liftT,
    required this.isDark,
    required this.lowEndMode,
    required this.seamColor,
    required this.callaoChipTarget,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final baseDepth = 3.2;

    // 1. Pintar primero todas las piezas NO seleccionadas (orden norte -> sur para el 3D)
    PeruPuzzlePiece? selectedPiece;
    for (final piece in geometry.pieces) {
      if (piece.key == selectedDept) {
        selectedPiece = piece;
        continue;
      }

      final stats = snapshot.statsFor(piece.key);
      final isHovered = piece.key == hoveredDept;
      final fillColor = _choroplethColor(stats.activos, maxActivos, isHovered);
      final edgeColor = _darken(fillColor, isDark ? 0.34 : 0.24);
      final hoverLift = isHovered ? -1.8 : 0.0;

      for (final ring in piece.rings) {
        final pathExt = _buildScaledPath(
          ring,
          dx: 0,
          dy: baseDepth,
          scaleAroundCenter: 1.0,
          center: piece.center,
        );
        canvas.drawPath(
          pathExt,
          Paint()
            ..color = edgeColor
            ..style = PaintingStyle.fill,
        );

        final pathTop = _buildScaledPath(
          ring,
          dx: 0,
          dy: hoverLift,
          scaleAroundCenter: 1.0,
          center: piece.center,
        );
        canvas.drawPath(
          pathTop,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_lighten(fillColor, 0.07), fillColor],
            ).createShader(pathTop.getBounds())
            ..style = PaintingStyle.fill,
        );

        // Junta física entre piezas del rompecabezas
        canvas.drawPath(
          pathTop,
          Paint()
            ..color = isHovered ? AppColors.accentColor : seamColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = isHovered ? 1.6 : 1.15
            ..strokeJoin = StrokeJoin.round,
        );
      }

      // Marcador circular carmesí claro en el centro si hay Alerta AMBER activa
      if (stats.amberActivos > 0) {
        final c = transform.mapPoint(piece.center);
        _drawAmberCenterMarker(
          canvas,
          Offset(c.dx, c.dy + hoverLift),
          selected: false,
        );
      }
    }

    // 2. Línea guía sutil hacia el chip táctil del CALLAO
    final callaoPiece = geometry.byKey['CALLAO'];
    if (callaoPiece != null) {
      final callaoMapPt = transform.mapPoint(callaoPiece.center);
      final callaoLift = selectedPiece?.key == 'CALLAO' ? -6.5 * liftT : 0.0;
      canvas.drawLine(
        callaoChipTarget,
        Offset(callaoMapPt.dx, callaoMapPt.dy + callaoLift),
        Paint()
          ..color = selectedPiece?.key == 'CALLAO'
              ? AppColors.goldDark
              : AppColors.kpiSteelBlue.withValues(alpha: 0.45)
          ..strokeWidth = 1.1,
      );
    }

    // 3. Pintar la pieza SELECCIONADA sobresalida en 3D dorado encima de todo el rompecabezas
    if (selectedPiece != null) {
      final t = liftT;
      final elevateY = -6.5 * t;
      final popScale = 1.0 + 0.038 * t;
      final selectedStats = snapshot.statsFor(selectedPiece.key);

      for (final ring in selectedPiece.rings) {
        // Sombra proyectada sobre los vecinos
        if (!lowEndMode) {
          final shadowPath = _buildScaledPath(
            ring,
            dx: 2.0 * t,
            dy: 4.5 * t,
            scaleAroundCenter: popScale,
            center: selectedPiece.center,
          );
          canvas.drawPath(
            shadowPath,
            Paint()
              ..color = AppColors.primaryDark.withValues(alpha: 0.28 * t)
              ..style = PaintingStyle.fill,
          );
        }

        // Canto lateral/inferior 3D grueso en Dorado Oscuro
        const steps = 4;
        for (int s = steps; s >= 1; s--) {
          final frac = s / steps;
          final layerY = elevateY + (6.5 * t + 2.5) * frac;
          final wallPath = _buildScaledPath(
            ring,
            dx: 0,
            dy: layerY,
            scaleAroundCenter: popScale,
            center: selectedPiece.center,
          );
          canvas.drawPath(
            wallPath,
            Paint()
              ..color = AppColors.goldDark
              ..style = PaintingStyle.fill,
          );
        }

        // Cara superior dorada elevada
        final topPath = _buildScaledPath(
          ring,
          dx: 0,
          dy: elevateY,
          scaleAroundCenter: popScale,
          center: selectedPiece.center,
        );
        canvas.drawPath(
          topPath,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFE9CD90),
                AppColors.accentColor,
                Color(0xFFBD954C),
              ],
            ).createShader(topPath.getBounds())
            ..style = PaintingStyle.fill,
        );

        // Borde iluminado de pieza destacada
        canvas.drawPath(
          topPath,
          Paint()
            ..color = isDark ? const Color(0xFFFFF6DF) : AppColors.primaryColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.7
            ..strokeJoin = StrokeJoin.round,
        );
      }

      // Marcador sobre el centroide de la pieza seleccionada
      final centerCanvas = transform.mapPoint(selectedPiece.center);
      final elevatedCenter = Offset(centerCanvas.dx, centerCanvas.dy + elevateY);
      if (selectedStats.amberActivos > 0) {
        _drawAmberCenterMarker(canvas, elevatedCenter, selected: true);
      } else {
        canvas.drawCircle(
          elevatedCenter,
          5.5,
          Paint()..color = AppColors.primaryColor,
        );
        canvas.drawCircle(
          elevatedCenter,
          3.0,
          Paint()..color = AppColors.goldLight,
        );
      }
    }
  }

  void _drawAmberCenterMarker(
    Canvas canvas,
    Offset center, {
    required bool selected,
  }) {
    final haloRadius = selected ? 9.5 : 8.2;
    final ringRadius = selected ? 6.4 : 5.6;
    final dotRadius = selected ? 4.8 : 4.2;

    canvas.drawCircle(
      center,
      haloRadius,
      Paint()..color = AppColors.errorColor.withValues(alpha: 0.28),
    );
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()..color = isDark ? AppColors.surfaceDark : Colors.white,
    );
    canvas.drawCircle(
      center,
      dotRadius,
      Paint()..color = AppColors.errorColor,
    );
    canvas.drawCircle(
      center,
      1.5,
      Paint()..color = Colors.white,
    );
  }

  Path _buildScaledPath(
    List<Offset> ring, {
    required double dx,
    required double dy,
    required double scaleAroundCenter,
    required Offset center,
  }) {
    final path = Path();
    final cx = center.dx;
    final cy = center.dy;
    for (int i = 0; i < ring.length; i++) {
      final rx = cx + (ring[i].dx - cx) * scaleAroundCenter;
      final ry = cy + (ring[i].dy - cy) * scaleAroundCenter;
      final mapped = transform.mapPoint(Offset(rx, ry));
      final px = mapped.dx + dx;
      final py = mapped.dy + dy;
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    return path;
  }

  Color _choroplethColor(int activos, int maxVal, bool isHovered) {
    final norm = maxVal > 0 ? (activos / maxVal).clamp(0.0, 1.0) : 0.0;
    // Escala no lineal (sqrt) para diferenciar regiones intermedias sin que Lima sature todo
    final t = math.sqrt(norm);
    final Color base = isDark
        ? Color.lerp(
            const Color(0xFF1A354B),
            const Color(0xFF3E7095),
            t,
          )!
        : Color.lerp(
            const Color(0xFFDCE7F1),
            AppColors.kpiSteelBlue,
            t,
          )!;
    return isHovered ? _lighten(base, 0.1) : base;
  }

  Color _darken(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  Color _lighten(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  @override
  bool shouldRepaint(covariant _PeruPuzzle3DPainter oldDelegate) {
    return oldDelegate.selectedDept != selectedDept ||
        oldDelegate.hoveredDept != hoveredDept ||
        oldDelegate.liftT != liftT ||
        oldDelegate.isDark != isDark ||
        oldDelegate.snapshot != snapshot ||
        oldDelegate.geometry != geometry;
  }
}

class _MapScaleSwatch extends StatelessWidget {
  final Color color;
  final Color? borderColor;
  final String label;
  final Color textColor;
  final bool isCircle;

  const _MapScaleSwatch({
    required this.color,
    this.borderColor,
    required this.label,
    required this.textColor,
    this.isCircle = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: isCircle ? null : BorderRadius.circular(3),
            border: borderColor != null
                ? Border.all(color: borderColor!, width: 1)
                : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ],
    );
  }
}

class _LegendMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String caption;
  final Color accentColor;
  final Color bgTint;
  final IconData icon;
  final VoidCallback? onTap;

  const _LegendMetricTile({
    required this.label,
    required this.value,
    required this.caption,
    required this.accentColor,
    required this.bgTint,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: bgTint,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: accentColor),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: sem.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontFamily: AppTheme.displayFontFamily,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                color: accentColor,
                fontFeatures: const [FontFeature.tabularFigures()],
                height: 1.0,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              caption,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: sem.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactSecondaryStat extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color bgColor;
  final Color borderColor;
  final VoidCallback? onTap;

  const _CompactSecondaryStat({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.bgColor,
    required this.borderColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sem = context.semantic;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: AppBorders.hairline),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: iconColor),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: sem.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: sem.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
