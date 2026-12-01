import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../domain/models/learning_topic_model.dart';
import '../../../services/learning_tree_service.dart';

import 'video_player_screen.dart';
import 'tutorial_screen.dart';
import '../../../common/localization/app_strings.dart';
import '../../../common/styles/styles.dart';

/// Pantalla Principal de "Guías Educativas"
///
/// Academia Interactiva y Gamificada de Prevención y Protección Familiar.
/// Incorpora didácticamente los videos explicativos oficiales de la PNP,
/// doctrina cívico-legal preventiva (niños lectores, jóvenes, padres y adultos mayores)
/// con tipografía amplia, 7 ramas maestras, 28 hojas de habilidad, micro-lecciones,
/// mini-trivias express y sistema de medallas cívicas.
class CitizenAiChatScreen extends StatefulWidget {
  final String? initialQuery;
  final Function(int)? onNavigateToTab;

  const CitizenAiChatScreen({
    super.key,
    this.initialQuery,
    this.onNavigateToTab,
  });

  @override
  State<CitizenAiChatScreen> createState() => _CitizenAiChatScreenState();
}

// Alias semántico para la arquitectura del proyecto
typedef CitizenLearningTreeScreen = CitizenAiChatScreen;
typedef EducationalGuidesScreen = CitizenAiChatScreen;

class _CitizenAiChatScreenState extends State<CitizenAiChatScreen> with TickerProviderStateMixin {
  late final LearningTreeService _treeService;

  // Filtro de ramas: 0 = Todas, -1 = Solo con video, 1 a 7 = Ramas específicas
  int _selectedBranchFilter = 0;

  // Estado de respuestas de trivia en memoria {subtopicId: selectedOptionIndex}
  final Map<String, int> _answeredTrivias = {};

  // Controlador de scroll para navegación suave
  final ScrollController _scrollController = ScrollController();

  // Controlador de scroll y estado interactivo para el carrusel de ramas
  final ScrollController _filterScrollController = ScrollController();
  bool _canScrollFilterLeft = false;
  bool _canScrollFilterRight = true;

  @override
  void initState() {
    super.initState();
    _treeService = LearningTreeService();
    _treeService.addListener(_onTreeServiceUpdated);
    _treeService.initialize();

    _filterScrollController.addListener(_updateFilterScrollArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateFilterScrollArrows();
    });
  }

  void _updateFilterScrollArrows() {
    if (!_filterScrollController.hasClients) return;
    final max = _filterScrollController.position.maxScrollExtent;
    final current = _filterScrollController.offset;
    final canLeft = current > 12;
    final canRight = current < max - 12;
    if (canLeft != _canScrollFilterLeft || canRight != _canScrollFilterRight) {
      if (mounted) {
        setState(() {
          _canScrollFilterLeft = canLeft;
          _canScrollFilterRight = canRight;
        });
      }
    }
  }

  void _scrollFilterLeft() {
    if (!_filterScrollController.hasClients) return;
    final newOffset = math.max(0.0, _filterScrollController.offset - 260);
    _filterScrollController.animateTo(
      newOffset,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
    HapticFeedback.selectionClick();
  }

  void _scrollFilterRight() {
    if (!_filterScrollController.hasClients) return;
    final max = _filterScrollController.position.maxScrollExtent;
    final newOffset = math.min(max, _filterScrollController.offset + 260);
    _filterScrollController.animateTo(
      newOffset,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
    HapticFeedback.selectionClick();
  }

  void _onTreeServiceUpdated() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _treeService.removeListener(_onTreeServiceUpdated);
    _scrollController.dispose();
    _filterScrollController.removeListener(_updateFilterScrollArrows);
    _filterScrollController.dispose();
    super.dispose();
  }

  /// Lista de ramas filtradas según la selección del usuario
  List<LearningBranch> get _filteredBranches {
    if (_selectedBranchFilter == 0) {
      return LearningTopicsCatalog.branches;
    }
    if (_selectedBranchFilter == -1) {
      // Filtrar solo las ramas que contienen subtemas con video oficial
      return LearningTopicsCatalog.branches
          .where((b) => b.subtopics.any((s) => s.hasVideo))
          .map((b) => LearningBranch(
                id: b.id,
                title: b.title,
                subtitle: b.subtitle,
                iconEmoji: b.iconEmoji,
                iconData: b.iconData,
                color: b.color,
                overviewExplanation: b.overviewExplanation,
                subtopics: b.subtopics.where((s) => s.hasVideo).toList(),
              ))
          .toList();
    }
    return LearningTopicsCatalog.branches
        .where((b) => b.id == _selectedBranchFilter)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sem = context.semantic;

    return Scaffold(
      backgroundColor: sem.canvasBg,
      appBar: _buildCustomAppBar(sem),
      body: SafeArea(
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xxl),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeroProgressCard(isDark),
                  const SizedBox(height: 18),
                  _buildQuickActionButtons(isDark),
                  const SizedBox(height: 18),
                  _buildBranchFilterChips(sem, isDark),
                  const SizedBox(height: 18),
                  ..._filteredBranches.map((branch) => _buildBranchSectionCard(branch, sem, isDark)),
                  const SizedBox(height: AppSpacing.md),
                  _buildPedagogicalFooter(sem, isDark),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// AppBar Oficial con identidad SINTRAP
  PreferredSizeWidget _buildCustomAppBar(AppSemanticTheme sem) {
    return AppBar(
      elevation: 0,
      backgroundColor: AppColors.sidebarTop,
      foregroundColor: AppColors.surfaceWhite,
      titleSpacing: AppSpacing.sm,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(AppBorders.hairline),
        child: ColoredBox(
          color: AppColors.goldSoftBorder,
          child: SizedBox(height: AppBorders.hairline, width: double.infinity),
        ),
      ),
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.accentColor.withValues(alpha: 0.16),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.goldSoftBorder, width: 1.4),
            ),
            child: const Center(
              child: Icon(Icons.school_rounded, color: AppColors.goldLight, size: 22),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Guías Educativas',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.surfaceWhite,
                    letterSpacing: 0.2,
                  ),
                ),
                Text(
                  'Academia de Prevención y Protección Familiar',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.sidebarMutedFg,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Salón de Medallas',
          icon: const Icon(Icons.emoji_events_rounded, color: AppColors.goldLight, size: 24),
          onPressed: () => _showMedalsHallModal(Theme.of(context).brightness == Brightness.dark),
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded, color: AppColors.surfaceWhite),
          color: sem.surfaceCard,
          onSelected: (val) {
            if (val == 'share') {
              _shareProgress();
            } else if (val == 'reset') {
              _confirmResetProgress();
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'share',
              child: Row(
                children: [
                  Icon(Icons.share_rounded, color: sem.actionPrimary, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    'Compartir mi progreso cívico',
                    style: TextStyle(fontSize: 14, color: sem.textPrimary),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'reset',
              child: Row(
                children: [
                  Icon(Icons.restart_alt_rounded, color: sem.emergencyCrimson, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    'Reiniciar progreso del árbol',
                    style: TextStyle(fontSize: 14, color: sem.textPrimary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Gran Tarjeta Hero de Progreso y Rango Cívico
  Widget _buildHeroProgressCard(bool isDark) {
    final strings = AppStrings.of(context);
    final progress = _treeService.overallProgress;
    final percentage = (progress * 100).toInt();
    final completed = _treeService.completedCount;
    final total = _treeService.totalCount;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.accentColor.withValues(alpha: 0.18),
                  borderRadius: AppRadii.pillRadius,
                  border: Border.all(color: AppColors.goldSoftBorder, width: AppBorders.hairline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.shield_rounded, color: AppColors.goldLight, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      _treeService.currentRankTitle,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.surfaceWhite,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                '$percentage%',
                style: const TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: AppColors.goldLight,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Text(
            strings.isQuechua ? 'Ayllupaq Yachachinakuna' : 'Tus Guías Educativas Familiares',
            style: const TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: AppColors.surfaceWhite,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _treeService.currentRankDescription,
            style: const TextStyle(
              fontSize: 14.5,
              color: AppColors.sidebarMutedFg,
              height: 1.4,
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          LinearPercentIndicator(
            padding: EdgeInsets.zero,
            lineHeight: 12.0,
            percent: progress,
            backgroundColor: AppColors.surfaceWhite.withValues(alpha: 0.16),
            progressColor: AppColors.goldLight,
            barRadius: const Radius.circular(AppRadii.badge),
            animation: true,
            animateFromLastPercent: true,
          ),

          const SizedBox(height: 10),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                strings.isQuechua
                    ? '🎓 $completed / $total yachaykuna yachasqa'
                    : '🎓 $completed de $total temas dominados',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.goldLight,
                ),
              ),
              Text(
                completed == total
                    ? (strings.isQuechua ? '¡Yachaykuna Tukusqa! 🎉' : '¡Guías Completas! 🎉')
                    : (strings.isQuechua ? '${total - completed} yachanaraq' : '${total - completed} temas por aprender'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.sidebarMutedFg,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Botones de Acción Rápida (Reto Express y Salón de Medallas)
  Widget _buildQuickActionButtons(bool isDark) {
    final strings = AppStrings.of(context);

    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _startDailyQuickQuiz,
            icon: const Icon(Icons.flash_on_rounded, size: 18),
            label: Text(
              strings.quickQuizButton,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
            ),
            style: AppButtonStyles.goldButtonStyle,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _showMedalsHallModal(isDark),
            icon: const Icon(Icons.military_tech_rounded, color: AppColors.goldLight, size: 20),
            label: Text(
              strings.medalsButton,
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.sidebarTop,
              foregroundColor: AppColors.surfaceWhite,
              padding: const EdgeInsets.symmetric(vertical: 13),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: AppRadii.cardRadius,
                side: const BorderSide(color: AppColors.goldSoftBorder),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Selector horizontal interactivo tipo Carrusel con flechas y microanimaciones
  Widget _buildBranchFilterChips(AppSemanticTheme sem, bool isDark) {
    final strings = AppStrings.of(context);
    final filters = [
      {
        'id': 0,
        'emoji': '🎓',
        'title': strings.isQuechua ? 'Tukuy Yachaykuna' : 'Todas las Guías',
        'subtitle': strings.isQuechua ? '28 yachachinakuna' : '28 temas formativos',
        'color': sem.actionPrimary,
      },
      {
        'id': 1,
        'emoji': '⏱️',
        'title': strings.isQuechua ? '1. Quri Pacha' : '1. Hora Dorada',
        'subtitle': strings.isQuechua ? 'Ñawpaq 60 min' : 'Primeros 60 min',
        'color': sem.emergencyCrimson,
      },
      {
        'id': 2,
        'emoji': '🔴',
        'title': strings.isQuechua ? '2. Amber Willakuy' : '2. Alerta Amber',
        'subtitle': strings.isQuechua ? 'Wamrakuna TEA' : 'Menores y TEA',
        'color': sem.kpiTerracotta,
      },
      {
        'id': 3,
        'emoji': '📱',
        'title': strings.isQuechua ? '3. Llikapi Amachakuy' : '3. Ciberseguridad',
        'subtitle': strings.isQuechua ? 'Redes Umachay' : 'Redes y Engaños',
        'color': sem.kpiSteelBlue,
      },
      {
        'id': 4,
        'emoji': '🛡️',
        'title': strings.isQuechua ? '4. Wamrakuna Warmakuna' : '4. Niños y Jóvenes',
        'subtitle': strings.isQuechua ? 'Yachaywasi Kawsay' : 'Entorno y Colegio',
        'color': sem.kpiMutedPurple,
      },
      {
        'id': 5,
        'emoji': '👵',
        'title': strings.isQuechua ? '5. Yuyaq Runakuna' : '5. Adultos Mayores',
        'subtitle': strings.isQuechua ? 'Yuyay Waqaychay' : 'Cuidados y Memoria',
        'color': sem.kpiSlateNavy,
      },
      {
        'id': 6,
        'emoji': '📢',
        'title': strings.isQuechua ? '6. Llikakunapi Willay' : '6. Difusión Redes',
        'subtitle': strings.isQuechua ? 'Maskana Afichekuna' : 'Afiches de Búsqueda',
        'color': sem.foundEmerald,
      },
      {
        'id': 7,
        'emoji': '🤝',
        'title': strings.isQuechua ? '7. Allinlla Kutimuy' : '7. Retorno Seguro',
        'subtitle': strings.isQuechua ? 'Tukuy Qespichiy' : 'Cierre y Contención',
        'color': sem.kpiBronzeGold,
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: sem.execNoteBg,
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(color: sem.execNoteBorder),
                ),
                child: Icon(
                  Icons.auto_stories_rounded,
                  size: 15,
                  color: sem.goldAccent,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                strings.isQuechua ? 'YACHAYKUNATA T\'AQANMANTA QHAYWAY' : 'EXPLORAR GUÍAS POR RAMAS',
                style: TextStyle(
                  fontFamily: AppTheme.displayFontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: sem.textSecondary,
                ),
              ),
              const Spacer(),
              _buildScrollArrow(
                icon: Icons.chevron_left_rounded,
                isEnabled: _canScrollFilterLeft,
                onTap: _canScrollFilterLeft ? _scrollFilterLeft : null,
                sem: sem,
                isDark: isDark,
              ),
              const SizedBox(width: 6),
              _buildScrollArrow(
                icon: Icons.chevron_right_rounded,
                isEnabled: _canScrollFilterRight,
                onTap: _canScrollFilterRight ? _scrollFilterRight : null,
                sem: sem,
                isDark: isDark,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 64,
          child: ListView.separated(
            controller: _filterScrollController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            itemCount: filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final item = filters[idx];
              final branchId = item['id'] as int;
              final isSelected = _selectedBranchFilter == branchId;
              final itemColor = item['color'] as Color;
              final emoji = item['emoji'] as String;
              final title = item['title'] as String;
              final subtitle = item['subtitle'] as String;

              final completedCount = branchId > 0
                  ? _treeService.getBranchCompletedCount(branchId)
                  : _treeService.completedCount;
              final isFullyCompleted = branchId > 0
                  ? _treeService.isBranchCompleted(branchId)
                  : (_treeService.completedCount == _treeService.totalCount && _treeService.totalCount > 0);

              return AnimatedScale(
                scale: isSelected ? 1.02 : 1.0,
                duration: AppDurations.normal,
                curve: Curves.easeOutCubic,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      setState(() {
                        _selectedBranchFilter = branchId;
                      });
                      HapticFeedback.lightImpact();
                      if (_filterScrollController.hasClients) {
                        final targetOffset = (idx * 165.0 - 60.0).clamp(
                          0.0,
                          _filterScrollController.position.maxScrollExtent,
                        );
                        _filterScrollController.animateTo(
                          targetOffset,
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    },
                    borderRadius: AppRadii.modalRadius,
                    child: AnimatedContainer(
                      duration: AppDurations.normal,
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: AppSpacing.xs),
                      decoration: BoxDecoration(
                        gradient: isSelected ? AppColors.sidebarActivePillGradient : null,
                        color: isSelected ? null : sem.surfaceCard,
                        borderRadius: AppRadii.modalRadius,
                        border: Border.all(
                          color: isSelected ? AppColors.goldSoftBorder : sem.borderHairline,
                          width: isSelected ? 1.5 : AppBorders.hairline,
                        ),
                        boxShadow: isSelected
                            ? AppShadows.sidebarActivePill()
                            : AppShadows.card(isDark: isDark),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.surfaceWhite.withValues(alpha: 0.16)
                                  : itemColor.withValues(alpha: isDark ? 0.20 : 0.12),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.goldSoftBorder
                                    : itemColor.withValues(alpha: 0.25),
                                width: 1.2,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                emoji,
                                style: const TextStyle(fontSize: 18),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 13,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w700,
                                  color: isSelected ? AppColors.goldLight : sem.textPrimary,
                                  letterSpacing: 0.1,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                  color: isSelected
                                      ? AppColors.sidebarMutedFg
                                      : sem.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          if (completedCount > 0) ...[
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.surfaceWhite.withValues(alpha: 0.16)
                                    : sem.foundEmerald.withValues(alpha: 0.15),
                                borderRadius: AppRadii.tileRadius,
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.goldSoftBorder
                                      : sem.foundEmerald.withValues(alpha: 0.35),
                                  width: 1.0,
                                ),
                              ),
                              child: Text(
                                isFullyCompleted
                                    ? (branchId == 0 ? '✓ COMPLETO' : '✓ 4/4')
                                    : (branchId == 0 ? '$completedCount/28' : '$completedCount/4'),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: isSelected ? AppColors.goldLight : sem.foundEmerald,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Botón interactivo de flecha para el carrusel de ramas
  Widget _buildScrollArrow({
    required IconData icon,
    required bool isEnabled,
    required VoidCallback? onTap,
    required AppSemanticTheme sem,
    required bool isDark,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadii.inputRadius,
        child: AnimatedContainer(
          duration: AppDurations.fast,
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isEnabled ? sem.surfaceCard : sem.surfaceSubtle,
            borderRadius: AppRadii.inputRadius,
            border: Border.all(
              color: sem.borderHairline,
              width: AppBorders.hairline,
            ),
            boxShadow: isEnabled ? AppShadows.card(isDark: isDark) : null,
          ),
          child: Center(
            child: Icon(
              icon,
              size: 19,
              color: isEnabled ? sem.textPrimary : sem.textMuted.withValues(alpha: 0.4),
            ),
          ),
        ),
      ),
    );
  }

  /// Tarjeta de Sección para cada Rama del Árbol
  Widget _buildBranchSectionCard(LearningBranch branch, AppSemanticTheme sem, bool isDark) {
    final completedCount = _treeService.getBranchCompletedCount(branch.id);
    final isFullyCompleted = _treeService.isBranchCompleted(branch.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.heroRadius,
        border: Border.all(
          color: isFullyCompleted ? sem.foundEmerald : sem.borderHairline,
          width: isFullyCompleted ? 1.8 : AppBorders.hairline,
        ),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: ClipRRect(
        borderRadius: AppRadii.heroRadius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              decoration: BoxDecoration(
                color: sem.surfaceSubtle,
                border: Border(
                  bottom: BorderSide(color: sem.borderHairline, width: AppBorders.hairline),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: branch.color.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(color: branch.color.withValues(alpha: 0.45), width: 1.5),
                    ),
                    child: Center(
                      child: Icon(branch.iconData, color: branch.color, size: 24),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${branch.iconEmoji} Rama ${branch.id}: ${branch.title}',
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color: sem.textPrimary,
                                ),
                              ),
                            ),
                            if (isFullyCompleted)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.successColor,
                                  borderRadius: AppRadii.tileRadius,
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.check, size: 14, color: AppColors.surfaceWhite),
                                    SizedBox(width: AppSpacing.xxs),
                                    Text(
                                      '100%',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.surfaceWhite,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          branch.subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            color: sem.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: sem.surfaceSubtle,
                      borderRadius: AppRadii.cardRadius,
                      border: Border.all(color: sem.borderHairline),
                    ),
                    child: Text(
                      branch.overviewExplanation,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.45,
                        color: sem.textSecondary,
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Hojas de Aprendizaje ($completedCount de 4):',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: sem.textPrimary,
                        ),
                      ),
                      Text(
                        isFullyCompleted ? '¡Rama Florecida! 🌸' : 'Toca para aprender',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isFullyCompleted ? sem.foundEmerald : sem.actionPrimary,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  ...branch.subtopics.map((subtopic) => _buildSubtopicLeafTile(subtopic, branch, sem, isDark)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tarjeta de cada Hoja / Subtema dentro de una rama
  Widget _buildSubtopicLeafTile(
    LearningSubtopic subtopic,
    LearningBranch branch,
    AppSemanticTheme sem,
    bool isDark,
  ) {
    final isCompleted = _treeService.isSubtopicCompleted(subtopic.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: isCompleted
            ? sem.foundEmerald.withValues(alpha: isDark ? 0.16 : 0.08)
            : sem.surfaceCard,
        borderRadius: AppRadii.cardRadius,
        border: Border.all(
          color: isCompleted ? sem.foundEmerald : sem.borderHairline,
          width: isCompleted ? 1.4 : AppBorders.hairline,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openLessonModal(subtopic, branch, isDark),
          borderRadius: AppRadii.cardRadius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: AppSpacing.sm),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: isCompleted
                        ? sem.foundEmerald.withValues(alpha: 0.18)
                        : branch.color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      isCompleted ? Icons.check_circle_rounded : subtopic.icon,
                      color: isCompleted ? sem.foundEmerald : branch.color,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        subtopic.title,
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isCompleted ? sem.foundEmerald : sem.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtopic.shortDescription,
                        style: TextStyle(
                          fontSize: 13,
                          color: sem.textSecondary,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtopic.hasVideo) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                          decoration: BoxDecoration(
                            color: sem.emergencyCrimson.withValues(alpha: isDark ? 0.20 : 0.10),
                            borderRadius: AppRadii.badgeRadius,
                            border: Border.all(
                              color: sem.emergencyCrimson.withValues(alpha: 0.4),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.play_circle_fill_rounded, size: 13, color: sem.emergencyCrimson),
                              const SizedBox(width: AppSpacing.xxs),
                              Text(
                                'Video Informativo • ${subtopic.video!.duration} min',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: sem.emergencyCrimson,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isCompleted ? AppColors.successColor : sem.actionSoftBg,
                    borderRadius: AppRadii.tileRadius,
                  ),
                  child: Text(
                    isCompleted ? 'Listo ✅' : 'Estudiar 📖',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: isCompleted ? AppColors.surfaceWhite : sem.actionPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Visor Didáctico Completo de la Lección (Modal con tipografía amplia, flujo continuo y Mini-Trivia)
  void _openLessonModal(
    LearningSubtopic initialSubtopic,
    LearningBranch initialBranch,
    bool isDark,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        LearningSubtopic activeSubtopic = initialSubtopic;
        LearningBranch activeBranch = initialBranch;
        final modalScrollController = ScrollController();

        return StatefulBuilder(
          builder: (context, setModalState) {
            final isCompleted = _treeService.isSubtopicCompleted(activeSubtopic.id);
            final sem = context.semantic;
            final nextSubtopic = LearningTopicsCatalog.getNextSubtopic(activeSubtopic.id);
            final previousSubtopic = LearningTopicsCatalog.getPreviousSubtopic(activeSubtopic.id);
            final branchSubtopicIndex = LearningTopicsCatalog.getSubtopicIndexInBranch(activeSubtopic.id);
            final totalSubtopicsInBranch = activeBranch.subtopics.length;

            void goToNextSubtopic() {
              if (nextSubtopic != null) {
                final nextBranch = LearningTopicsCatalog.getBranchForSubtopic(nextSubtopic.id) ?? activeBranch;
                setModalState(() {
                  activeSubtopic = nextSubtopic;
                  activeBranch = nextBranch;
                });
                if (modalScrollController.hasClients) {
                  modalScrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOut,
                  );
                }
              } else {
                Navigator.pop(context);
                _showMedalsHallModal(isDark);
              }
            }

            void goToPreviousSubtopic() {
              if (previousSubtopic != null) {
                final prevBranch = LearningTopicsCatalog.getBranchForSubtopic(previousSubtopic.id) ?? activeBranch;
                setModalState(() {
                  activeSubtopic = previousSubtopic;
                  activeBranch = prevBranch;
                });
                if (modalScrollController.hasClients) {
                  modalScrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOut,
                  );
                }
              }
            }

            return Container(
              height: MediaQuery.of(context).size.height * 0.90,
              decoration: BoxDecoration(
                color: sem.surfaceCard,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
              ),
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: sem.borderHairline,
                      borderRadius: AppRadii.pillRadius,
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.md, 2, AppSpacing.md, 6),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            if (previousSubtopic != null)
                              InkWell(
                                onTap: goToPreviousSubtopic,
                                borderRadius: AppRadii.inputRadius,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xxs),
                                  decoration: BoxDecoration(
                                    color: sem.surfaceSubtle,
                                    borderRadius: AppRadii.inputRadius,
                                    border: Border.all(color: sem.borderHairline),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.chevron_left_rounded,
                                        size: 18,
                                        color: sem.textSecondary,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        'Anterior',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: sem.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              const SizedBox(width: 65),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xxs),
                              decoration: BoxDecoration(
                                color: activeBranch.color.withValues(alpha: 0.12),
                                borderRadius: AppRadii.tileRadius,
                                border: Border.all(color: activeBranch.color.withValues(alpha: 0.35), width: 1.0),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Hoja $branchSubtopicIndex de $totalSubtopicsInBranch',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: activeBranch.color,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text('•', style: TextStyle(color: activeBranch.color.withValues(alpha: 0.6))),
                                  const SizedBox(width: 6),
                                  Text(
                                    '⏱️ 1 min',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: sem.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: Icon(Icons.close_rounded, size: 24, color: sem.textSecondary),
                              tooltip: 'Cerrar',
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          children: List.generate(totalSubtopicsInBranch, (stepIdx) {
                            final isStepDone = stepIdx < branchSubtopicIndex;
                            return Expanded(
                              child: Container(
                                height: 3.5,
                                margin: EdgeInsets.only(right: stepIdx < totalSubtopicsInBranch - 1 ? 5 : 0),
                                decoration: BoxDecoration(
                                  color: isStepDone ? activeBranch.color : sem.borderHairline,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 6, AppSpacing.md, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: activeBranch.color.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(activeSubtopic.icon, color: activeBranch.color, size: 24),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${activeBranch.iconEmoji} Rama ${activeBranch.id}: ${activeBranch.title}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: activeBranch.color,
                                ),
                              ),
                              Text(
                                activeSubtopic.title,
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: sem.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isCompleted)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xxs),
                            margin: const EdgeInsets.only(left: 6),
                            decoration: BoxDecoration(
                              color: sem.foundEmerald.withValues(alpha: 0.14),
                              borderRadius: AppRadii.inputRadius,
                              border: Border.all(color: sem.foundEmerald, width: 1.2),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_rounded, color: sem.foundEmerald, size: 16),
                                const SizedBox(width: AppSpacing.xxs),
                                Text(
                                  'Dominado',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: sem.foundEmerald,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

                  Divider(height: 1, color: sem.borderHairline),

                  Expanded(
                    child: ListView(
                      controller: modalScrollController,
                      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxl),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: activeBranch.color.withValues(alpha: isDark ? 0.12 : 0.07),
                            borderRadius: AppRadii.heroRadius,
                            border: Border.all(color: activeBranch.color.withValues(alpha: 0.35), width: 1.2),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.info_outline_rounded, color: activeBranch.color, size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  activeSubtopic.shortDescription,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: sem.textPrimary,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        if (activeSubtopic.hasVideo) ...[
                          const SizedBox(height: 18),
                          _buildOfficialVideoCard(activeSubtopic.video!, isDark),
                        ],

                        const SizedBox(height: 18),

                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: sem.surfaceSubtle,
                            borderRadius: AppRadii.modalRadius,
                            border: Border.all(color: sem.borderHairline),
                          ),
                          child: Text(
                            activeSubtopic.fullContent,
                            style: TextStyle(
                              fontSize: 15.5,
                              height: 1.55,
                              color: sem.textPrimary,
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: sem.execNoteBg,
                            borderRadius: AppRadii.heroRadius,
                            border: Border.all(color: sem.execNoteBorder, width: 1.2),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.lightbulb_rounded, color: sem.goldAccent, size: 24),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Regla de Oro para la Familia:',
                                      style: TextStyle(
                                        fontFamily: AppTheme.displayFontFamily,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                        color: sem.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xxs),
                                    Text(
                                      activeSubtopic.audienceTip,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        height: 1.45,
                                        color: sem.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        if (activeSubtopic.relatedAppModuleTab != null && activeSubtopic.relatedAppModuleLabel != null) ...[
                          const SizedBox(height: 18),
                          _buildAppModulePromoCard(
                            activeSubtopic,
                            isDark,
                            () {
                              Navigator.pop(context);
                              widget.onNavigateToTab?.call(activeSubtopic.relatedAppModuleTab!);
                            },
                          ),
                        ],

                        const SizedBox(height: AppSpacing.xl),

                        _buildInteractiveTriviaBox(
                          activeSubtopic,
                          isDark,
                          setModalState,
                          goToNextSubtopic,
                          nextSubtopic != null,
                          modalScrollController,
                        ),

                        const SizedBox(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (previousSubtopic != null)
                              TextButton.icon(
                                onPressed: goToPreviousSubtopic,
                                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                                label: const Text('Tema anterior', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                              )
                            else
                              const SizedBox.shrink(),
                            if (nextSubtopic != null)
                              TextButton.icon(
                                onPressed: goToNextSubtopic,
                                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                                label: const Text('Siguiente tema', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                              )
                            else
                              const SizedBox.shrink(),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Tarjeta interactiva de alto impacto para reproducir el video explicativo oficial PNP
  Widget _buildOfficialVideoCard(EducationalVideo video, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.policeHeroGradient,
        borderRadius: AppRadii.modalRadius,
        border: Border.all(
          color: AppColors.goldSoftBorder,
          width: 1.4,
        ),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.accentColor.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.goldSoftBorder, width: 1.2),
                  ),
                  child: Icon(video.icon, color: AppColors.goldLight, size: 22),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: AppSpacing.xxs,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: AppColors.errorColor,
                              borderRadius: BorderRadius.circular(AppRadii.xs),
                            ),
                            child: const Text(
                              'GUÍA EN VIDEO',
                              style: TextStyle(
                                color: AppColors.surfaceWhite,
                                fontWeight: FontWeight.w900,
                                fontSize: 9.5,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceWhite.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(AppRadii.xs),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(video.orientationIcon, size: 11, color: AppColors.goldLight),
                                const SizedBox(width: AppSpacing.xxs),
                                Text(
                                  '${video.duration} min • ${video.orientationLabel}',
                                  style: const TextStyle(
                                    color: AppColors.surfaceWhite,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        video.title,
                        style: const TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          color: AppColors.surfaceWhite,
                          fontWeight: FontWeight.w900,
                          fontSize: 16.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              video.description,
              style: const TextStyle(
                color: AppColors.sidebarMutedFg,
                fontSize: 13,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => VideoPlayerScreen(video: video),
                    ),
                  );
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 24),
                label: Text(
                  'Ver Video Explicativo (${video.duration} min)',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.2,
                  ),
                ),
                style: AppButtonStyles.goldButtonStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Tarjeta interactiva para promocionar y acceder a los módulos nativos del aplicativo
  Widget _buildAppModulePromoCard(
    LearningSubtopic subtopic,
    bool isDark,
    VoidCallback onGoToModule,
  ) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: AppColors.policeCardGradient,
        borderRadius: AppRadii.modalRadius,
        border: Border.all(color: AppColors.goldSoftBorder, width: 1.4),
        boxShadow: AppShadows.hero(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.accentColor.withValues(alpha: 0.16),
                  borderRadius: AppRadii.tileRadius,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: Icon(
                  subtopic.relatedAppModuleIcon ?? Icons.rocket_launch_rounded,
                  color: AppColors.goldLight,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '¡HERRAMIENTA DISPONIBLE EN NUESTRA APP!',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        color: AppColors.goldLight,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtopic.relatedAppModuleLabel ?? 'Conocer Módulo',
                      style: const TextStyle(
                        fontFamily: AppTheme.displayFontFamily,
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.surfaceWhite,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Pon en práctica esta lección de inmediato en la aplicación. Toca el botón para ir directamente al módulo sin rodeos:',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.sidebarMutedFg,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onGoToModule,
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(
                'Ir a ${subtopic.relatedAppModuleLabel} ➔',
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
              ),
              style: AppButtonStyles.goldButtonStyle,
            ),
          ),
        ],
      ),
    );
  }

  /// Caja interactiva de la Mini-Trivia
  Widget _buildInteractiveTriviaBox(
    LearningSubtopic subtopic,
    bool isDark,
    StateSetter setModalState,
    VoidCallback onNext,
    bool hasNext,
    ScrollController modalScrollController,
  ) {
    final trivia = subtopic.trivia;
    final selectedOption = _answeredTrivias[subtopic.id];
    final isAlreadyCompleted = _treeService.isSubtopicCompleted(subtopic.id);
    final sem = context.semantic;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: sem.surfaceSubtle,
        borderRadius: AppRadii.modalRadius,
        border: Border.all(
          color: sem.borderHairline,
          width: 1.2,
        ),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.sidebarTop,
                  borderRadius: AppRadii.badgeRadius,
                  border: Border.all(color: AppColors.goldSoftBorder),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.quiz_rounded, size: 16, color: AppColors.goldLight),
                    SizedBox(width: 6),
                    Text(
                      'MINI-RETO DIDÁCTICO',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.goldLight,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (isAlreadyCompleted)
                Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: sem.foundEmerald, size: 20),
                    const SizedBox(width: AppSpacing.xxs),
                    Text(
                      'Hoja Florecida',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: sem.foundEmerald,
                      ),
                    ),
                  ],
                ),
            ],
          ),

          const SizedBox(height: AppSpacing.sm),

          Text(
            trivia.question,
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontSize: 16.5,
              fontWeight: FontWeight.bold,
              color: sem.textPrimary,
              height: 1.35,
            ),
          ),

          const SizedBox(height: 14),

          ...List.generate(trivia.options.length, (optIndex) {
            final optText = trivia.options[optIndex];
            final isSelected = selectedOption == optIndex;
            final isCorrect = optIndex == trivia.correctOptionIndex;

            Color btnBg = sem.surfaceCard;
            Color borderCol = sem.borderHairline;
            Color textCol = sem.textPrimary;

            if (selectedOption != null) {
              if (isCorrect) {
                btnBg = sem.foundEmerald.withValues(alpha: 0.16);
                borderCol = sem.foundEmerald;
                textCol = sem.foundEmerald;
              } else if (isSelected) {
                btnBg = sem.emergencyCrimson.withValues(alpha: 0.15);
                borderCol = sem.emergencyCrimson;
                textCol = sem.emergencyCrimson;
              }
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: InkWell(
                onTap: () async {
                  setModalState(() {
                    _answeredTrivias[subtopic.id] = optIndex;
                  });
                  setState(() {
                    _answeredTrivias[subtopic.id] = optIndex;
                  });

                  if (isCorrect) {
                    HapticFeedback.lightImpact();
                    Future.delayed(const Duration(milliseconds: 90), () {
                      HapticFeedback.mediumImpact();
                    });
                    await _treeService.completeSubtopic(subtopic.id);
                    if (mounted) {
                      _showSuccessSnackBar(subtopic);
                    }
                  } else {
                    HapticFeedback.heavyImpact();
                  }

                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (modalScrollController.hasClients) {
                      modalScrollController.animateTo(
                        modalScrollController.position.maxScrollExtent,
                        duration: const Duration(milliseconds: 480),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  });
                },
                borderRadius: AppRadii.tileRadius,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: btnBg,
                    borderRadius: AppRadii.tileRadius,
                    border: Border.all(color: borderCol, width: 1.3),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: borderCol, width: 1.5),
                          color: isSelected
                              ? borderCol
                              : (selectedOption != null && isCorrect ? sem.foundEmerald : Colors.transparent),
                        ),
                        child: Center(
                          child: (selectedOption != null && (isCorrect || isSelected))
                              ? Icon(
                                  isCorrect ? Icons.check_rounded : Icons.close_rounded,
                                  size: 16,
                                  color: AppColors.surfaceWhite,
                                )
                              : Text(
                                  String.fromCharCode(65 + optIndex),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: isSelected ? AppColors.surfaceWhite : sem.textSecondary,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          optText,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: textCol,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),

          if (selectedOption != null) ...[
            const SizedBox(height: AppSpacing.sm),
            if (selectedOption == trivia.correctOptionIndex) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: sem.foundEmerald.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: AppRadii.heroRadius,
                  border: Border.all(color: sem.foundEmerald, width: 1.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: sem.foundEmerald,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.check_rounded, color: AppColors.surfaceWhite, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '✨ ¡EXCELENTE RESPUESTA! ✨',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                  color: sem.foundEmerald,
                                ),
                              ),
                              Text(
                                '¡Hoja dominada y añadida a tu progreso!',
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                  color: sem.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      trivia.feedbackExplanation,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: sem.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: onNext,
                        icon: Icon(
                          hasNext ? Icons.arrow_forward_rounded : Icons.emoji_events_rounded,
                          size: 20,
                        ),
                        label: Text(
                          hasNext ? '¡Continuar al siguiente tema! ➔' : '¡Completaste todo el Árbol! Ver Medallas 🏆',
                          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.successColor,
                          foregroundColor: AppColors.surfaceWhite,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: sem.emergencyCrimson.withValues(alpha: isDark ? 0.16 : 0.08),
                  borderRadius: AppRadii.heroRadius,
                  border: Border.all(color: sem.emergencyCrimson, width: 1.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: sem.emergencyCrimson,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.priority_high_rounded, color: AppColors.surfaceWhite, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '💡 ¡CASI LO LOGRAS!',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                  color: sem.emergencyCrimson,
                                ),
                              ),
                              Text(
                                'La respuesta correcta era la opción ${String.fromCharCode(65 + trivia.correctOptionIndex)}',
                                style: TextStyle(
                                  fontFamily: AppTheme.displayFontFamily,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: sem.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      trivia.feedbackExplanation,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: sem.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              setModalState(() {
                                _answeredTrivias.remove(subtopic.id);
                              });
                              setState(() {
                                _answeredTrivias.remove(subtopic.id);
                              });
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Reintentar', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: onNext,
                            icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                            label: Text(
                              hasNext ? 'Avanzar ➔' : 'Medallas 🏆',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                            style: AppButtonStyles.primaryButtonStyle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],

          if (isAlreadyCompleted && selectedOption == null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onNext,
                icon: Icon(
                  hasNext ? Icons.arrow_forward_rounded : Icons.emoji_events_rounded,
                  size: 18,
                  color: sem.actionPrimary,
                ),
                label: Text(
                  hasNext ? 'Continuar al siguiente tema ➔' : 'Ver Medallas del Árbol 🏆',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: sem.actionPrimary,
                  ),
                ),
                style: AppButtonStyles.secondaryButtonStyle(isDark: isDark),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Reto Express Aleatorio del Día
  void _startDailyQuickQuiz() {
    LearningSubtopic? candidate;
    LearningBranch? candidateBranch;

    for (final b in LearningTopicsCatalog.branches) {
      for (final s in b.subtopics) {
        if (!_treeService.isSubtopicCompleted(s.id)) {
          candidate = s;
          candidateBranch = b;
          break;
        }
      }
      if (candidate != null) break;
    }

    if (candidate == null) {
      final rand = math.Random();
      final b = LearningTopicsCatalog.branches[rand.nextInt(LearningTopicsCatalog.branches.length)];
      candidate = b.subtopics[rand.nextInt(b.subtopics.length)];
      candidateBranch = b;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    _openLessonModal(candidate, candidateBranch!, isDark);
  }

  /// Notificación SnackBar festiva al florecer una hoja
  void _showSuccessSnackBar(LearningSubtopic subtopic) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.park_rounded, color: AppColors.surfaceWhite, size: 24),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '¡Hoja florecida! "${subtopic.title}" dominada (${_treeService.overallProgressPercentageString} del Árbol)',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.surfaceWhite),
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.successColor,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: AppRadii.cardRadius),
      ),
    );
  }

  /// Salón de Medallas y Trofeos Cívicos (Gamificación)
  void _showMedalsHallModal(bool isDark) {
    final completed = _treeService.completedCount;
    final medals = [
      {
        'title': 'Observador Alerta 🥉',
        'desc': 'Completaste de 1 a 7 hojas. Conoces el mito de las 24h, los primeros auxilios de la Hora Dorada y comisarías.',
        'target': 7,
        'unlocked': completed >= 1,
        'icon': Icons.military_tech_rounded,
        'color': AppColors.kpiTerracotta,
      },
      {
        'title': 'Defensor Familiar 🥈',
        'desc': 'Completaste 8 a 18 hojas. Dominas ciberseguridad, redes sociales, Alerta Amber y prevención.',
        'target': 18,
        'unlocked': completed >= 8,
        'icon': Icons.shield_rounded,
        'color': AppColors.kpiSlateNavy,
      },
      {
        'title': 'Guardián Comunitario 🥇',
        'desc': 'Completaste 19 a 27 hojas. Eres un referente en el cuidado de niños, abuelitos, difusión y búsqueda cívica.',
        'target': 27,
        'unlocked': completed >= 19,
        'icon': Icons.emoji_events_rounded,
        'color': AppColors.goldLight,
      },
      {
        'title': 'Maestro Protector Alerta Desaparecidos 👑',
        'desc': '¡Las 28 hojas florecidas al 100%! Máxima sabiduría ciudadana y doctrina preventiva de Alerta Desaparecidos.',
        'target': 28,
        'unlocked': completed == 28,
        'icon': Icons.workspace_premium_rounded,
        'color': AppColors.successColor,
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final sem = context.semantic;

        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: BoxDecoration(
            color: sem.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadii.modal)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: sem.borderHairline,
                  borderRadius: AppRadii.pillRadius,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    Icon(Icons.emoji_events_rounded, color: sem.goldAccent, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Salón de Medallas Cívicas',
                        style: TextStyle(
                          fontFamily: AppTheme.displayFontFamily,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: sem.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: sem.textSecondary),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: sem.borderHairline),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    ...medals.map((m) {
                      final isUnlocked = m['unlocked'] as bool;
                      final col = m['color'] as Color;

                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: isUnlocked
                              ? col.withValues(alpha: isDark ? 0.14 : 0.08)
                              : sem.surfaceSubtle,
                          borderRadius: AppRadii.heroRadius,
                          border: Border.all(
                            color: isUnlocked ? col : sem.borderHairline,
                            width: isUnlocked ? 1.5 : AppBorders.hairline,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: isUnlocked ? col.withValues(alpha: 0.22) : sem.borderHairline,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isUnlocked ? (m['icon'] as IconData) : Icons.lock_rounded,
                                color: isUnlocked ? col : sem.textMuted,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          m['title'] as String,
                                          style: TextStyle(
                                            fontFamily: AppTheme.displayFontFamily,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: isUnlocked ? sem.textPrimary : sem.textMuted,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: isUnlocked ? col : sem.textMuted.withValues(alpha: 0.35),
                                          borderRadius: AppRadii.inputRadius,
                                        ),
                                        child: Text(
                                          isUnlocked ? 'DESBLOQUEADO' : 'BLOQUEADO',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.surfaceWhite,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    m['desc'] as String,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.35,
                                      color: sem.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _shareProgress();
                      },
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text('Compartir mi rango con mi familia'),
                      style: AppButtonStyles.primaryButtonStyle,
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

  /// Compartir avance de Guías Educativas en WhatsApp y Redes
  void _shareProgress() {
    final title = _treeService.currentRankTitle;
    final percent = _treeService.overallProgressPercentageString;
    final completed = _treeService.completedCount;

    Share.share(
      '🎓 ¡Estoy aprendiendo en las Guías Educativas de Alerta Desaparecidos Perú!\n'
      '🎖️ Rango: $title\n'
      '📊 Progreso: $percent ($completed de 28 temas dominados).\n'
      'Aprende tú también gratis sobre prevención familiar y qué hacer ante una desaparición:\n'
      '👉 https://pnpalerta.web.app',
      subject: 'Mi progreso en las Guías Educativas - Alerta Desaparecidos',
    );
  }

  /// Diálogo para reiniciar progreso
  void _confirmResetProgress() {
    showDialog(
      context: context,
      builder: (context) {
        final sem = context.semantic;
        return AlertDialog(
          backgroundColor: sem.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadii.modalRadius,
            side: BorderSide(color: sem.borderHairline),
          ),
          title: Text(
            '¿Reiniciar Guías Educativas?',
            style: TextStyle(
              fontFamily: AppTheme.displayFontFamily,
              fontWeight: FontWeight.w800,
              color: sem.textPrimary,
            ),
          ),
          content: Text(
            'Se restablecerán los temas completados para que puedas volver a leer y responder los mini-retos desde cero.',
            style: TextStyle(color: sem.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancelar', style: TextStyle(color: sem.textSecondary)),
            ),
            ElevatedButton(
              style: AppButtonStyles.dangerButtonStyle,
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(this.context);
                Navigator.pop(context);
                await _treeService.resetProgress();
                if (!mounted) return;
                setState(() {
                  _answeredTrivias.clear();
                });
                messenger.showSnackBar(
                  SnackBar(
                    content: const Text('Progreso reiniciado exitosamente.'),
                    backgroundColor: AppColors.sidebarTop,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(borderRadius: AppRadii.inputRadius),
                  ),
                );
              },
              child: const Text('Reiniciar'),
            ),
          ],
        );
      },
    );
  }

  /// Pie de Página Pedagógico Oficial con Accesos Rápidos
  Widget _buildPedagogicalFooter(AppSemanticTheme sem, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: sem.surfaceCard,
        borderRadius: AppRadii.modalRadius,
        border: Border.all(color: sem.borderHairline),
        boxShadow: AppShadows.card(isDark: isDark),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.school_rounded, color: sem.goldAccent, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Recursos y Marco Normativo Público',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: sem.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Contenidos desarrollados bajo el Decreto Legislativo N° 1428, D.S. N° 003-2019-IN modificado por D.S. N° 010-2024-IN, D.S. N° 004-2026-IN (Alerta Amber y TEA) y Ley N° 30120 de videovigilancia.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: sem.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, color: sem.borderHairline),
          const SizedBox(height: 14),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ActionChip(
                avatar: Icon(Icons.menu_book_rounded, size: 16, color: sem.goldAccent),
                label: Text(
                  'Tutorial Paso a Paso',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: sem.textPrimary),
                ),
                backgroundColor: sem.surfaceSubtle,
                side: BorderSide(color: sem.borderHairline),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TutorialScreen()),
                  );
                },
              ),
              ActionChip(
                avatar: Icon(Icons.language_rounded, size: 16, color: sem.actionPrimary),
                label: Text(
                  'Portal de Desaparecidos',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: sem.textPrimary),
                ),
                backgroundColor: sem.actionSoftBg,
                side: BorderSide(color: sem.actionPrimary.withValues(alpha: 0.35)),
                onPressed: () {
                  _launchExternalUrl(
                    'https://desaparecidosenperu.policia.gob.pe/Desaparecidos/desaparecidos_menor_mujer_hombre',
                  );
                },
              ),
              ActionChip(
                avatar: Icon(Icons.phone_in_talk_rounded, size: 16, color: sem.emergencyCrimson),
                label: Text(
                  'Línea 114 (24/7)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: sem.emergencyCrimson),
                ),
                backgroundColor: sem.emergencyCrimson.withValues(alpha: 0.1),
                side: BorderSide(color: sem.emergencyCrimson.withValues(alpha: 0.35)),
                onPressed: () => _launchPhoneCall('114'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _launchExternalUrl(String url) async {
    final Uri uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo abrir: $url')),
        );
      }
    }
  }

  Future<void> _launchPhoneCall(String phone) async {
    final Uri uri = Uri.parse('tel:$phone');
    if (!await launchUrl(uri)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo llamar al: $phone')),
        );
      }
    }
  }
}
